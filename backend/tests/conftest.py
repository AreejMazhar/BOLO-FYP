import io
import os
import sys
from pathlib import Path

import numpy as np
import pytest
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

os.environ.update({
    "ENVIRONMENT": "test",
    "AUTH_DEV_BYPASS": "true",
    "REPOSITORY_BACKEND": "memory",
    "ASR_MODEL": "disabled",
    "AUDIO_RETENTION_ENABLED": "false",
})

from app.config import get_settings  # noqa: E402

get_settings.cache_clear()

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402
from app.ml import model_loader  # noqa: E402
from app.schemas.speech import TranscriptionResult  # noqa: E402
from app.services import repository  # noqa: E402

PARENT = "parent_A"
OTHER = "parent_B"
CHILD = "child_1"


class FakeEngine:
    """Deterministic test double. Lives only in tests; never used by the running app."""

    name = "test-fake"

    def __init__(self, text="سیب", confidence=0.9, available=True):
        self.text, self.confidence, self.available = text, confidence, available

    def is_available(self):
        return self.available

    def transcribe(self, samples, sr):
        return TranscriptionResult(transcription=self.text, confidence=self.confidence,
                                   model_name=self.name, model_available=self.available)


def make_wav(seconds=1.0, sr=44100, channels=1, amp=0.3, freq=220.0) -> bytes:
    t = np.linspace(0, seconds, int(sr * seconds), endpoint=False)
    tone = (amp * np.sin(2 * np.pi * freq * t)).astype(np.float32)
    # amplitude envelope so it is speech-like (not constant)
    tone *= np.hanning(tone.size).astype(np.float32) * 0.5 + 0.5
    data = np.stack([tone] * channels, axis=1) if channels > 1 else tone
    buf = io.BytesIO()
    sf.write(buf, data, sr, format="WAV", subtype="PCM_16")
    return buf.getvalue()


@pytest.fixture
def repo():
    r = repository.MemoryRepository()
    r.put_child(PARENT, CHILD, {"name": "Ayan", "age": 7})
    r.put_child(OTHER, "child_other", {"name": "Other", "age": 6})
    repository.set_repository(r)
    yield r
    repository.set_repository(None)


@pytest.fixture
def client(repo):
    return TestClient(app)


@pytest.fixture
def auth():
    return {"Authorization": f"Bearer dev:{PARENT}"}


@pytest.fixture
def fake_engine():
    eng = FakeEngine()
    model_loader.set_engine_override(eng)
    yield eng
    model_loader.set_engine_override(None)
