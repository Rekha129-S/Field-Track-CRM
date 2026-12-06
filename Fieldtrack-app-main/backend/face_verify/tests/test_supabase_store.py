from __future__ import annotations

import json
import sys
from pathlib import Path

import httpx
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from config import Settings  # noqa: E402
from supabase_store import (  # noqa: E402
    EmployeeInviteConflict,
    FaceProfileAlreadyEnrolled,
    FaceProfileStore,
)


class _Response:
    status_code = 200
    text = ""

    def __init__(self, rows):
        self._rows = rows

    def json(self):
        return self._rows


class _HttpClient:
    def __init__(self, profile):
        self.profile = profile
        self.gets = []
        self.patches = []
        self.posts = []
        self.uploads = []
        self.deletes = []
        self.delete_methods = []

    async def get(self, *_args, **_kwargs):
        self.gets.append((_args, _kwargs))
        return _Response([self.profile] if self.profile else [])

    async def patch(self, path, **kwargs):
        self.patches.append((path, kwargs))
        return _Response([{"sample_count": len(kwargs["json"]["embeddings"])}])

    async def post(self, path, **kwargs):
        if "/storage/v1/object/" in path:
            self.uploads.append((path, kwargs))
            return _Response({})
        self.posts.append((path, kwargs))
        payload = kwargs["json"]
        return _Response([{"sample_count": len(payload.get("p_embeddings", []))}])

    async def request(self, method, path, **kwargs):
        self.delete_methods.append(method)
        self.deletes.append((path, kwargs))
        return _Response({})


def _store(profile):
    client = _HttpClient(profile)
    return FaceProfileStore(
        Settings(
            supabase_url="https://example.supabase.co",
            supabase_service_role_key="test-key",
        ),
        client=client,
    ), client


@pytest.mark.asyncio
async def test_storage_batch_delete_uses_delete_with_prefix_json():
    def handle(request: httpx.Request) -> httpx.Response:
        assert request.method == "DELETE"
        assert request.url.path == "/storage/v1/object/employee-face-photos"
        assert request.read().decode() == '{"prefixes":["employee-1/photo.jpg"]}'
        return httpx.Response(200, request=request)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handle)) as client:
        store = FaceProfileStore(
            Settings(supabase_url="https://example.supabase.co"),
            client=client,
        )
        await store._delete_enrollment_photo("employee-1/photo.jpg")


@pytest.mark.asyncio
async def test_invite_employee_uses_service_role_and_persists_identity_metadata():
    def handle(request: httpx.Request) -> httpx.Response:
        if request.method == "GET":
            assert request.url.path.endswith("/profiles")
            assert request.url.params["employee_code"] == "ilike.FT-100"
            assert request.headers["authorization"] == "Bearer service-key"
            return httpx.Response(200, json=[])

        assert request.method == "POST"
        assert request.url.path == "/auth/v1/invite"
        assert request.headers["apikey"] == "service-key"
        assert request.headers["authorization"] == "Bearer service-key"
        assert json.loads(request.content) == {
            "email": "new.employee@example.test",
            "data": {
                "full_name": "New Employee",
                "employee_code": "FT-100",
            },
        }
        return httpx.Response(
            200,
            json={"id": "employee-1", "email": "new.employee@example.test"},
        )

    async with httpx.AsyncClient(
        transport=httpx.MockTransport(handle),
        base_url="https://project.supabase.co/rest/v1",
        headers={
            "apikey": "service-key",
            "Authorization": "Bearer service-key",
        },
    ) as client:
        store = FaceProfileStore(
            Settings(
                supabase_url="https://project.supabase.co",
                supabase_service_role_key="service-key",
            ),
            client=client,
        )
        invited = await store.invite_employee(
            email="new.employee@example.test",
            full_name="New Employee",
            employee_code="FT-100",
        )

    assert invited == {
        "user_id": "employee-1",
        "email": "new.employee@example.test",
    }


@pytest.mark.asyncio
async def test_invite_employee_rejects_duplicate_employee_id_before_sending():
    def handle(request: httpx.Request) -> httpx.Response:
        assert request.method == "GET"
        return httpx.Response(200, json=[{"id": "existing-employee"}])

    async with httpx.AsyncClient(
        transport=httpx.MockTransport(handle),
        base_url="https://project.supabase.co/rest/v1",
    ) as client:
        store = FaceProfileStore(
            Settings(
                supabase_url="https://project.supabase.co",
                supabase_service_role_key="service-key",
            ),
            client=client,
        )
        with pytest.raises(EmployeeInviteConflict):
            await store.invite_employee(
                email="new.employee@example.test",
                full_name="New Employee",
                employee_code="FT-100",
            )


