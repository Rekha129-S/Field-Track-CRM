"""
FieldTrack face_verify — FastAPI port of FaceAttend match/enroll.

- JWT-bound to logged-in employee (Decision D1: 1:1 against own templates only)
- Euclidean 128-d, MATCH_THRESHOLD default 0.6
- No admin dashboard; employee self-enroll with consent
- Embeddings never returned in API responses
"""
from __future__ import annotations

import logging
import re
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
from typing import Annotated, Literal

from fastapi import Depends, FastAPI, Header, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from auth_jwt import AuthUser, require_manager_access, require_user
from checkin_rules import too_many_failures, validate_liveness, work_date_ist
from config import Settings, get_settings
from face_images import FaceImageError, decode_face_image
from matching import (
    is_match,
    min_euclidean_distance,
    stabilize_enrollment_descriptors,
    valid_descriptor,
    valid_descriptors,
)
from supabase_store import (
    EmployeeInviteConflict,
    FaceProfileAlreadyEnrolled,
    FaceProfileStore,
    SupabaseStoreError,
)

log = logging.getLogger("face_verify")

store: FaceProfileStore | None = None


@asynccontextmanager
async def lifespan(_app: FastAPI):
    global store
    store = FaceProfileStore(get_settings())
    yield
    if store is not None:
        await store.aclose()
        store = None


app = FastAPI(
    title="FieldTrack face_verify",
    version="0.1.0",
    lifespan=lifespan,
)

_settings = get_settings()
_origins = [o.strip() for o in _settings.cors_origins.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_origins if _origins != ["*"] else ["*"],
    # Flutter's local web runner may use a different loopback port each run.
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


def get_store() -> FaceProfileStore:
    if store is None:
        raise HTTPException(503, "Store not initialized")
    return store


# ---------- schemas ----------
class EnrollRequest(BaseModel):
    descriptors: list[list[float]] = Field(default_factory=list, max_length=4)
    capture_image_base64: str = Field(
        min_length=8,
        max_length=2_800_000,
    )
    capture_poses: list[Literal["front", "left", "right", "up"]] = Field(
        default_factory=list,
        max_length=4,
    )
    consent: bool = False
    consent_version: str | None = None
    add_samples: bool = False


class EnrollResponse(BaseModel):
    ok: bool
    sample_count: int
    message: str
    model_id: str
    event_id: str | None = None
    photo_stored: bool


class VerifyRequest(BaseModel):
    descriptor: list[float]
    capture_image_base64: str = Field(min_length=8, max_length=2_800_000)
    liveness: dict | None = None
    purpose: Literal["check_in", "check_out"] = "check_in"


class VerifyResponse(BaseModel):
    status: Literal[
        "ok",
        "no_match",
        "not_enrolled",
        "revoked",
        "already_checked_in",
        "name_mismatch",
        "liveness_failed",
    ]
    matched: bool
    distance: float | None = None
    threshold: float
    event_id: str | None = None
    message: str
    # Registered identity of the employee the face was matched against (never embeddings).
    employee_id: str | None = None
    employee_name: str | None = None
    employee_code: str | None = None


class StatusResponse(BaseModel):
    enrolled: bool
    sample_count: int
    consent_at: str | None = None
    consent_version: str | None = None
    model_id: str | None = None
    revoked: bool = False
    match_threshold: float
    require_blink_default: bool
    require_blink_for_enrollment: bool


class RevokeResponse(BaseModel):
    ok: bool
    message: str


class EmployeeInviteRequest(BaseModel):
    full_name: str = Field(min_length=1, max_length=120)
    employee_code: str = Field(min_length=1, max_length=40)
    email: str = Field(min_length=3, max_length=254)


class EmployeeInviteResponse(BaseModel):
    ok: bool
    message: str
    user_id: str
    email: str
    employee_code: str


# ---------- routes ----------
@app.get("/health")
async def health(
    db: Annotated[FaceProfileStore, Depends(get_store)],
):
    settings = get_settings()
    missing = [
        name
        for name, value in (
            ("SUPABASE_URL", settings.supabase_url),
            ("SUPABASE_SERVICE_ROLE_KEY", settings.supabase_service_role_key),
            ("SUPABASE_JWT_SECRET", settings.supabase_jwt_secret),
        )
        if not value.strip()
    ]
    if missing:
        raise HTTPException(
            503,
            f"Face service is missing required configuration: {', '.join(missing)}",
        )
    try:
        await db.check_connectivity()
    except SupabaseStoreError as exc:
        raise HTTPException(503, f"Face service is not ready: {exc}") from exc
    return {
        "ok": True,
        "service": "face_verify",
        "port": settings.port,
        "supabase_connected": True,
    }


@app.post("/employees/invite", response_model=EmployeeInviteResponse)
async def invite_employee(
    body: EmployeeInviteRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    db: Annotated[FaceProfileStore, Depends(get_store)],
):
    require_manager_access(user)

    full_name = body.full_name.strip()
    employee_code = body.employee_code.strip()
    email = body.email.strip().lower()
    if not full_name:
        raise HTTPException(422, "Employee name is required")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]{0,39}", employee_code):
        raise HTTPException(
            422,
            "Employee ID must contain only letters, numbers, and hyphens.",
        )
    if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
        raise HTTPException(422, "Enter a valid employee email address")

    try:
        invited = await db.invite_employee(
            email=email,
            full_name=full_name,
            employee_code=employee_code,
        )
    except EmployeeInviteConflict as exc:
        raise HTTPException(409, str(exc)) from exc
    except SupabaseStoreError as exc:
        raise HTTPException(502, str(exc)) from exc

    return EmployeeInviteResponse(
        ok=True,
        message=f"Invitation sent to {email}.",
        user_id=invited["user_id"],
        email=email,
        employee_code=employee_code,
    )


