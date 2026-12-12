from __future__ import annotations

from enum import Enum
from typing import Optional

from pydantic import BaseModel, Field


class RecognitionStatus(str, Enum):
    """Distinct outcomes of a speech attempt. None of these is a clinical judgement."""

    RECOGNIZED_TARGET = "recognized_target"
    DIFFERENT_WORD = "different_word"
    EMPTY_TRANSCRIPTION = "empty_transcription"
    INCONCLUSIVE = "inconclusive"
    PROCESSING_FAILED = "processing_failed"
    MODEL_UNAVAILABLE = "model_unavailable"


class AudioInfo(BaseModel):
    original_sample_rate: int
    original_channels: int
    duration_seconds: float
    processed_sample_rate: int
    processed_duration_seconds: float
    rms: float
    peak: float
    clipping_ratio: float
    quality: str  # good | noisy | clipped | too_quiet | unusable
    issues: list[str] = Field(default_factory=list)


class TranscriptionResult(BaseModel):
    transcription: Optional[str]
    confidence: Optional[float]
    model_name: str
    model_available: bool
    error: Optional[str] = None


class SpeechAnalysis(BaseModel):
    target_id: str
    target_word: str
    status: RecognitionStatus
    raw_transcription: Optional[str] = Field(None, description="Exactly what the model returned")
    normalized_transcription: Optional[str] = None
    normalized_target: str
    confidence: Optional[float] = None
    exploratory_similarity: Optional[float] = Field(
        None,
        description="RapidFuzz ratio 0-100. Exploratory only - NOT a pronunciation score.",
    )
    model_name: str
    audio: Optional[AudioInfo] = None
    child_message: str
    child_message_urdu: str
    parent_summary: str
    recommendation: str
    audio_retained: bool = False
    disclaimer: str = (
        "Speech recognition output is not proof of clinically correct pronunciation. "
        "Bolo does not diagnose speech disorders."
    )
