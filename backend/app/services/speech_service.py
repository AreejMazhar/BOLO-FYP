"""Speech attempt pipeline: validate -> preprocess -> ASR -> normalise -> compare -> feedback."""
from __future__ import annotations

import logging
import random
from typing import Optional

from app.config import Settings
from app.ml.model_loader import get_engine
from app.schemas.speech import RecognitionStatus, SpeechAnalysis, TranscriptionResult
from app.services import audio_service, comparison_service

log = logging.getLogger("bolo.speech")

# Child-facing messages are always encouraging; no negative labels are shown to children.
CHILD_POSITIVE = [("Bohat Khoob!", "بہت خوب!"), ("Shabash!", "شاباش!")]
CHILD_TRY = [("Great Try!", "بہت اچھی کوشش!"), ("Wonderful! Keep practising!", "زبردست! مشق جاری رکھو!")]
CHILD_AGAIN = ("Let's try once more!", "آؤ ایک بار پھر کوشش کریں!")

RECOMMENDATIONS = {
    RecognitionStatus.RECOGNIZED_TARGET: "Continue to another familiar word, and revisit this one later.",
    RecognitionStatus.DIFFERENT_WORD: "Play the reference audio together, then encourage another attempt.",
    RecognitionStatus.EMPTY_TRANSCRIPTION: "Encourage another attempt in a quiet place, speaking clearly towards the phone.",
    RecognitionStatus.INCONCLUSIVE: "The result was inconclusive. Repeat the reference audio and try again.",
    RecognitionStatus.PROCESSING_FAILED: "The recording could not be processed. Please record again.",
    RecognitionStatus.MODEL_UNAVAILABLE: "Speech recognition is unavailable right now. The attempt was saved as practice only.",
}

PARENT_SUMMARY = {
    RecognitionStatus.RECOGNIZED_TARGET: "The model's transcription matched the target word.",
    RecognitionStatus.DIFFERENT_WORD: "The model transcribed a different word than the target.",
    RecognitionStatus.EMPTY_TRANSCRIPTION: "The model returned no transcription for this recording.",
    RecognitionStatus.INCONCLUSIVE: "The model's confidence was too low to report a result.",
    RecognitionStatus.PROCESSING_FAILED: "The recording failed audio validation or processing.",
    RecognitionStatus.MODEL_UNAVAILABLE: "No speech-recognition model was available to process this attempt.",
}


def _child_message(status: RecognitionStatus, rng: random.Random) -> tuple[str, str]:
    if status == RecognitionStatus.RECOGNIZED_TARGET:
        return rng.choice(CHILD_POSITIVE)
    if status in (RecognitionStatus.PROCESSING_FAILED, RecognitionStatus.EMPTY_TRANSCRIPTION):
        return CHILD_AGAIN
    return rng.choice(CHILD_TRY)


def classify(target_word: str, result: TranscriptionResult, min_confidence: float):
    cmp = comparison_service.compare(target_word, result.transcription)
    if not result.model_available:
        return RecognitionStatus.MODEL_UNAVAILABLE, cmp
    if result.error:
        return RecognitionStatus.PROCESSING_FAILED, cmp
    if cmp.is_empty:
        return RecognitionStatus.EMPTY_TRANSCRIPTION, cmp
    if result.confidence is not None and result.confidence < min_confidence:
        return RecognitionStatus.INCONCLUSIVE, cmp
    if cmp.contains_target:
        return RecognitionStatus.RECOGNIZED_TARGET, cmp
    return RecognitionStatus.DIFFERENT_WORD, cmp


def analyze(audio_bytes: bytes, target: dict, settings: Settings, rng: Optional[random.Random] = None) -> tuple[SpeechAnalysis, Optional[audio_service.ProcessedAudio]]:
    rng = rng or random.Random()
    target_word = target["urduWord"]
    engine = get_engine()
    try:
        processed = audio_service.preprocess(
            audio_bytes,
            target_sr=settings.audio_sample_rate,
            min_seconds=settings.min_audio_seconds,
            max_seconds=settings.max_audio_seconds,
            max_size=settings.max_audio_size,
        )
    except audio_service.AudioValidationError as exc:
        status = RecognitionStatus.PROCESSING_FAILED
        cm = _child_message(status, rng)
        return SpeechAnalysis(
            target_id=target["targetId"], target_word=target_word, status=status,
            normalized_target=comparison_service.normalize_urdu(target_word),
            model_name=engine.name, child_message=cm[0], child_message_urdu=cm[1],
            parent_summary=f"{PARENT_SUMMARY[status]} ({exc.message})",
            recommendation=RECOMMENDATIONS[status],
        ), None

    try:
        result = engine.transcribe(processed.samples, processed.sample_rate)
    except Exception as exc:  # never let inference crash the request
        log.exception("ASR inference failed")
        result = TranscriptionResult(transcription=None, confidence=None, model_name=engine.name,
                                     model_available=True, error=type(exc).__name__)

    status, cmp = classify(target_word, result, settings.asr_min_confidence)
    cm = _child_message(status, rng)
    analysis = SpeechAnalysis(
        target_id=target["targetId"],
        target_word=target_word,
        status=status,
        raw_transcription=result.transcription,
        normalized_transcription=cmp.normalized_transcription or None,
        normalized_target=cmp.normalized_target,
        confidence=result.confidence,
        exploratory_similarity=cmp.similarity if status not in (RecognitionStatus.MODEL_UNAVAILABLE,) else None,
        model_name=result.model_name,
        audio=processed.info,
        child_message=cm[0],
        child_message_urdu=cm[1],
        parent_summary=PARENT_SUMMARY[status],
        recommendation=RECOMMENDATIONS[status],
    )
    return analysis, processed


def outcome_for_bkt(status: RecognitionStatus) -> Optional[bool]:
    """Only clear recognition outcomes become BKT evidence; everything else is ignored."""
    if status == RecognitionStatus.RECOGNIZED_TARGET:
        return True
    if status == RecognitionStatus.DIFFERENT_WORD:
        return False
    return None