@pytest.mark.asyncio
async def test_active_face_profile_cannot_be_enrolled_twice():
    store, client = _store({
        "user_id": "employee-1",
        "revoke_at": None,
        "sample_count": 3,
    })

    with pytest.raises(FaceProfileAlreadyEnrolled):
        await store.upsert_enroll(
            user_id="employee-1",
            embeddings=[[0.1] * 128],
            enrollment_photo=b"jpeg",
            consent_version="v1",
            add_samples=False,
            max_stored=30,
            model_id="face-model",
            match_threshold=0.65,
        )

    assert client.patches == []
    assert client.posts == []


@pytest.mark.asyncio
async def test_empty_face_profile_can_be_enrolled_again():
    store, client = _store({
        "user_id": "employee-1",
        "revoke_at": None,
        "sample_count": 0,
    })

    await store.upsert_enroll(
        user_id="employee-1",
        embeddings=[[0.1] * 128] * 3,
        enrollment_photo=b"jpeg",
        consent_version="v1",
        add_samples=False,
        max_stored=30,
        model_id="face-model",
        match_threshold=0.65,
    )

    assert client.posts[0][0] == "/rpc/store_verified_employee_face_profile"


@pytest.mark.asyncio
async def test_revoked_profile_is_reactivated_through_verified_rpc():
    store, client = _store({
        "user_id": "employee-1",
        "revoke_at": "2026-01-01T00:00:00Z",
        "enrollment_photo_path": "employee-1/old.jpg",
    })

    result = await store.upsert_enroll(
        user_id="employee-1",
        embeddings=[[0.1] * 128] * 4,
        enrollment_photo=b"jpeg",
        consent_version="v1",
        add_samples=False,
        max_stored=30,
        model_id="face-model",
        match_threshold=0.65,
    )

    assert result["sample_count"] == 4
    assert result["photo_stored"] is True
    assert len(client.uploads) == 1
    assert client.uploads[0][1]["headers"]["Content-Type"] == "image/jpeg"
    assert len(client.posts) == 1
    assert client.posts[0][0] == "/rpc/store_verified_employee_face_profile"
    payload = client.posts[0][1]["json"]
    assert payload["p_user_id"] == "employee-1"
    assert payload["p_embeddings"] == [[0.1] * 128] * 4
    assert payload["p_match_threshold"] == 0.65
    assert client.patches == []
    assert client.deletes[-1][1]["json"] == {
        "prefixes": ["employee-1/old.jpg"],
    }


@pytest.mark.asyncio
@pytest.mark.parametrize("user_id", ["employee-1", "employee-2"])
async def test_enrollment_rpc_binds_profile_to_authenticated_employee(user_id):
    store, client = _store(None)

    await store.upsert_enroll(
        user_id=user_id,
        embeddings=[[0.2] * 128] * 3,
        enrollment_photo=b"jpeg",
        consent_version="v1",
        add_samples=False,
        max_stored=30,
        model_id="face-model",
        match_threshold=0.65,
    )

    assert len(client.posts) == 1
    assert client.posts[0][0] == "/rpc/store_verified_employee_face_profile"
    assert client.posts[0][1]["json"]["p_user_id"] == user_id
    assert client.gets[0][1]["params"]["user_id"] == f"eq.{user_id}"


@pytest.mark.asyncio
async def test_duplicate_face_rpc_error_is_reported_as_enrollment_conflict():
    class _DuplicateResponse(_Response):
        status_code = 409
        text = "Duplicate face is already registered to another employee."

    class _DuplicateClient(_HttpClient):
        async def post(self, path, **kwargs):
            if "/storage/v1/object/" in path:
                self.uploads.append((path, kwargs))
                return _Response({})
            self.posts.append((path, kwargs))
            return _DuplicateResponse([])

    client = _DuplicateClient(None)
    store = FaceProfileStore(
        Settings(
            supabase_url="https://example.supabase.co",
            supabase_service_role_key="test-key",
        ),
        client=client,
    )
    with pytest.raises(FaceProfileAlreadyEnrolled, match="Duplicate face"):
        await store.upsert_enroll(
            user_id="employee-3",
            embeddings=[[0.3] * 128] * 3,
            enrollment_photo=b"jpeg",
            consent_version="v1",
            add_samples=False,
            max_stored=30,
            model_id="face-model",
            match_threshold=0.65,
        )


@pytest.mark.asyncio
async def test_revoke_clears_template_reference_and_deletes_private_photo():
    store, client = _store({
        "user_id": "employee-1",
        "revoke_at": None,
        "enrollment_photo_path": "employee-1/enrollment.jpg",
    })

    await store.revoke("employee-1")

    assert client.patches[0][1]["json"]["enrollment_photo_path"] is None
    assert client.deletes[0][1]["json"] == {
        "prefixes": ["employee-1/enrollment.jpg"],
    }
    assert client.delete_methods == ["DELETE"]


@pytest.mark.asyncio
async def test_employee_identity_reads_name_and_code_from_profile():
    store, _ = _store({
        "full_name": "New Employee",
        "employee_code": "FT-100",
    })

    identity = await store.get_employee_identity("employee-1")

    assert identity == {
        "full_name": "New Employee",
        "employee_code": "FT-100",
    }
