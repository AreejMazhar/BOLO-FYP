"""Authentication and ownership dependencies.

Every protected endpoint verifies a Firebase ID token, then checks that the requested child
belongs to the authenticated parent. Child IDs from the client are never trusted on their own.
"""
from __future__ import annotations

import logging
from dataclasses import dataclass

from fastapi import Depends, Header, HTTPException, status

from app.config import Settings, get_settings
from app.services.repository import Repository, get_repository

log = logging.getLogger("bolo.auth")
DEV_PREFIX = "dev:"


@dataclass
class Parent:
    uid: str
    email: str | None = None


def current_parent(authorization: str | None = Header(default=None), settings: Settings = Depends(get_settings)) -> Parent:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Missing bearer token",
                            headers={"WWW-Authenticate": "Bearer"})
    token = authorization[7:].strip()
    if token.startswith(DEV_PREFIX):
        if not settings.dev_bypass_active:
            raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Development tokens are disabled")
        uid = token[len(DEV_PREFIX):]
        if not uid or "/" in uid:
            raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid development token")
        return Parent(uid=uid)
    try:
        from app.services.firebase_service import verify_id_token

        claims = verify_id_token(token)
    except Exception:
        log.info("ID token verification failed")
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired token")
    return Parent(uid=claims["uid"], email=claims.get("email"))


def repository() -> Repository:
    return get_repository()


def _dev_memory_autocreate(repo: Repository) -> bool:
    from app.services.repository import MemoryRepository

    return isinstance(repo, MemoryRepository) and get_settings().environment == "development"


def owned_child(child_id: str, parent: Parent, repo: Repository) -> dict:
    child = repo.get_child(parent.uid, child_id)
    if child is None and _dev_memory_autocreate(repo):
        # Local development only: the in-memory store has no copy of the Firestore profile, so
        # create a placeholder scoped to THIS parent's uid (cannot expose another family's data).
        repo.put_child(parent.uid, child_id, {"name": None, "age": None, "placeholder": True})
        child = repo.get_child(parent.uid, child_id)
    if child is None:
        # 404 rather than 403 so the existence of other families' children is not revealed.
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Child profile not found")
    return child
