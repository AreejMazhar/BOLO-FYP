"""Whisper engine (alternative ASR). Forced to Urdu transcription.

Confidence is the geometric-mean token probability of the generated sequence. Accuracy on
children's Urdu speech is UNKNOWN until evaluated.
"""
from __future__ import annotations

import logging
import threading
from typing import Optional

import numpy as np

from app.schemas.speech import TranscriptionResult

log = logging.getLogger("bolo.asr.whisper")


class WhisperEngine:
    def __init__(self, model_path: str = "openai/whisper-small", device: str = "cpu"):
        self.model_path = model_path
        self.device = device
        self.name = f"whisper:{model_path}"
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
                from transformers import WhisperForConditionalGeneration, WhisperProcessor

                self._processor = WhisperProcessor.from_pretrained(self.model_path)
                self._model = WhisperForConditionalGeneration.from_pretrained(self.model_path).to(self.device).eval()
            except Exception as exc:
                self._load_error = f"{type(exc).__name__}: {exc}"
                log.warning("Whisper model unavailable: %s", self._load_error)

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

        feats = self._processor(samples, sampling_rate=sample_rate, return_tensors="pt").input_features
        with torch.inference_mode():
            out = self._model.generate(
                feats.to(self.device), language="ur", task="transcribe",
                return_dict_in_generate=True, output_scores=True, max_new_tokens=32,
            )
        text = self._processor.batch_decode(out.sequences, skip_special_tokens=True)[0]
        scores = self._model.compute_transition_scores(out.sequences, out.scores, normalize_logits=True)[0]
        confidence = float(torch.exp(scores.mean())) if scores.numel() else 0.0
        return TranscriptionResult(
            transcription=text.strip(), confidence=round(confidence, 4),
            model_name=self.name, model_available=True,
        )
