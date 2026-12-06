"""Validate Supabase Auth JWTs and bind requests to auth.users.id."""
from __future__ import annotations

from dataclasses import dataclass
from typing import Annotated

import httpx
import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from config import Settings, get_settings

_bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class AuthUser:
    user_id: str
    email: str | None
    role: str | None
    raw: dict


def decode_supabase_jwt(token: str, settings: Settings) -> AuthUser:
    if not settings.supabase_jwt_secret:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="SUPABASE_JWT_SECRET is not configured",
        )
    payload = jwt.decode(
        token,
        settings.supabase_jwt_secret,
        algorithms=["HS256"],
        audience="authenticated",
    )

    sub = payload.get("sub")
    if not sub or not isinstance(sub, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token missing subject (sub)",
        )
    return AuthUser(
        user_id=sub,
        email=payload.get("email"),
        role=payload.get("role"),
        raw=payload,
    )


async def verify_with_supabase(
    token: str,
    settings: Settings,
    client: httpx.AsyncClient | None = None,
) -> AuthUser:
    if not settings.supabase_url or not settings.supabase_anon_key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Supabase Auth verification is not configured",
        )

    owns_client = client is None
    http = client or httpx.AsyncClient(timeout=10.0)
    try:
        response = await http.get(
            settings.supabase_url.rstrip("/") + "/auth/v1/user",
            headers={
                "apikey": settings.supabase_anon_key,
                "Authorization": f"Bearer {token}",
            },
        )
    except httpx.RequestError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not reach Supabase Auth to verify this session",
        ) from exc
    finally:
        if owns_client:
            await http.aclose()

    if response.status_code in (401, 403):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Supabase rejected the access token; sign in again",
        )
    if response.status_code >= 400:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Supabase Auth could not verify this session",
        )

    try:
        profile = response.json()
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Supabase Auth returned an invalid session response",
        ) from exc
    user_id = profile.get("id") if isinstance(profile, dict) else None
    if not isinstance(user_id, str) or not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Supabase Auth returned no user for this session",
        )
    return AuthUser(
        user_id=user_id,
        email=profile.get("email"),
        role="authenticated",
        raw={
            "id": user_id,
            "email": profile.get("email"),
            "app_metadata": profile.get("app_metadata", {}),
        },
    )


async def require_user(
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> AuthUser:
    if creds is None or not creds.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Bearer JWT required",
        )
    try:
        return decode_supabase_jwt(creds.credentials, settings)
    except jwt.PyJWTError:
        return await verify_with_supabase(creds.credentials, settings)


def require_manager_access(user: AuthUser) -> None:
    app_metadata = user.raw.get("app_metadata")
    fieldtrack_role = (
        app_metadata.get("fieldtrack_role")
        if isinstance(app_metadata, dict)
        else None
    )
    if fieldtrack_role not in {"manager", "admin"}:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Manager access is required",
        )
