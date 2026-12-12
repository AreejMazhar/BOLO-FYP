"""Annotation schema for Bolo speech datasets."""
from __future__ import annotations

COLUMNS = [
    "audio_id", "speaker_id", "age", "target_id", "target_word", "actual_transcription",
    "repetition", "pronunciation_label", "error_type", "audio_quality", "reviewer",
    "audio_path", "consent_status", "data_status",
]
# The synthetic demo set predates consent tracking; consent_status is optional there.
REQUIRED_SYNTHETIC = [c for c in COLUMNS if c != "consent_status"]

PRONUNCIATION_LABELS = {"Correct", "Incorrect", "Unclear", "Pending"}
ERROR_TYPES = {"Substitution", "Omission", "Distortion", "None", "Pending"}
AUDIO_QUALITY = {"Good", "Noisy", "Clipped", "Unusable", "Not Available"}
CONSENT_STATUS = {"granted", "withdrawn", "pending", "not_applicable"}
DATA_STATUS = {"SYNTHETIC_DEMO_ONLY", "REAL_RAW", "REAL_VALIDATED", "REAL_EXCLUDED", "ADULT_REFERENCE"}


def canonical(value, allowed: set[str]):
    """Case/format-insensitive match to an allowed value (e.g. PENDING -> Pending,
    NOT_AVAILABLE -> Not Available). Returns None if not allowed."""
    if value is None:
        return None
    key = str(value).strip().replace("_", " ").lower()
    for a in allowed:
        if a.lower() == key:
            return a
    return None
