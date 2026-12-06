"""Supabase REST helpers using the service role (embeddings never returned to clients)."""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Any
from uuid import uuid4

import httpx

from config import Settings


class SupabaseStoreError(RuntimeError):
    pass


class FaceProfileAlreadyEnrolled(SupabaseStoreError):
    pass


class EmployeeInviteConflict(SupabaseStoreError):
    pass


class FaceProfileStore:
    def __init__(self, settings: Settings, client: httpx.AsyncClient | None = None):
        self.settings = settings
        self._client = client
        self._owns_client = client is None

    async def _http(self) -> httpx.AsyncClient:
        if self._client is None:
            if not self.settings.supabase_url or not self.settings.supabase_service_role_key:
                raise SupabaseStoreError(
                    "SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required"
                )
            self._client = httpx.AsyncClient(
                base_url=self.settings.supabase_url.rstrip("/") + "/rest/v1",
                headers={
                    "apikey": self.settings.supabase_service_role_key,
                    "Authorization": f"Bearer {self.settings.supabase_service_role_key}",
                    "Content-Type": "application/json",
                    "Prefer": "return=representation",
                },
                timeout=httpx.Timeout(30.0, connect=5.0, pool=5.0),
            )
        return self._client

    async def check_connectivity(self) -> None:
        """Check credentials, network, and the face schema before reporting ready."""
        http = await self._http()
        try:
            response = await http.get(
                "/employee_face_profiles",
                params={"select": "user_id", "limit": "1"},
            )
        except httpx.TimeoutException as exc:
            raise SupabaseStoreError(
                "Supabase readiness check timed out"
            ) from exc
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Supabase readiness check could not reach the configured project"
            ) from exc
        if response.status_code >= 400:
            raise SupabaseStoreError(
                f"Supabase face schema readiness failed: HTTP {response.status_code}"
            )

    async def aclose(self) -> None:
        if self._owns_client and self._client is not None:
            await self._client.aclose()
            self._client = None

    async def get_profile(self, user_id: str) -> dict[str, Any] | None:
        http = await self._http()
        try:
            r = await http.get(
                "/employee_face_profiles",
                params={"user_id": f"eq.{user_id}", "select": "*"},
            )
        except httpx.TimeoutException as exc:
            raise SupabaseStoreError("Supabase face profile lookup timed out") from exc
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Could not reach Supabase while loading the face profile"
            ) from exc
        if r.status_code >= 400:
            raise SupabaseStoreError(f"get_profile failed: {r.status_code} {r.text}")
        rows = r.json()
        return rows[0] if rows else None

    async def get_employee_identity(self, user_id: str) -> dict[str, str | None] | None:
        """Registered employee identity from public.profiles (server-side)."""
        http = await self._http()
        r = await http.get(
            "/profiles",
            params={
                "id": f"eq.{user_id}",
                "select": "full_name,employee_code",
                "limit": "1",
            },
        )
        if r.status_code >= 400:
            raise SupabaseStoreError(
                f"get_employee_identity failed: {r.status_code} {r.text}"
            )
        rows = r.json()
        if isinstance(rows, list) and rows:
            row = rows[0]
            name = row.get("full_name")
            code = row.get("employee_code")
            return {
                "full_name": str(name).strip() if name else None,
                "employee_code": str(code).strip() if code else None,
            }
        return None

    async def invite_employee(
        self,
        *,
        email: str,
        full_name: str,
        employee_code: str,
    ) -> dict[str, str]:
        if not self.settings.supabase_url:
            raise SupabaseStoreError("SUPABASE_URL is required to invite employees")
        http = await self._http()
        try:
            existing = await http.get(
                "/profiles",
                params={
                    "employee_code": f"ilike.{employee_code}",
                    "select": "id",
                    "limit": "1",
                },
            )
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Could not check employee ID against Supabase"
            ) from exc
        if existing.status_code >= 400:
            raise SupabaseStoreError(
                f"Employee ID lookup failed: {existing.status_code} {existing.text}"
            )
        try:
            existing_rows = existing.json()
        except ValueError as exc:
            raise SupabaseStoreError(
                "Supabase returned an invalid employee ID lookup response"
            ) from exc
        if not isinstance(existing_rows, list):
            raise SupabaseStoreError(
                "Supabase returned an invalid employee ID lookup response"
            )
        if existing_rows:
            raise EmployeeInviteConflict("That employee ID is already in use.")

        try:
            response = await http.post(
                self.settings.supabase_url.rstrip("/") + "/auth/v1/invite",
                json={
                    "email": email,
                    "data": {
                        "full_name": full_name,
                        "employee_code": employee_code,
                    },
                },
            )
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Could not reach Supabase Auth to invite this employee"
            ) from exc

        if response.status_code >= 400:
            detail = response.text
            if (
                response.status_code in (409, 422)
                or "profiles_employee_code_unique" in detail
            ):
                raise EmployeeInviteConflict(
                    "The email or employee ID is already registered."
                )
            raise SupabaseStoreError(
                f"Supabase Auth invite failed: {response.status_code} {detail}"
            )

        try:
            invited_user = response.json()
        except ValueError as exc:
            raise SupabaseStoreError(
                "Supabase Auth returned an invalid employee invitation response"
            ) from exc
        user_id = invited_user.get("id") if isinstance(invited_user, dict) else None
        if not isinstance(user_id, str) or not user_id:
            raise SupabaseStoreError(
                "Supabase Auth returned no user ID for the employee invitation"
            )
        return {"user_id": user_id, "email": email}

    async def get_daily_checkin(self, user_id: str, work_date: str) -> dict[str, Any] | None:
        """Today's daily attendance row if the employee has already checked in."""
        http = await self._http()
        r = await http.get(
            "/attendance",
            params={
                "user_id": f"eq.{user_id}",
                "work_date": f"eq.{work_date}",
                "is_daily_record": "eq.true",
                "select": "id,attendance_status,check_in",
                "limit": "1",
            },
        )
        if r.status_code >= 400:
            raise SupabaseStoreError(f"get_daily_checkin failed: {r.status_code} {r.text}")
        rows = r.json()
        return rows[0] if isinstance(rows, list) and rows else None

    async def count_recent_failures(self, user_id: str, since_iso: str, purpose: str) -> int:
        http = await self._http()
        r = await http.get(
            "/face_verification_events",
            params={
                "user_id": f"eq.{user_id}",
                "purpose": f"eq.{purpose}",
                "success": "eq.false",
                "created_at": f"gte.{since_iso}",
                "select": "id",
                "limit": "200",
            },
        )
        if r.status_code >= 400:
            raise SupabaseStoreError(f"count_recent_failures failed: {r.status_code} {r.text}")
        rows = r.json()
        return len(rows) if isinstance(rows, list) else 0

    async def upsert_enroll(
        self,
        *,
        user_id: str,
        embeddings: list[list[float]],
        enrollment_photo: bytes,
        consent_version: str,
        add_samples: bool,
        max_stored: int,
        model_id: str,
        match_threshold: float,
    ) -> dict[str, Any]:
        existing = await self.get_profile(user_id)
        http = await self._http()

        if (
            not add_samples
            and existing
            and not existing.get("revoke_at")
            and int(existing.get("sample_count") or 0) > 0
        ):
            raise FaceProfileAlreadyEnrolled(
                "An active face profile already exists; add samples or revoke it before enrolling again"
            )
        if add_samples:
            if not existing or existing.get("revoke_at"):
                raise SupabaseStoreError("No active face profile to add samples to")
        photo_path = await self._upload_enrollment_photo(
            user_id,
            enrollment_photo,
        )

        try:
            r = await http.post(
                "/rpc/store_verified_employee_face_profile",
                json={
                    "p_user_id": user_id,
                    "p_embeddings": embeddings,
                    "p_photo_path": photo_path,
                    "p_consent_version": consent_version,
                    "p_model_id": model_id,
                    "p_add_samples": add_samples,
                    "p_max_stored_samples": max_stored,
                    "p_match_threshold": match_threshold,
                },
            )
        except httpx.TimeoutException as exc:
            raise SupabaseStoreError(
                "Supabase timed out while saving the verified face profile"
            ) from exc
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Could not reach Supabase while saving the verified face profile"
            ) from exc
        if r.status_code >= 400:
            await self._delete_enrollment_photo(photo_path)
            detail = r.text
            lowered = detail.lower()
            if "duplicate face is already registered" in lowered:
                raise FaceProfileAlreadyEnrolled(
                    "Duplicate face is already registered to another employee."
                )
            if "face profile already active" in lowered:
                raise FaceProfileAlreadyEnrolled(
                    "A face profile was registered concurrently. Refresh status before retrying."
                )
            raise SupabaseStoreError(f"upsert_enroll failed: {r.status_code} {r.text}")
        rows = r.json()
        row = rows[0] if isinstance(rows, list) and rows else (rows or {})
        sample_count = row.get("sample_count") if isinstance(row, dict) else None
        if not isinstance(sample_count, int) or sample_count < 1:
            await self._delete_enrollment_photo(photo_path)
            raise SupabaseStoreError(
                "upsert_enroll returned no valid stored sample count"
            )
        previous_photo = (
            existing.get("enrollment_photo_path")
            if existing and existing.get("enrollment_photo_path") != photo_path
            else None
        )
        if previous_photo:
            await self._delete_enrollment_photo(previous_photo)
        # Never return embeddings to API layer callers of status helpers
        return {
            "user_id": user_id,
            "sample_count": sample_count,
            "consent_version": consent_version,
            "model_id": model_id,
            "photo_stored": True,
        }

    async def _upload_enrollment_photo(self, user_id: str, image: bytes) -> str:
        if not self.settings.supabase_url:
            raise SupabaseStoreError("SUPABASE_URL is required for face photo storage")
        path = f"{user_id}/{uuid4().hex}.jpg"
        http = await self._http()
        url = (
            self.settings.supabase_url.rstrip("/")
            + "/storage/v1/object/employee-face-photos/"
            + path
        )
        try:
            response = await http.post(
                url,
                headers={"Content-Type": "image/jpeg", "x-upsert": "true"},
                content=image,
            )
        except httpx.TimeoutException as exc:
            raise SupabaseStoreError(
                "Supabase timed out while uploading the enrollment photo"
            ) from exc
        except httpx.RequestError as exc:
            raise SupabaseStoreError(
                "Could not reach Supabase Storage to upload the enrollment photo"
            ) from exc
        if response.status_code >= 400:
            raise SupabaseStoreError(
                f"Enrollment photo upload failed: {response.status_code} {response.text}"
            )
        return path

    async def revoke(self, user_id: str) -> None:
        http = await self._http()
        profile = await self.get_profile(user_id)
        photo_path = profile.get("enrollment_photo_path") if profile else None
        if photo_path:
            await self._delete_enrollment_photo(photo_path)
        now = datetime.now(timezone.utc).isoformat()
        r = await http.patch(
            "/employee_face_profiles",
            params={"user_id": f"eq.{user_id}"},
            json={
                "embeddings": [],
                "sample_count": 0,
                "enrollment_photo_path": None,
                "revoke_at": now,
                "updated_at": now,
            },
        )
        if r.status_code >= 400:
            raise SupabaseStoreError(f"revoke failed: {r.status_code} {r.text}")

    async def _delete_enrollment_photo(self, path: str) -> None:
        if not self.settings.supabase_url:
            raise SupabaseStoreError(
                "SUPABASE_URL is required to delete the enrollment photo"
            )
        http = await self._http()
        url = (
            self.settings.supabase_url.rstrip("/")
            + "/storage/v1/object/employee-face-photos"
        )
        response = await http.request("DELETE", url, json={"prefixes": [path]})
        if response.status_code >= 400:
            raise SupabaseStoreError(
                "Could not delete the private enrollment photo: "
                f"{response.status_code} {response.text}"
            )

    async def insert_event(
        self,
        *,
        user_id: str,
        purpose: str,
        success: bool,
        distance: float | None,
        user_agent: str | None,
    ) -> str | None:
        http = await self._http()
        r = await http.post(
            "/face_verification_events",
            json={
                "user_id": user_id,
                "purpose": purpose,
                "success": success,
                "distance": distance,
                "user_agent": user_agent,
            },
        )
        if r.status_code >= 400:
            # Audit failure should not break verify response path silently forever —
            # raise so caller can log; verify still returns match result separately.
            raise SupabaseStoreError(f"insert_event failed: {r.status_code} {r.text}")
        rows = r.json()
        if isinstance(rows, list) and rows:
            return rows[0].get("id")
        if isinstance(rows, dict):
            return rows.get("id")
        return None
