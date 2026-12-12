"""Persistence layer. Firestore in deployment; an in-memory store for local dev and tests.

Firestore layout (mirrors firebase/firestore.rules):
  users/{parentUid}/children/{childId}
  users/{parentUid}/children/{childId}/activitySessions/{sessionId}
  users/{parentUid}/children/{childId}/adaptiveState/{targetId}
  users/{parentUid}/children/{childId}/targetProgress/{targetId}
  users/{parentUid}/children/{childId}/rewards/{rewardId}
"""
from __future__ import annotations

import copy
import threading
from datetime import datetime, timezone
from typing import Any, Optional, Protocol


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Repository(Protocol):
    def get_child(self, parent_uid: str, child_id: str) -> Optional[dict]: ...
    def create_session_once(self, parent_uid: str, child_id: str, session_id: str, data: dict,
                            stars: int, badge_fn) -> tuple[bool, int, list[str]]: ...
    def list_sessions(self, parent_uid: str, child_id: str, limit: int = 500) -> list[dict]: ...
    def get_session(self, parent_uid: str, session_id: str) -> Optional[tuple[str, dict]]: ...
    def save_adaptive(self, parent_uid: str, child_id: str, target_id: str, data: dict) -> None: ...
    def list_adaptive(self, parent_uid: str, child_id: str) -> list[dict]: ...


class MemoryRepository:
    """Process-local store. Development and automated tests only - data is lost on restart."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self.children: dict[tuple[str, str], dict] = {}
        self.sessions: dict[tuple[str, str], dict[str, dict]] = {}
        self.adaptive: dict[tuple[str, str], dict[str, dict]] = {}

    # helpers for tests / dev seeding
    def put_child(self, parent_uid: str, child_id: str, data: dict) -> None:
        self.children[(parent_uid, child_id)] = {"childId": child_id, "totalStars": 0, "badges": [], **data}

    def get_child(self, parent_uid, child_id):
        c = self.children.get((parent_uid, child_id))
        return copy.deepcopy(c) if c else None

    def create_session_once(self, parent_uid, child_id, session_id, data, stars, badge_fn):
        with self._lock:
            child = self.children[(parent_uid, child_id)]
            bucket = self.sessions.setdefault((parent_uid, child_id), {})
            if session_id in bucket:
                return False, child.get("totalStars", 0), []
            bucket[session_id] = {**data, "sessionId": session_id, "starsAwarded": stars}
            child["totalStars"] = child.get("totalStars", 0) + stars
            new_badges = badge_fn(list(bucket.values()), child["totalStars"], child.get("badges", []))
            child["badges"] = sorted(set(child.get("badges", [])) | set(new_badges))
            return True, child["totalStars"], new_badges

    def list_sessions(self, parent_uid, child_id, limit=500):
        items = list(self.sessions.get((parent_uid, child_id), {}).values())
        items.sort(key=lambda s: s["createdAt"])
        return copy.deepcopy(items[-limit:])

    def get_session(self, parent_uid, session_id):
        for (p, c), bucket in self.sessions.items():
            if p == parent_uid and session_id in bucket:
                return c, copy.deepcopy(bucket[session_id])
        return None

    def save_adaptive(self, parent_uid, child_id, target_id, data):
        self.adaptive.setdefault((parent_uid, child_id), {})[target_id] = copy.deepcopy(data)

    def list_adaptive(self, parent_uid, child_id):
        return copy.deepcopy(list(self.adaptive.get((parent_uid, child_id), {}).values()))


class FirestoreRepository:
    def __init__(self, client: Any):
        self.db = client

    def _child_ref(self, parent_uid: str, child_id: str):
        return self.db.collection("users").document(parent_uid).collection("children").document(child_id)

    def get_child(self, parent_uid, child_id):
        snap = self._child_ref(parent_uid, child_id).get()
        return snap.to_dict() | {"childId": child_id} if snap.exists else None

    def create_session_once(self, parent_uid, child_id, session_id, data, stars, badge_fn):
        from google.cloud import firestore  # provided by firebase-admin

        child_ref = self._child_ref(parent_uid, child_id)
        session_ref = child_ref.collection("activitySessions").document(session_id)
        transaction = self.db.transaction()

        @firestore.transactional
        def run(tx):
            existing = session_ref.get(transaction=tx)
            child = child_ref.get(transaction=tx).to_dict() or {}
            if existing.exists:
                return False, child.get("totalStars", 0), []
            total = child.get("totalStars", 0) + stars
            sessions = [s.to_dict() for s in child_ref.collection("activitySessions").stream()]
            payload = {**data, "sessionId": session_id, "starsAwarded": stars}
            new_badges = badge_fn(sessions + [payload], total, child.get("badges", []))
            tx.set(session_ref, payload)
            tx.update(child_ref, {
                "totalStars": total,
                "badges": sorted(set(child.get("badges", [])) | set(new_badges)),
                "updatedAt": utcnow(),
            })
            return True, total, new_badges

        return run(transaction)

    def list_sessions(self, parent_uid, child_id, limit=500):
        q = (self._child_ref(parent_uid, child_id).collection("activitySessions")
             .order_by("createdAt").limit_to_last(limit))
        return [d.to_dict() for d in q.get()]

    def get_session(self, parent_uid, session_id):
        children = self.db.collection("users").document(parent_uid).collection("children").stream()
        for child in children:
            snap = child.reference.collection("activitySessions").document(session_id).get()
            if snap.exists:
                return child.id, snap.to_dict()
        return None

    def save_adaptive(self, parent_uid, child_id, target_id, data):
        self._child_ref(parent_uid, child_id).collection("adaptiveState").document(target_id).set(data)

    def list_adaptive(self, parent_uid, child_id):
        return [d.to_dict() for d in self._child_ref(parent_uid, child_id).collection("adaptiveState").stream()]


_repo: Optional[Repository] = None


def get_repository() -> Repository:
    global _repo
    if _repo is None:
        from app.config import get_settings

        s = get_settings()
        if s.repository_backend == "firestore":
            from app.services.firebase_service import firestore_client

            _repo = FirestoreRepository(firestore_client())
        else:
            if s.environment == "production":
                raise RuntimeError("REPOSITORY_BACKEND=memory is not allowed in production")
            _repo = MemoryRepository()
    return _repo


def set_repository(repo: Optional[Repository]) -> None:
    global _repo
    _repo = repo
