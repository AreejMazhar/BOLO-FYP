"""ASR evaluation (WER/CER) on REAL, consented, annotated recordings only.

Synthetic demo records are rejected outright so fabricated data can never produce metrics.
Usage: python -m app.ml.evaluation --subset real_child_speech
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from app.config import get_settings
from app.dataset import loader
from app.ml.model_loader import get_engine
from app.services import audio_service, comparison_service, content_service


class SyntheticDataError(ValueError):
    pass


def evaluate(df, audio_root: Path) -> dict:
    if (df["data_status"] == "SYNTHETIC_DEMO_ONLY").any():
        raise SyntheticDataError("Refusing to evaluate: synthetic demo records present.")
    usable = df[df["audio_path"].notna() & (df["data_status"].isin(["REAL_VALIDATED", "ADULT_REFERENCE"]))]
    if usable.empty:
        return {"evaluated": 0, "note": "No validated real recordings available yet."}
    engine = get_engine()
    if not engine.is_available():
        return {"evaluated": 0, "note": f"ASR engine {engine.name} is unavailable."}
    refs, hyps, rows = [], [], []
    for _, r in usable.iterrows():
        target = content_service.target(r["target_id"])
        audio = audio_service.preprocess((audio_root / r["audio_path"]).read_bytes(), max_seconds=60,
                                         max_size=100 * 1024 * 1024)
        res = engine.transcribe(audio.samples, audio.sample_rate)
        refs.append(target["urduWord"])
        hyps.append(res.transcription or "")
        rows.append({"audio_id": r["audio_id"], "target": target["urduWord"], "hyp": res.transcription,
                     "confidence": res.confidence, "human_label": r.get("pronunciation_label")})
    rates = comparison_service.error_rates(refs, hyps)
    return {"evaluated": len(rows), "model": engine.name, **rates, "rows": rows}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--subset", default="real_child_speech", choices=["real_child_speech", "adult_reference"])
    ap.add_argument("--out", default=None)
    a = ap.parse_args()
    root = Path(get_settings().dataset_root)
    df = loader.load_csv(loader.subset_path(root, a.subset))
    result = evaluate(df, root / a.subset)
    text = json.dumps(result, ensure_ascii=False, indent=2)
    if a.out:
        Path(a.out).write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
