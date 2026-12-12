"""Audio validation and preprocessing (SoundFile + Librosa).

Pipeline: decode -> validate format/duration -> mono -> resample 16 kHz -> trim silence
-> quality checks. Raises AudioValidationError with a user-safe message on failure.
"""
from __future__ import annotations

import io
from dataclasses import dataclass

import librosa
import numpy as np
import soundfile as sf

from app.schemas.speech import AudioInfo

ALLOWED_FORMATS = {"WAV", "FLAC", "OGG"}
SILENCE_RMS = 0.003
QUIET_RMS = 0.01
CLIP_LEVEL = 0.999
CLIP_RATIO_LIMIT = 0.01


class AudioValidationError(ValueError):
    def __init__(self, code: str, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


@dataclass
class ProcessedAudio:
    samples: np.ndarray  # float32 mono at target_sr
    sample_rate: int
    info: AudioInfo


def decode(data: bytes, max_size: int) -> tuple[np.ndarray, int, int]:
    if not data:
        raise AudioValidationError("empty_file", "The audio file is empty.")
    if len(data) > max_size:
        raise AudioValidationError("file_too_large", f"Audio exceeds the {max_size} byte limit.")
    try:
        info = sf.info(io.BytesIO(data))
    except Exception as exc:  # soundfile raises RuntimeError/LibsndfileError
        raise AudioValidationError("unreadable", "The file is not a readable audio file.") from exc
    if info.format not in ALLOWED_FORMATS:
        raise AudioValidationError("unsupported_format", f"Unsupported audio format {info.format}. Use WAV.")
    try:
        samples, sr = sf.read(io.BytesIO(data), dtype="float32", always_2d=True)
    except Exception as exc:
        raise AudioValidationError("corrupted", "The audio data appears to be corrupted.") from exc
    if samples.size == 0:
        raise AudioValidationError("no_samples", "The audio contains no samples.")
    return samples, int(sr), int(info.channels)


def preprocess(
    data: bytes,
    *,
    target_sr: int = 16000,
    min_seconds: float = 0.3,
    max_seconds: float = 15.0,
    max_size: int = 5 * 1024 * 1024,
    trim: bool = True,
) -> ProcessedAudio:
    samples2d, sr, channels = decode(data, max_size)
    duration = samples2d.shape[0] / sr
    if duration < min_seconds:
        raise AudioValidationError("too_short", f"Recording is too short ({duration:.2f}s).")
    if duration > max_seconds:
        raise AudioValidationError("too_long", f"Recording is too long ({duration:.1f}s).")
    if not np.all(np.isfinite(samples2d)):
        raise AudioValidationError("corrupted", "The audio contains invalid sample values.")

    mono = samples2d.mean(axis=1).astype(np.float32)
    peak = float(np.max(np.abs(mono)))
    clipping_ratio = float(np.mean(np.abs(mono) >= CLIP_LEVEL))

    if sr != target_sr:
        mono = librosa.resample(mono, orig_sr=sr, target_sr=target_sr).astype(np.float32)

    if trim:
        trimmed, _ = librosa.effects.trim(mono, top_db=35)
        # keep a small amount if trimming removed nearly everything
        if trimmed.size >= int(0.1 * target_sr):
            mono = trimmed

    rms = float(np.sqrt(np.mean(np.square(mono)))) if mono.size else 0.0
    issues: list[str] = []
    if rms < SILENCE_RMS:
        raise AudioValidationError("silent", "No speech could be detected in the recording.")
    quality = "good"
    if rms < QUIET_RMS:
        quality = "too_quiet"
        issues.append("Recording is very quiet; hold the phone closer.")
    if clipping_ratio > CLIP_RATIO_LIMIT:
        quality = "clipped"
        issues.append("Recording is distorted (clipping); speak a little further from the microphone.")
    noise_floor = _noise_floor(mono, target_sr)
    if quality == "good" and noise_floor > 0 and rms / noise_floor < 3.0:
        quality = "noisy"
        issues.append("Background noise is high relative to speech.")

    info = AudioInfo(
        original_sample_rate=sr,
        original_channels=channels,
        duration_seconds=round(duration, 3),
        processed_sample_rate=target_sr,
        processed_duration_seconds=round(mono.size / target_sr, 3),
        rms=round(rms, 5),
        peak=round(peak, 5),
        clipping_ratio=round(clipping_ratio, 5),
        quality=quality,
        issues=issues,
    )
    return ProcessedAudio(samples=mono, sample_rate=target_sr, info=info)


def _noise_floor(x: np.ndarray, sr: int) -> float:
    frame = max(1, int(0.025 * sr))
    if x.size < frame * 4:
        return 0.0
    n = x.size // frame
    frames = x[: n * frame].reshape(n, frame)
    energies = np.sqrt(np.mean(frames**2, axis=1))
    return float(np.percentile(energies, 10))


def to_wav_bytes(samples: np.ndarray, sr: int) -> bytes:
    buf = io.BytesIO()
    sf.write(buf, samples, sr, format="WAV", subtype="PCM_16")
    return buf.getvalue()
