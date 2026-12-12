"""Metadata validation. Never alters annotation labels."""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

import pandas as pd
import soundfile as sf

from app.dataset import annotations as A


@dataclass
class Issue:
    row: Optional[int]
    audio_id: Optional[str]
    level: str  # error | warning
    message: str


@dataclass
class ValidationReport:
    subset: str
    total_records: int
    valid_records: int
    errors: list[Issue] = field(default_factory=list)
    warnings: list[Issue] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.errors

    def as_dict(self) -> dict:
        return {
            "subset": self.subset, "ok": self.ok, "total_records": self.total_records,
            "valid_records": self.valid_records,
            "errors": [i.__dict__ for i in self.errors], "warnings": [i.__dict__ for i in self.warnings],
        }


def _isnull(v) -> bool:
    try:
        return v is None or bool(pd.isna(v))
    except (TypeError, ValueError):
        return False


def validate(df: pd.DataFrame, *, subset: str, known_target_ids: set[str], audio_root: Path,
             check_audio: bool = True) -> ValidationReport:
    is_synthetic = subset == "synthetic_demo"
    required = A.REQUIRED_SYNTHETIC if is_synthetic else A.COLUMNS
    rep = ValidationReport(subset=subset, total_records=len(df), valid_records=0)

    missing = [c for c in required if c not in df.columns]
    if missing:
        rep.errors.append(Issue(None, None, "error", f"Missing required columns: {missing}"))
        return rep

    dup = df["audio_id"][df["audio_id"].duplicated(keep=False)]
    for a in sorted(set(dup.dropna())):
        rep.errors.append(Issue(None, a, "error", "Duplicate audio_id"))

    for i, raw in df.iterrows():
        r = {k: (None if _isnull(v) else v) for k, v in raw.items()}
        row_errors: list[str] = []
        aid = r.get("audio_id")
        if not aid:
            row_errors.append("audio_id is empty")
        if r.get("target_id") not in known_target_ids:
            row_errors.append(f"Unknown target_id {r.get('target_id')!r} (not in content library)")
        if A.canonical(r.get("pronunciation_label"), A.PRONUNCIATION_LABELS) is None:
            row_errors.append(f"Invalid pronunciation_label {r.get('pronunciation_label')!r}")
        if A.canonical(r.get("error_type"), A.ERROR_TYPES) is None:
            row_errors.append(f"Invalid error_type {r.get('error_type')!r}")
        if A.canonical(r.get("audio_quality"), A.AUDIO_QUALITY) is None:
            row_errors.append(f"Invalid audio_quality {r.get('audio_quality')!r}")
        status = r.get("data_status")
        if status not in A.DATA_STATUS:
            row_errors.append(f"Invalid data_status {status!r}")
        if is_synthetic and status != "SYNTHETIC_DEMO_ONLY":
            row_errors.append("Synthetic subset may only contain SYNTHETIC_DEMO_ONLY records")
        if not is_synthetic and status == "SYNTHETIC_DEMO_ONLY":
            row_errors.append("Synthetic records must not be mixed into real datasets")
        try:
            age = int(r.get("age"))
            if subset == "real_child_speech" and not 5 <= age <= 8:
                rep.warnings.append(Issue(i, aid, "warning", f"Age {age} is outside the 5-8 target range"))
        except (TypeError, ValueError):
            if subset != "adult_reference":
                row_errors.append("age must be an integer")
        if subset == "real_child_speech":
            consent = r.get("consent_status")
            if consent != "granted":
                row_errors.append(f"consent_status must be 'granted' for real child recordings (got {consent!r})")

        path = r.get("audio_path")
        if is_synthetic:
            if path:
                row_errors.append("Synthetic demo records must have audio_path = null")
        elif not path:
            row_errors.append("audio_path is required for real recordings")
        elif check_audio:
            full = (audio_root / path).resolve()
            if audio_root.resolve() not in full.parents:
                row_errors.append("audio_path escapes the dataset directory")
            elif not full.exists():
                row_errors.append(f"Audio file not found: {path}")
            else:
                try:
                    info = sf.info(str(full))
                    if info.samplerate != 16000 or info.channels != 1:
                        rep.warnings.append(Issue(i, aid, "warning",
                            f"{info.samplerate} Hz / {info.channels} ch - will be converted to 16 kHz mono"))
                    if info.frames == 0:
                        row_errors.append("Audio file is empty")
                except Exception:
                    row_errors.append("Audio file is unreadable or corrupted")

        if row_errors:
            rep.errors.extend(Issue(i, aid, "error", m) for m in row_errors)
        else:
            rep.valid_records += 1
    return rep
