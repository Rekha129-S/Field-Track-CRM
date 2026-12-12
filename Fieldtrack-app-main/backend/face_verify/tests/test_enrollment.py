from __future__ import annotations

import base64
import math
import sys
from io import BytesIO
from pathlib import Path

import pytest
from fastapi import HTTPException
from PIL import Image
from pydantic import ValidationError
from starlette.requests import Request

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from auth_jwt import AuthUser  # noqa: E402
from config import Settings  # noqa: E402
from main import (  # noqa: E402
    EnrollRequest,
    VerifyRequest,
    face_enroll,
    health,
    face_status,
    face_verify,
)


POSES = ["front", "left", "right", "up"]


def _embedding(angle: float) -> list[float]:
    return [math.cos(angle), math.sin(angle)] + [0.0] * 126


def _jpeg_base64() -> str:
    buffer = BytesIO()
    Image.new("RGB", (640, 480), color=(128, 128, 128)).save(
        buffer,
        format="JPEG",
    )
    return base64.b64encode(buffer.getvalue()).decode("ascii")


def _request() -> Request:
    return Request(
        {
            "type": "http",
            "method": "POST",
            "path": "/face/enroll",
            "headers": [],
            "query_string": b"",
            "server": ("test", 80),
            "client": ("test", 1),
            "scheme": "http",
        }
    )


@pytest.mark.asyncio
async def test_health_reports_missing_backend_secrets(monkeypatch):
    settings = Settings(
        supabase_url="",
        supabase_service_role_key="",
        supabase_jwt_secret="",
    )
    monkeypatch.setattr("main.get_settings", lambda: settings)

    with pytest.raises(HTTPException, match="SUPABASE_SERVICE_ROLE_KEY"):
        await health(None)


@pytest.mark.asyncio
async def test_health_reports_ready_when_backend_config_is_present(monkeypatch):
    settings = Settings(
        supabase_url="https://project.supabase.co",
        supabase_service_role_key="service-role",
        supabase_jwt_secret="jwt-secret",
        port=8088,
    )
    monkeypatch.setattr("main.get_settings", lambda: settings)

    class ReadyStore:
        async def check_connectivity(self):
            return None

    assert await health(ReadyStore()) == {
        "ok": True,
        "service": "face_verify",
        "port": 8088,
        "supabase_connected": True,
    }


@pytest.mark.asyncio
async def test_health_reports_supabase_connectivity_failure(monkeypatch):
    settings = Settings(
        supabase_url="https://project.supabase.co",
        supabase_service_role_key="service-role",
        supabase_jwt_secret="jwt-secret",
    )
    monkeypatch.setattr("main.get_settings", lambda: settings)

    class UnavailableStore:
        async def check_connectivity(self):
            from supabase_store import SupabaseStoreError

            raise SupabaseStoreError("Supabase readiness check timed out")

    with pytest.raises(HTTPException, match="readiness check timed out") as error:
        await health(UnavailableStore())
    assert error.value.status_code == 503


def test_enrollment_request_rejects_more_than_four_pose_samples():
    image = _jpeg_base64()

    with pytest.raises(ValidationError):
        EnrollRequest(
            descriptors=[[0.01] * 128 for _ in range(5)],
            capture_image_base64=image,
            capture_poses=[*POSES, "front"],
            consent=True,
        )


class _Store:
    def __init__(self) -> None:
        self.embeddings = None

    async def get_profile(self, _user_id):
        return None

    async def upsert_enroll(self, **kwargs):
        self.embeddings = kwargs["embeddings"]
        return {"sample_count": len(self.embeddings), "photo_stored": True}

    async def insert_event(self, **_kwargs):
        return "event-1"


class _VerifyStore:
    async def get_profile(self, _user_id):
        return {"embeddings": [[0.01] * 128], "revoke_at": None}

    async def get_daily_checkin(self, _user_id, _work_date):
        return None

    async def count_recent_failures(self, _user_id, _since, _purpose):
        return 0

    async def insert_event(self, **_kwargs):
        return "verify-event"


