"""Dataset preprocessing: mono 16 kHz conversion, silence trimming, unusable-audio detection,
summary statistics and cleaned-metadata export. Annotation labels are never changed."""
from __future__ import annotations

from pathlib import Path

import pandas as pd

from app.dataset import annotations as A
from app.services import audio_service


def preprocess_subset(df: pd.DataFrame, *, audio_root: Path, output_root: Path, sample_rate: int = 16000) -> tuple[pd.DataFrame, list[dict]]:
    """Returns cleaned metadata and a per-file processing log.

    Processed audio is written to output_root/<same relative path>. Records whose audio is
    unusable get `processing_status = unusable`; their pronunciation labels are left untouched.
    """
    out = df.copy()
    out["processed_audio_path"] = None
    out["processing_status"] = None
    out["processed_duration_s"] = None
    log: list[dict] = []
    for i, r in out.iterrows():
        path = r.get("audio_path")
        if r.get("data_status") == "SYNTHETIC_DEMO_ONLY" or path is None or pd.isna(path) or not path:
            out.at[i, "processing_status"] = "no_audio"
            continue
        src = audio_root / r["audio_path"]
        try:
            processed = audio_service.preprocess(src.read_bytes(), target_sr=sample_rate,
                                                 min_seconds=0.2, max_seconds=60, max_size=100 * 1024 * 1024)
        except FileNotFoundError:
            out.at[i, "processing_status"] = "missing"
            log.append({"audio_id": r["audio_id"], "status": "missing"})
            continue
        except audio_service.AudioValidationError as exc:
            out.at[i, "processing_status"] = "unusable"
            log.append({"audio_id": r["audio_id"], "status": "unusable", "reason": exc.code})
            continue
        dst = output_root / r["audio_path"]
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(audio_service.to_wav_bytes(processed.samples, processed.sample_rate))
        out.at[i, "processed_audio_path"] = str(Path(r["audio_path"]))
        out.at[i, "processing_status"] = "ok" if processed.info.quality == "good" else processed.info.quality
        out.at[i, "processed_duration_s"] = processed.info.processed_duration_seconds
        log.append({"audio_id": r["audio_id"], "status": "ok", "quality": processed.info.quality})
    return out, log


def summary(df: pd.DataFrame) -> dict:
    if df.empty:
        return {"records": 0}

    def counts(col: str, allowed: set[str] | None = None) -> dict:
        if col not in df.columns:
            return {}
        vals = df[col].map(lambda v: (A.canonical(v, allowed) if allowed else v) or "missing")
        return {str(k): int(v) for k, v in vals.value_counts().items()}

    return {
        "records": int(len(df)),
        "speakers": int(df["speaker_id"].nunique()) if "speaker_id" in df else 0,
        "targets_covered": int(df["target_id"].nunique()) if "target_id" in df else 0,
        "with_audio": int(df["audio_path"].notna().sum()) if "audio_path" in df else 0,
        "data_status": counts("data_status"),
        "pronunciation_label": counts("pronunciation_label", A.PRONUNCIATION_LABELS),
        "error_type": counts("error_type", A.ERROR_TYPES),
        "audio_quality": counts("audio_quality", A.AUDIO_QUALITY),
        "per_target": counts("target_id"),
    }


def split_synthetic_real(df: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    synth = df[df["data_status"] == "SYNTHETIC_DEMO_ONLY"]
    real = df[df["data_status"] != "SYNTHETIC_DEMO_ONLY"]
    return synth, real
