from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import Any, Optional

from pydantic import BaseModel, Field, field_validator


class ActivityType(str, Enum):
    LISTEN_PICK = "listen_pick"
    BASKET = "basket"
    MEMORY = "memory"
    SEQUENCING = "sequencing"
    GUIDED_SPEECH = "guided_speech"
    PICTURE_NAMING = "picture_naming"
    LISTEN_THEN_SAY = "listen_then_say"


RECEPTIVE = {ActivityType.LISTEN_PICK, ActivityType.BASKET, ActivityType.MEMORY, ActivityType.SEQUENCING}
EXPRESSIVE = {ActivityType.GUIDED_SPEECH, ActivityType.PICTURE_NAMING, ActivityType.LISTEN_THEN_SAY}


class Difficulty(str, Enum):
    BEGINNER = "beginner"
    INTERMEDIATE = "intermediate"
    ADVANCED = "advanced"


class TargetOutcome(BaseModel):
    """Per-target observation inside one activity attempt.

    `correct` is None when the outcome is not usable as evidence (e.g. inconclusive speech).
    """

    target_id: str
    correct: Optional[bool] = None
    recognition_status: Optional[str] = None
    transcription: Optional[str] = None


class PracticeAttemptIn(BaseModel):
    attempt_id: str = Field(..., min_length=6, max_length=80, description="Client-generated idempotency key")
    child_id: str = Field(..., min_length=1, max_length=80)
    activity_type: ActivityType
    difficulty: Difficulty = Difficulty.BEGINNER
    outcomes: list[TargetOutcome] = Field(..., min_length=1, max_length=10)
    completed: bool = True
    duration_ms: int = Field(0, ge=0, le=60 * 60 * 1000)
    attempt_number: int = Field(1, ge=1, le=1000)
    recording_duration_ms: Optional[int] = Field(None, ge=0)
    model_name: Optional[str] = None
    details: dict[str, Any] = Field(default_factory=dict)

    @field_validator("attempt_id", "child_id")
    @classmethod
    def _safe_id(cls, v: str) -> str:
        if "/" in v or v.strip() != v:
            raise ValueError("ids may not contain '/' or surrounding whitespace")
        return v


class AdaptiveState(BaseModel):
    target_id: str
    p_known: float
    observations: int
    correct_observations: int
    mastered: bool
    recommendation: str  # repeat | progress | needs_more_data
    message: str
    engine: str  # "pyBKT" | "fallback-rule-based (not BKT)"
    updated_at: datetime


class PracticeAttemptOut(BaseModel):
    session_id: str
    duplicate: bool
    stars_awarded: int
    total_stars: int
    adaptive: list[AdaptiveState]
    new_badges: list[str] = Field(default_factory=list)


class AdaptiveUpdateIn(BaseModel):
    child_id: str
    target_ids: list[str] = Field(..., min_length=1, max_length=20)


class Recommendation(BaseModel):
    child_id: str
    practise_again: list[AdaptiveState]
    ready_to_progress: list[AdaptiveState]
    needs_more_data: list[str]
    next_target_ids: list[str]
    engine: str
    note: str = "Recommendations are practice suggestions only and do not predict clinical speech ability."
