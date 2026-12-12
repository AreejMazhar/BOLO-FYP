"""Environment-based configuration for the Bolo backend.

All values can be overridden with environment variables or a `.env` file.
Nothing secret is hard-coded here.
"""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_ROOT = Path(__file__).resolve().parent.parent
REPO_ROOT = BACKEND_ROOT.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    environment: Literal["development", "test", "production"] = "development"

    # Firebase
    firebase_project_id: str = ""
    firebase_credentials_path: str = ""
    firebase_storage_bucket: str = ""

    # Persistence: "firestore" in real deployments, "memory" for local dev/tests only.
    repository_backend: Literal["firestore", "memory"] = "memory"

    # Auth. The dev bypass is honoured ONLY when environment == development.
    auth_dev_bypass: bool = False

    # Speech recognition
    asr_model: Literal["wav2vec2_urdu", "whisper", "disabled"] = "wav2vec2_urdu"
    model_path: str = ""  # HF hub id or local dir; empty -> default for the selected model
    whisper_model_path: str = "openai/whisper-small"
    asr_device: str = "cpu"
    asr_min_confidence: float = 0.45  # below this -> inconclusive
    preload_model: bool = False

    # Audio
    upload_directory: str = str(BACKEND_ROOT / "tmp_uploads")
    max_audio_size: int = 5 * 1024 * 1024  # bytes
    audio_sample_rate: int = 16000
    min_audio_seconds: float = 0.3
    max_audio_seconds: float = 15.0
    audio_retention_enabled: bool = False

    # Adaptive learning (BKT) parameters
    bkt_prior: float = 0.2
    bkt_learn: float = 0.15
    bkt_guess: float = 0.2
    bkt_slip: float = 0.1
    bkt_mastery_threshold: float = 0.85
    bkt_min_observations: int = 3
    bkt_engine: Literal["pybkt", "fallback"] = "pybkt"

    # Content / dataset paths
    content_library_path: str = str(REPO_ROOT / "content" / "content_library.json")
    dataset_root: str = str(REPO_ROOT / "dataset")

    cors_origins: list[str] = Field(default_factory=lambda: ["*"])

    @property
    def dev_bypass_active(self) -> bool:
        return self.auth_dev_bypass and self.environment in ("development", "test")


@lru_cache
def get_settings() -> Settings:
    return Settings()