@pytest.mark.asyncio
async def test_enrollment_accepts_four_ordered_angles_without_blink_evidence():
    image = _jpeg_base64()
    store = _Store()
    body = EnrollRequest(
        descriptors=[[0.01] * 128 for _ in POSES],
        capture_image_base64=image,
        capture_poses=POSES,
        consent=True,
    )

    response = await face_enroll(
        body,
        _request(),
        AuthUser(user_id="employee-1", email=None, role=None, raw={}),
        Settings(require_blink_default=True),
        store,
    )

    assert response.ok is True
    assert response.sample_count == 4
    assert len(store.embeddings) == 4


@pytest.mark.asyncio
async def test_enrollment_recovers_one_noisy_pose_from_three_matching_samples():
    image = _jpeg_base64()
    store = _Store()
    body = EnrollRequest(
        descriptors=[
            _embedding(0.0),
            _embedding(0.1),
            _embedding(-0.1),
            _embedding(math.pi / 2),
        ],
        capture_image_base64=image,
        capture_poses=POSES,
        consent=True,
    )

    response = await face_enroll(
        body,
        _request(),
        AuthUser(user_id="employee-1", email=None, role=None, raw={}),
        Settings(),
        store,
    )

    assert response.ok is True
    assert response.sample_count == 4
    assert store.embeddings[0] == body.descriptors[0]
    assert store.embeddings[3] != body.descriptors[3]


@pytest.mark.asyncio
async def test_enrollment_rejects_samples_without_a_front_face_consensus():
    image = _jpeg_base64()
    store = _Store()
    body = EnrollRequest(
        descriptors=[
            _embedding(math.pi / 2),
            _embedding(0.0),
            _embedding(0.1),
            _embedding(-0.1),
        ],
        capture_image_base64=image,
        capture_poses=POSES,
        consent=True,
    )

    with pytest.raises(HTTPException, match="confirmed as one face"):
        await face_enroll(
            body,
            _request(),
            AuthUser(user_id="employee-1", email=None, role=None, raw={}),
            Settings(),
            store,
        )

    assert store.embeddings is None


@pytest.mark.asyncio
async def test_enrollment_rejects_missing_or_reordered_face_angles():
    image = _jpeg_base64()
    body = EnrollRequest(
        descriptors=[[0.01] * 128 for _ in POSES],
        capture_image_base64=image,
        capture_poses=["front", "right", "left", "up"],
        consent=True,
    )

    with pytest.raises(HTTPException, match="All four ordered face angles"):
        await face_enroll(
            body,
            _request(),
            AuthUser(user_id="employee-1", email=None, role=None, raw={}),
            Settings(),
            _Store(),
        )


@pytest.mark.asyncio
async def test_face_status_disables_enrollment_blink_but_keeps_checkin_setting():
    class EmptyStore:
        async def get_profile(self, _user_id):
            return None

    status = await face_status(
        AuthUser(user_id="employee-1", email=None, role=None, raw={}),
        Settings(require_blink_default=True),
        EmptyStore(),
    )

    assert status.require_blink_default is True
    assert status.require_blink_for_enrollment is False


@pytest.mark.asyncio
async def test_live_face_match_uses_signed_in_account_without_profile_identity_lookup():
    body = VerifyRequest(
        descriptor=[0.01] * 128,
        capture_image_base64=_jpeg_base64(),
        liveness={
            "version": 1,
            "challenge": "blink",
            "passed": True,
            "blinks": 1,
            "frames": 24,
            "baseline_ear": 0.29,
            "min_ear": 0.11,
            "max_ear": 0.31,
            "duration_ms": 2400,
            "identity_drift": 0.21,
        },
    )
    user = AuthUser(user_id="employee-1", email=None, role=None, raw={})
    settings = Settings(require_blink_default=True)

    response = await face_verify(body, _request(), user, settings, _VerifyStore())

    assert response.matched is True
    assert response.employee_id == "employee-1"
    assert response.employee_name is None


@pytest.mark.asyncio
async def test_live_face_match_does_not_require_blink_when_disabled():
    response = await face_verify(
        VerifyRequest(
            descriptor=[0.01] * 128,
            capture_image_base64=_jpeg_base64(),
            liveness={},
        ),
        _request(),
        AuthUser(user_id="employee-1", email=None, role=None, raw={}),
        Settings(require_blink_default=False),
        _VerifyStore(),
    )

    assert response.matched is True
    assert response.employee_id == "employee-1"
    assert response.employee_name is None
