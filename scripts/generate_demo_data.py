#!/usr/bin/env python3
"""Generate the 20-record SYNTHETIC demo metadata (one per prototype target).

These records contain NO audio and NO transcriptions. They exist only to exercise the
dataset UI, loaders, validation and dataset-to-content mapping. Never use them for model
training or evaluation.
"""
from __future__ import annotations

import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COLUMNS = [
    "audio_id", "speaker_id", "age", "target_id", "target_word", "actual_transcription",
    "repetition", "pronunciation_label", "error_type", "audio_quality", "reviewer",
    "audio_path", "data_status",
]


def build() -> list[dict]:
    lib = json.loads((ROOT / "content" / "content_library.json").read_text(encoding="utf-8"))
    rows = []
    for i, t in enumerate(lib["targets"], start=1):
        rows.append({
            "audio_id": f"DEMO_{i:03d}_{t['targetId']}",
            "speaker_id": "DEMO_CHILD_01",
            "age": 6,
            "target_id": t["targetId"],
            "target_word": t["urduWord"],
            "actual_transcription": None,
            "repetition": 1,
            "pronunciation_label": "PENDING",
            "error_type": "PENDING",
            "audio_quality": "NOT_AVAILABLE",
            "reviewer": "NOT_REVIEWED",
            "audio_path": None,
            "data_status": "SYNTHETIC_DEMO_ONLY",
        })
    return rows


def main() -> None:
    rows = build()
    out = ROOT / "dataset" / "synthetic_demo"
    out.mkdir(parents=True, exist_ok=True)
    with (out / "metadata.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=COLUMNS)
        w.writeheader()
        for r in rows:
            w.writerow({k: ("" if v is None else v) for k, v in r.items()})
    (out / "metadata.json").write_text(json.dumps({
        "dataset": "synthetic_demo",
        "notice": "SYNTHETIC DEMONSTRATION METADATA ONLY. No audio, no real child speech. "
                  "Not for training or evaluation.",
        "records": rows,
    }, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {len(rows)} synthetic records to {out}")


if __name__ == "__main__":
    main()
