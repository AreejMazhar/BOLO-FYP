from __future__ import annotations

import logging
import uuid

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status

from app.api.deps import Parent, current_parent, owned_child, repository
from app.config import Settings, get_settings
from app.ml.model_loader import get_engine
from app.schemas.speech import SpeechAnalysis, TranscriptionResult
from app.services import audio_service, content_service, speech_service
from app.services.repository import Repository

router = APIRouter(prefix="/api/v1/speech", tags=["speech"])
log = logging.getLogger("bolo.api.speech")


async def _read_limited(file: UploadFile, limit: int) -> bytes:
    data = await file.read(limit + 1)
    if len(data) > limit:
        raise HTTPException(status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, "Audio file too large")
    return data


@router.post("/transcribe", response_model=TranscriptionResult)
async def transcribe(audio: UploadFile = File(...), parent: Parent = Depends(current_parent),
                     settings: Settings = Depends(get_settings)):
    data = await _read_limited(audio, settings.max_audio_size)
    try:
        processed = audio_service.preprocess(data, target_sr=settings.audio_sample_rate,
                                             min_seconds=settings.min_audio_seconds,
                                             max_seconds=settings.max_audio_seconds, max_size=settings.max_audio_size)
    except audio_service.AudioValidationError as exc:
        raise HTTPException(422, {"code": exc.code, "message": exc.message})
    return get_engine().transcribe(processed.samples, processed.sample_rate)


@router.post("/analyze", response_model=SpeechAnalysis)
async def analyze(
    audio: UploadFile = File(...),
    target_id: str = Form(...),
    child_id: str = Form(...),
    retain_audio: bool = Form(False),
    parent: Parent = Depends(current_parent),
    repo: Repository = Depends(repository),
    settings: Settings = Depends(get_settings),
):
    child = owned_child(child_id, parent, repo)
    target = content_service.target(target_id)
    if target is None or not target.get("isActive"):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Unknown vocabulary target")
    data = await _read_limited(audio, settings.max_audio_size)
    analysis, processed = speech_service.analyze(data, target, settings)

    # Audio retention: only when enabled server-side, requested by the app, AND guardian consent recorded.
    if retain_audio and processed is not None:
        if settings.audio_retention_enabled and child.get("datasetConsent") is True:
            try:
                from app.services.firebase_service import upload_retained_audio

                path = f"retained_audio/{parent.uid}/{child_id}/{uuid.uuid4().hex}.wav"
                upload_retained_audio(path, audio_service.to_wav_bytes(processed.samples, processed.sample_rate))
                analysis.audio_retained = True
            except Exception:
                log.warning("Audio retention upload failed; audio discarded")
    # Raw bytes are never written to local disk; they go out of scope here.
    log.info("speech analyze target=%s status=%s", target_id, analysis.status.value)
    return analysis


@router.delete("/retained/{child_id}")
def delete_retained(child_id: str, parent: Parent = Depends(current_parent),
                    repo: Repository = Depends(repository), settings: Settings = Depends(get_settings)):
    """Permanently delete all recordings retained for one of the caller's children."""
    owned_child(child_id, parent, repo)
    deleted = 0
    if settings.repository_backend == "firestore":
        from app.services.firebase_service import delete_retained_audio

        deleted = delete_retained_audio(f"retained_audio/{parent.uid}/{child_id}/")
    log.info("retained audio deletion requested deleted=%d", deleted)
    return {"child_id": child_id, "deleted": deleted}
