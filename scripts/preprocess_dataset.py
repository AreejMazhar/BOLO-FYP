#!/usr/bin/env python3
"""Validate, then convert eligible recordings to mono 16 kHz WAV with silence trimmed.

Outputs: dataset/processed/<subset>/audio/... and metadata_clean.csv, plus summary.json.
Pending annotations are never converted into Correct/Incorrect.

  python scripts/preprocess_dataset.py --subset real_child_speech
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "backend"))

from app.dataset import loader, preprocessing, validator  # noqa: E402
from app.services import content_service  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--subset", default="real_child_speech", choices=list(loader.SUBSETS))
    a = ap.parse_args()
    root = ROOT / "dataset"
    path = loader.subset_path(root, a.subset)
    if not path.exists():
        print(f"No metadata at {path}. Copy metadata_template.csv to metadata.csv once recordings exist.")
        return 0
    df = loader.load_csv(path)
    rep = validator.validate(df, subset=a.subset, known_target_ids=content_service.target_ids(), audio_root=root / a.subset)
    if not rep.ok:
        print(json.dumps(rep.as_dict(), ensure_ascii=False, indent=2))
        print("Validation failed - fix errors before preprocessing.")
        return 1
    out = root / "processed" / a.subset
    cleaned, log = preprocessing.preprocess_subset(df, audio_root=root / a.subset, output_root=out / "audio")
    out.mkdir(parents=True, exist_ok=True)
    cleaned.to_csv(out / "metadata_clean.csv", index=False)
    summary = preprocessing.summary(df)
    (out / "summary.json").write_text(json.dumps({"summary": summary, "log": log}, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    print(f"Cleaned metadata -> {out / 'metadata_clean.csv'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
