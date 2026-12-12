"""Firebase Admin SDK integration: ID-token verification, Firestore and Storage clients."""
from __future__ import annotations

import logging
from functools import lru_cache
from typing import Optional

from app.config import get_settings

log = logging.getLogger("bolo.firebase")


class FirebaseNotConfigured(RuntimeError):
    pass


@lru_cache
def _app():
    import firebase_admin
    from firebase_admin import credentials

    s = get_settings()
    if firebase_admin._apps:
        return firebase_admin.get_app()
    opts = {}
    if s.firebase_project_id:
        opts["projectId"] = s.firebase_project_id
    if s.firebase_storage_bucket:
        opts["storageBucket"] = s.firebase_storage_bucket
    if s.firebase_credentials_path:
        cred = credentials.Certificate(s.firebase_credentials_path)
    else:
        try:
            cred = credentials.ApplicationDefault()
        except Exception as exc:
            raise FirebaseNotConfigured(
                "Set FIREBASE_CREDENTIALS_PATH to a service-account JSON or configure Application Default Credentials."
            ) from exc
    return firebase_admin.initialize_app(cred, opts or None)


def verify_id_token(token: str) -> dict:
    from firebase_admin import auth

    return auth.verify_id_token(token, app=_app(), check_revoked=False)


def firestore_client():
    from firebase_admin import firestore

    return firestore.client(app=_app())


def upload_retained_audio(path: str, wav_bytes: bytes) -> Optional[str]:
    """Upload audio to Firebase Storage. Callers must already have checked retention + consent."""
    from firebase_admin import storage

    bucket = storage.bucket(app=_app())
    blob = bucket.blob(path)
    blob.upload_from_string(wav_bytes, content_type="audio/wav")
    return path


def delete_retained_audio(prefix: str) -> int:
    """Delete every stored recording under `prefix`; returns how many were removed."""
    from firebase_admin import storage

    bucket = storage.bucket(app=_app())
    blobs = list(bucket.list_blobs(prefix=prefix))
    for b in blobs:
        b.delete()
    return len(blobs)