@app.get("/face/status", response_model=StatusResponse)
async def face_status(
    user: Annotated[AuthUser, Depends(require_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    db: Annotated[FaceProfileStore, Depends(get_store)],
):
    try:
        profile = await db.get_profile(user.user_id)
    except SupabaseStoreError as exc:
        raise HTTPException(502, str(exc)) from exc

    if not profile:
        return StatusResponse(
            enrolled=False,
            sample_count=0,
            match_threshold=settings.match_threshold,
            require_blink_default=settings.require_blink_default,
            require_blink_for_enrollment=False,
        )
    revoked = profile.get("revoke_at") is not None
    samples = int(profile.get("sample_count") or 0)
    return StatusResponse(
        enrolled=not revoked and samples > 0,
        sample_count=0 if revoked else samples,
        consent_at=profile.get("consent_at"),
        consent_version=profile.get("consent_version"),
        model_id=profile.get("model_id"),
        revoked=revoked,
        match_threshold=settings.match_threshold,
        require_blink_default=settings.require_blink_default,
        require_blink_for_enrollment=False,
    )


@app.post("/face/enroll", response_model=EnrollResponse)
async def face_enroll(
    body: EnrollRequest,
    request: Request,
    user: Annotated[AuthUser, Depends(require_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    db: Annotated[FaceProfileStore, Depends(get_store)],
    user_agent: Annotated[str | None, Header()] = None,
):
    """Employee self-enroll. Requires explicit consent (except add_samples on existing)."""
    if not body.add_samples and not body.consent:
        raise HTTPException(400, "Consent is required to enroll face templates")
    required_poses = ["front", "left", "right", "up"]
    if body.capture_poses != required_poses:
        raise HTTPException(
            400,
            "All four ordered face angles (front, left, right, up) are required.",
        )
    try:
        capture_image = decode_face_image(body.capture_image_base64)
    except FaceImageError as exc:
        raise HTTPException(400, str(exc)) from exc

    if len(body.descriptors) != len(required_poses) or not valid_descriptors(
        body.descriptors,
        min_count=len(required_poses),
    ):
        raise HTTPException(
            400,
            f"Need exactly four valid 128-d face samples (got "
            f"{len(body.descriptors) if isinstance(body.descriptors, list) else 0})",
        )

    embeddings = body.descriptors
    if not body.add_samples:
        embeddings = stabilize_enrollment_descriptors(
            body.descriptors,
            settings.match_threshold,
        )
        if embeddings is None:
            raise HTTPException(
                400,
                "The four captures could not be confirmed as one face. Keep the "
                "employee alone in frame and retry all four poses.",
            )

    consent_version = body.consent_version or settings.consent_version
    try:
        result = await db.upsert_enroll(
            user_id=user.user_id,
            embeddings=embeddings,
            enrollment_photo=capture_image,
            consent_version=consent_version,
            add_samples=body.add_samples,
            max_stored=max(settings.max_stored_samples, len(required_poses)),
            model_id=settings.model_id,
            match_threshold=settings.match_threshold,
        )
        event_id = await db.insert_event(
            user_id=user.user_id,
            purpose="add_samples" if body.add_samples else "enroll",
            success=True,
            distance=None,
            user_agent=user_agent or request.headers.get("user-agent"),
        )
    except FaceProfileAlreadyEnrolled as exc:
        raise HTTPException(409, str(exc)) from exc
    except SupabaseStoreError as exc:
        raise HTTPException(400 if "No active" in str(exc) else 502, str(exc)) from exc

    msg = (
        f"Added samples; total {result['sample_count']}"
        if body.add_samples
        else f"Face enrolled ({result['sample_count']} samples)"
    )
    return EnrollResponse(
        ok=True,
        sample_count=result["sample_count"],
        message=msg,
        model_id=settings.model_id,
        event_id=event_id,
        photo_stored=bool(result.get("photo_stored")),
    )


@app.post("/face/verify", response_model=VerifyResponse)
async def face_verify(
    body: VerifyRequest,
    request: Request,
    user: Annotated[AuthUser, Depends(require_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    db: Annotated[FaceProfileStore, Depends(get_store)],
    user_agent: Annotated[str | None, Header()] = None,
):
    """1:1 verify against the JWT subject's templates only (Decision D1)."""
    if not valid_descriptor(body.descriptor):
        raise HTTPException(400, "Invalid face descriptor (need 128 floats)")
    if settings.require_blink_default:
        live_ok, live_reason = validate_liveness(body.liveness)
        if not live_ok:
            # Recorded as a failed attempt so the brute-force guard also covers spoofing.
            try:
                await db.insert_event(
                    user_id=user.user_id,
                    purpose=body.purpose,
                    success=False,
                    distance=None,
                    user_agent=user_agent or request.headers.get("user-agent"),
                )
            except SupabaseStoreError as exc:
                log.warning("could not record liveness failure: %s", exc)
            return VerifyResponse(
                status="liveness_failed",
                matched=False,
                threshold=settings.match_threshold,
                message=live_reason,
            )
    try:
        decode_face_image(body.capture_image_base64)
    except FaceImageError as exc:
        raise HTTPException(400, str(exc)) from exc

    try:
        profile = await db.get_profile(user.user_id)
    except SupabaseStoreError as exc:
        raise HTTPException(502, str(exc)) from exc

    ua = user_agent or request.headers.get("user-agent")

    if not profile:
        return VerifyResponse(
            status="not_enrolled",
            matched=False,
            threshold=settings.match_threshold,
            message="No face profile. Please enroll first.",
        )
    if profile.get("revoke_at") is not None:
        return VerifyResponse(
            status="revoked",
            matched=False,
            threshold=settings.match_threshold,
            message="Face consent was revoked. Re-enroll to use face check-in.",
        )

    enrolled = profile.get("embeddings") or []
    if not enrolled:
        return VerifyResponse(
            status="not_enrolled",
            matched=False,
            threshold=settings.match_threshold,
            message="No face templates stored.",
        )

    if body.purpose == "check_in":
        # 1) Duplicate attendance: refuse before spending a verification (the DB unique index
        #    on (user_id, work_date) remains the hard guarantee).
        try:
            existing = await db.get_daily_checkin(user.user_id, work_date_ist())
        except SupabaseStoreError as exc:
            log.warning("duplicate pre-check unavailable, relying on DB constraint: %s", exc)
            existing = None
        if existing and existing.get("check_in"):
            return VerifyResponse(
                status="already_checked_in",
                matched=False,
                threshold=settings.match_threshold,
                message="You are already checked in today.",
            )

        # 2) Brute-force guard on failed attempts.
        since = (
            datetime.now(timezone.utc) - timedelta(minutes=settings.failed_window_minutes)
        ).isoformat()
        try:
            failed = await db.count_recent_failures(user.user_id, since, "check_in")
        except SupabaseStoreError as exc:
            log.warning("failed-attempt counter unavailable: %s", exc)
            failed = 0
        if too_many_failures(failed, settings.max_failed_attempts):
            raise HTTPException(
                429,
                f"Too many failed attempts. Try again in {settings.failed_window_minutes} minutes "
                "or contact your administrator.",
            )

    distance = min_euclidean_distance(body.descriptor, enrolled)
    matched = is_match(distance, settings.match_threshold)

    # The face profile was loaded for this JWT subject above. Profile display metadata
    # is intentionally not part of the authentication decision.
    employee_name: str | None = None
    employee_code: str | None = None

    try:
        event_id = await db.insert_event(
            user_id=user.user_id,
            purpose=body.purpose,
            success=matched,
            distance=round(distance, 6),
            user_agent=ua,
        )
    except SupabaseStoreError as exc:
        raise HTTPException(502, "Could not record face verification event") from exc

    if matched:
        return VerifyResponse(
            status="ok",
            matched=True,
            distance=round(distance, 6),
            threshold=settings.match_threshold,
            event_id=event_id,
            message="Face verified",
            employee_id=user.user_id,
            employee_name=employee_name,
            employee_code=employee_code,
        )
    return VerifyResponse(
        status="no_match",
        matched=False,
        distance=round(distance, 6),
        threshold=settings.match_threshold,
        event_id=event_id,
        message="Face not recognized",
    )


@app.post("/face/revoke", response_model=RevokeResponse)
async def face_revoke(
    user: Annotated[AuthUser, Depends(require_user)],
    db: Annotated[FaceProfileStore, Depends(get_store)],
):
    try:
        await db.revoke(user.user_id)
    except SupabaseStoreError as exc:
        raise HTTPException(502, str(exc)) from exc
    return RevokeResponse(ok=True, message="Face templates cleared and consent revoked")


if __name__ == "__main__":
    import uvicorn

    s = get_settings()
    uvicorn.run("main:app", host=s.host, port=s.port, reload=False)
