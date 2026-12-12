"""Selects and lazily loads the configured ASR engine.

Engines are loaded once per process. If PyTorch/Transformers or the weights are not
available, the engine reports itself as unavailable - it never fabricates transcriptions.
"""
from __future__ import annotations

import logging
import threading
from typing import Optional, Protocol

import numpy as np

from app.config import Settings, get_settings
from app.schemas.speech import TranscriptionResult

log = logging.getLogger("bolo.asr")


class AsrEngine(Protocol):
    name: str

    def is_available(self) -> bool: ...

    def transcribe(self, samples: np.ndarray, sample_rate: int) -> TranscriptionResult: ...


class DisabledEngine:
    name = "disabled"

    def is_available(self) -> bool:
        return False

    def transcribe(self, samples: np.ndarray, sample_rate: int) -> TranscriptionResult:
        return TranscriptionResult(
            transcription=None, confidence=None, model_name=self.name, model_available=False,
            error="Speech recognition is disabled (ASR_MODEL=disabled).",
        )


_lock = threading.Lock()
_engine: Optional[AsrEngine] = None
_override: Optional[AsrEngine] = None


def build_engine(settings: Settings) -> AsrEngine:
    if settings.asr_model == "wav2vec2_urdu":
        from app.ml.wav2vec_service import Wav2Vec2UrduEngine

        return Wav2Vec2UrduEngine(settings.model_path or None, device=settings.asr_device)
    if settings.asr_model == "whisper":
        from app.ml.whisper_service import WhisperEngine

        return WhisperEngine(settings.whisper_model_path, device=settings.asr_device)
    return DisabledEngine()


def get_engine() -> AsrEngine:
    global _engine
    if _override is not None:
        return _override
    with _lock:
        if _engine is None:
            _engine = build_engine(get_settings())
        return _engine


def set_engine_override(engine: Optional[AsrEngine]) -> None:
    """Used by tests to inject a deterministic engine."""
    global _override
    _override = engine
