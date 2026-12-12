#!/usr/bin/env python3
"""Validate dataset metadata against the annotation schema and content library.

  python scripts/validate_dataset.py --subset synthetic_demo
  python scripts/validate_dataset.py --subset real_child_speech
  python scripts/validate_dataset.py --file dataset/synthetic_demo/metadata.json --subset synthetic_demo
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "backend"))

from app.dataset import loader, validator  # noqa: E402
from app.services import content_service  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--subset", default="synthetic_demo", choices=list(loader.SUBSETS))
    ap.add_argument("--file", help="Explicit CSV/JSON metadata file")
    ap.add_argument("--skip-audio", action="store_true")
    a = ap.parse_args()
    root = ROOT / "dataset"
    path = Path(a.file) if a.file else loader.subset_path(root, a.subset)
    if not path.exists():
        print(f"No metadata at {path}. (The real dataset stays empty until consented recordings exist.)")
        return 0
    df = loader.load_any(path)
    rep = validator.validate(df, subset=a.subset, known_target_ids=content_service.target_ids(),
                             audio_root=root / a.subset, check_audio=not a.skip_audio)
    print(json.dumps(rep.as_dict(), ensure_ascii=False, indent=2))
    return 0 if rep.ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
