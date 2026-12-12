#!/usr/bin/env python3
"""Copy the canonical content library into the Flutter assets so the app and backend agree.
Run after editing content/content_library.json."""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
src = ROOT / "content" / "content_library.json"
dst = ROOT / "mobile" / "assets" / "content" / "content_library.json"
dst.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(src, dst)
print(f"Synced {src} -> {dst}")
