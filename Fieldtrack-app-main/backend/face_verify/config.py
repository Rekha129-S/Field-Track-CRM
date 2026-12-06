"""Environment configuration for FieldTrack face_verify service."""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=Path(__file__).with_name(".env"),
        extra="ignore",
    )

    # Supabase
    supabase_url: str = ""
    supabase_service_role_key: str = ""
    supabase_jwt_secret: str = ""  # Project JWT secret (Settings → API → JWT Secret)
    supabase_anon_key: str = ""

    # Match (FaceAttend defaults)
    match_threshold: float = Field(default=0.65, gt=0, le=2)
    max_stored_samples: int = Field(default=30, ge=3, le=100)
    model_id: str = "face-api-recognition-net-1.7.13"
    consent_version: str = "fieldtrack-face-v1"

    # Brute-force guard: failed check-in verifications allowed per employee per window.
    max_failed_attempts: int = Field(default=10, ge=3, le=100)
    failed_window_minutes: int = Field(default=10, ge=1, le=240)

    # Optional blink challenge; face matching and captured-image validation remain required.
    require_blink_default: bool = False

    # CORS (Flutter web / PWA origin)
    cors_origins: str = ""

    host: str = "0.0.0.0"
    port: int = 8088


@lru_cache
def get_settings() -> Settings:
    return Settings()
