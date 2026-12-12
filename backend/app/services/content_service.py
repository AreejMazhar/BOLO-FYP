"""Content library access. Adding vocabulary = adding records to content_library.json
(or Firestore `vocabularyTargets`), never changing activity code."""
from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path
from typing import Optional

from app.config import get_settings


@lru_cache
def _library() -> dict:
    path = Path(get_settings().content_library_path)
    with path.open(encoding="utf-8") as f:
        return json.load(f)


def reload() -> None:
    _library.cache_clear()


def categories(active_only: bool = False) -> list[dict]:
    cats = sorted(_library()["categories"], key=lambda c: c["sortOrder"])
    return [c for c in cats if c["isActive"]] if active_only else cats


def targets(category_id: Optional[str] = None, active_only: bool = True) -> list[dict]:
    items = _library()["targets"]
    if category_id:
        items = [t for t in items if t["categoryId"] == category_id]
    if active_only:
        items = [t for t in items if t["isActive"]]
    return items


def target(target_id: str) -> Optional[dict]:
    return next((t for t in _library()["targets"] if t["targetId"] == target_id), None)


def target_ids() -> set[str]:
    return {t["targetId"] for t in _library()["targets"]}
