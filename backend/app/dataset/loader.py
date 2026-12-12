"""CSV / JSON metadata loading for synthetic, real and adult-reference datasets."""
from __future__ import annotations

import json
from pathlib import Path

import pandas as pd

SUBSETS = {
    "synthetic_demo": "synthetic_demo/metadata.csv",
    "real_child_speech": "real_child_speech/metadata.csv",
    "adult_reference": "adult_reference/metadata.csv",
}


def _clean(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    df.columns = [c.strip() for c in df.columns]
    return df.astype(object).where(pd.notna(df), None)


def load_csv(path: str | Path) -> pd.DataFrame:
    df = pd.read_csv(path, dtype=str, keep_default_na=False, na_values=["", "null", "NULL", "None"])
    return _clean(df)


def load_json(path: str | Path) -> pd.DataFrame:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    records = data["records"] if isinstance(data, dict) else data
    return _clean(pd.DataFrame(records).astype(object))


def load_any(path: str | Path) -> pd.DataFrame:
    p = Path(path)
    return load_json(p) if p.suffix.lower() == ".json" else load_csv(p)


def subset_path(root: str | Path, subset: str) -> Path:
    if subset not in SUBSETS:
        raise ValueError(f"Unknown subset {subset!r}; expected one of {sorted(SUBSETS)}")
    return Path(root) / SUBSETS[subset]
