#!/usr/bin/env python3
"""Upload content/content_library.json to Firestore (contentCategories, vocabularyTargets).

Requires FIREBASE_CREDENTIALS_PATH (service account). Re-run whenever you add vocabulary.
  python scripts/seed_content.py
"""
import json
import os
import sys
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, firestore

ROOT = Path(__file__).resolve().parent.parent


def main() -> int:
    cred_path = os.environ.get("FIREBASE_CREDENTIALS_PATH")
    if not cred_path:
        print("Set FIREBASE_CREDENTIALS_PATH to a service-account JSON file.")
        return 1
    firebase_admin.initialize_app(credentials.Certificate(cred_path))
    db = firestore.client()
    lib = json.loads((ROOT / "content" / "content_library.json").read_text(encoding="utf-8"))
    batch = db.batch()
    for c in lib["categories"]:
        batch.set(db.collection("contentCategories").document(c["categoryId"]), c)
    for t in lib["targets"]:
        batch.set(db.collection("vocabularyTargets").document(t["targetId"]), t)
    batch.commit()
    print(f"Seeded {len(lib['categories'])} categories and {len(lib['targets'])} targets.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
