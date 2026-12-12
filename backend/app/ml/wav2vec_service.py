"""Wav2Vec2 XLS-R Urdu CTC engine (Hugging Face Transformers + PyTorch).

The default checkpoint is a community XLS-R model fine-tuned on Common Voice Urdu
(adult read speech). Its accuracy on children's Urdu speech is UNKNOWN until evaluated
on the project's consented dataset.
"""
from __future__ import annotations

import logging
import threading
from typing import Optional

import numpy as np

from app.schemas.speech import TranscriptionResult

log = logging.getLogger("bolo.asr.wav2vec2")

DEFAULT_CHECKPOINT = "kingabzpro/wav2vec2-large-xls-r-300m-Urdu"


class Wav2Vec2UrduEngine:
    def __init__(self, model_path: Optional[str] = None, device: str = "cpu"):
        self.model_path = model_path or DEFAULT_CHECKPOINT
        self.device = device
        self.name = f"wav2vec2_urdu:{self.model_path}"
        self._model = None
        self._processor = None
        self._load_error: Optional[str] = None
        self._lock = threading.Lock()

    def _load(self) -> None:
        if self._model is not None or self._load_error is not None:
            return
        with self._lock:
            if self._model is not None or self._load_error is not None:
                return
            try:
                import torch  # noqa: F401
                from transformers import Wav2Vec2ForCTC, Wav2Vec2Processor

                log.info("Loading Wav2Vec2 model %s", self.model_path)
                self._processor = Wav2Vec2Processor.from_pretrained(self.model_path)
                self._model = Wav2Vec2ForCTC.from_pretrained(self.model_path).to(self.device).eval()
            except Exception as exc:  # ImportError, OSError (no weights), etc.
                self._load_error = f"{type(exc).__name__}: {exc}"
                log.warning("Wav2Vec2 model unavailable: %s", self._load_error)

    def is_available(self) -> bool:
        self._load()
        return self._model is not None

    def transcribe(self, samples: np.ndarray, sample_rate: int) -> TranscriptionResult:
        self._load()
        if self._model is None:
            return TranscriptionResult(
                transcription=None, confidence=None, model_name=self.name,
                model_available=False, error=self._load_error or "model not loaded",
            )
        import torch

        inputs = self._processor(samples, sampling_rate=sample_rate, return_tensors="pt", padding=True)
        with torch.inference_mode():
            logits = self._model(inputs.input_values.to(self.device)).logits[0]
        probs = torch.softmax(logits, dim=-1)
        max_probs, ids = probs.max(dim=-1)
        text = self._processor.decode(ids.cpu().numpy())
        blank_id = self._processor.tokenizer.pad_token_id
        speech_frames = ids != blank_id
        if bool(speech_frames.any()):
            confidence = float(max_probs[speech_frames].mean())
        else:
            confidence = 0.0
        return TranscriptionResult(
            transcription=text.strip(), confidence=round(confidence, 4),
            model_name=self.name, model_available=True,
        )
