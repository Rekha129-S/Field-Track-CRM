import httpx
import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

import auth_jwt
from auth_jwt import (
    AuthUser,
    require_manager_access,
    require_user,
    verify_with_supabase,
)
from config import Settings


@pytest.mark.asyncio
async def test_auth_fallback_resolves_employee_with_supabase():
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/auth/v1/user"
        assert request.headers["authorization"] == "Bearer asymmetric-token"
        assert request.headers["apikey"] == "publishable-key"
        return httpx.Response(
            200,
            json={
                "id": "employee-id",
                "email": "employee@example.test",
                "app_metadata": {"fieldtrack_role": "manager"},
            },
        )

    settings = Settings(
        supabase_url="https://project.supabase.co",
        supabase_anon_key="publishable-key",
    )
    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        user = await verify_with_supabase("asymmetric-token", settings, client)

    assert user.user_id == "employee-id"
    assert user.email == "employee@example.test"
    assert user.role == "authenticated"
    assert user.raw["app_metadata"]["fieldtrack_role"] == "manager"


def test_manager_access_requires_server_controlled_app_metadata():
    require_manager_access(
        AuthUser(
            "manager-id",
            "manager@example.test",
            "authenticated",
            {"app_metadata": {"fieldtrack_role": "manager"}},
        )
    )
    require_manager_access(
        AuthUser(
            "admin-id",
            "admin@example.test",
            "authenticated",
            {"app_metadata": {"fieldtrack_role": "admin"}},
        )
    )

    with pytest.raises(HTTPException) as error:
        require_manager_access(
            AuthUser(
                "employee-id",
                "employee@example.test",
                "authenticated",
                {"user_metadata": {"fieldtrack_role": "manager"}},
            )
        )

    assert error.value.status_code == 403


@pytest.mark.asyncio
async def test_auth_fallback_rejects_expired_or_invalid_supabase_token():
    settings = Settings(
        supabase_url="https://project.supabase.co",
        supabase_anon_key="publishable-key",
    )
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(
            lambda _: httpx.Response(401, json={"message": "invalid token"})
        )
    ) as client:
        with pytest.raises(HTTPException) as error:
            await verify_with_supabase("invalid-token", settings, client)

    assert error.value.status_code == 401


@pytest.mark.asyncio
async def test_require_user_falls_back_when_supabase_token_is_not_hs256(
    monkeypatch,
):
    async def verify(token, settings):
        assert token == "supabase-signed-token"
        return AuthUser("employee-id", None, "authenticated", {})

    monkeypatch.setattr(auth_jwt, "verify_with_supabase", verify)
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="supabase-signed-token",
    )
    settings = Settings(
        supabase_url="https://project.supabase.co",
        supabase_anon_key="publishable-key",
        supabase_jwt_secret="legacy-secret",
    )

    user = await require_user(credentials, settings)

    assert user.user_id == "employee-id"
