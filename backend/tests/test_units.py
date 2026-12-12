from pathlib import Path

import numpy as np
import pandas as pd
import pytest

from app.dataset import loader, preprocessing, validator
from app.ml import bkt_service, evaluation
from app.services import audio_service, comparison_service, content_service
from tests.conftest import make_wav

DATASET = Path(__file__).resolve().parents[2] / "dataset"


# ---------- Urdu normalisation ----------
def test_normalize_arabic_variants():
    # Arabic yeh/kaf/heh map to Urdu forms; diacritics and tatweel removed
    assert comparison_service.normalize_urdu("كيلا") == "کیلا"
    assert comparison_service.normalize_urdu("سَیب") == "سیب"
    assert comparison_service.normalize_urdu("سـیب") == "سیب"
    assert comparison_service.normalize_urdu("  سیب،  ") == "سیب"
    assert comparison_service.normalize_urdu("پرنده") == comparison_service.normalize_urdu("پرندہ")
    assert comparison_service.normalize_urdu(None) == ""


def test_compare_statuses():
    c = comparison_service.compare("سیب", "یہ سیب ہے")
    assert c.contains_target and not c.is_empty
    c = comparison_service.compare("سیب", "کیلا")
    assert not c.contains_target and c.similarity is not None
    assert comparison_service.compare("سیب", "").is_empty


def test_error_rates():
    r = comparison_service.error_rates(["سیب"], ["سیب"])
    assert r["wer"] == 0.0 and r["cer"] == 0.0


# ---------- audio ----------
def test_audio_preprocess_resamples_to_mono_16k():
    p = audio_service.preprocess(make_wav(sr=44100, channels=2))
    assert p.sample_rate == 16000 and p.samples.ndim == 1
    assert p.info.original_channels == 2 and p.info.original_sample_rate == 44100


@pytest.mark.parametrize("data,code", [
    (b"", "empty_file"),
    (b"RIFFgarbage", "unreadable"),
])
def test_audio_invalid(data, code):
    with pytest.raises(audio_service.AudioValidationError) as e:
        audio_service.preprocess(data)
    assert e.value.code == code


def test_audio_too_short_and_silent():
    with pytest.raises(audio_service.AudioValidationError) as e:
        audio_service.preprocess(make_wav(seconds=0.1))
    assert e.value.code == "too_short"
    with pytest.raises(audio_service.AudioValidationError) as e:
        audio_service.preprocess(make_wav(amp=0.0))
    assert e.value.code == "silent"


def test_audio_too_large():
    with pytest.raises(audio_service.AudioValidationError) as e:
        audio_service.preprocess(make_wav(seconds=2), max_size=1000)
    assert e.value.code == "file_too_large"


# ---------- BKT ----------
def test_pybkt_matches_closed_form():
    p = bkt_service.BktParams()
    obs = [0, 1, 1, 0, 1, 1]
    assert bkt_service.pybkt_available()
    assert bkt_service.estimate_pybkt(obs, p) == pytest.approx(bkt_service.bkt_posterior_closed_form(obs, p), abs=1e-4)


def test_bkt_monotone_with_correct_answers():
    p = bkt_service.BktParams()
    a = bkt_service.estimate([1, 1], p).p_known
    b = bkt_service.estimate([1, 1, 1, 1], p).p_known
    assert b > a > p.prior


def test_bkt_fallback_is_labelled():
    e = bkt_service.estimate([1, 0, 1], bkt_service.BktParams(), engine="fallback")
    assert e.engine == bkt_service.FALLBACK_LABEL


def test_bkt_param_validation():
    with pytest.raises(ValueError):
        bkt_service.BktParams(guess=0.6, slip=0.5).validate()


# ---------- dataset ----------
def test_synthetic_csv_and_json_load_identically():
    csv = loader.load_csv(DATASET / "synthetic_demo/metadata.csv")
    js = loader.load_json(DATASET / "synthetic_demo/metadata.json")
    assert len(csv) == len(js) == 20
    assert list(csv["audio_id"]) == list(js["audio_id"])
    assert csv["audio_id"].is_unique
    assert set(csv["target_id"]) == content_service.target_ids()
    assert (csv["data_status"] == "SYNTHETIC_DEMO_ONLY").all()


def test_validator_flags_problems(tmp_path):
    df = loader.load_csv(DATASET / "synthetic_demo/metadata.csv").head(3).copy()
    df.loc[1, "audio_id"] = df.loc[0, "audio_id"]
    df.loc[2, "target_id"] = "pen_99"
    rep = validator.validate(df, subset="synthetic_demo", known_target_ids=content_service.target_ids(), audio_root=tmp_path)
    msgs = " ".join(i.message for i in rep.errors)
    assert "Duplicate audio_id" in msgs and "Unknown target_id" in msgs


def _real_row(**kw):
    row = {"audio_id": "R1", "speaker_id": "CHILD_01", "age": "6", "target_id": "food_03", "target_word": "سیب",
           "actual_transcription": None, "repetition": "1", "pronunciation_label": "Pending",
           "error_type": "Pending", "audio_quality": "Good", "reviewer": "NOT_REVIEWED",
           "audio_path": "audio/Child_01/R1.wav", "consent_status": "granted", "data_status": "REAL_RAW"}
    row.update(kw)
    return row


def test_validator_missing_audio_and_consent(tmp_path):
    df = pd.DataFrame([_real_row(), _real_row(audio_id="R2", consent_status="pending")])
    rep = validator.validate(df, subset="real_child_speech", known_target_ids=content_service.target_ids(), audio_root=tmp_path)
    msgs = [i.message for i in rep.errors]
    assert any("Audio file not found" in m for m in msgs)
    assert any("consent_status must be 'granted'" in m for m in msgs)


def test_preprocess_real_recording_keeps_pending_labels(tmp_path):
    audio_dir = tmp_path / "audio" / "Child_01"
    audio_dir.mkdir(parents=True)
    (audio_dir / "R1.wav").write_bytes(make_wav(sr=44100, channels=2))
    df = pd.DataFrame([_real_row()])
    rep = validator.validate(df, subset="real_child_speech", known_target_ids=content_service.target_ids(), audio_root=tmp_path)
    assert rep.ok, rep.as_dict()
    cleaned, log = preprocessing.preprocess_subset(df, audio_root=tmp_path, output_root=tmp_path / "out")
    assert log[0]["status"] == "ok"
    assert cleaned.loc[0, "pronunciation_label"] == "Pending"
    import soundfile as sf
    info = sf.info(str(tmp_path / "out" / "audio/Child_01/R1.wav"))
    assert info.samplerate == 16000 and info.channels == 1


def test_synthetic_records_rejected_from_real_and_evaluation():
    df = loader.load_csv(DATASET / "synthetic_demo/metadata.csv")
    rep = validator.validate(df, subset="real_child_speech", known_target_ids=content_service.target_ids(), audio_root=DATASET)
    assert not rep.ok
    with pytest.raises(evaluation.SyntheticDataError):
        evaluation.evaluate(df, DATASET)


def test_summary_counts():
    df = loader.load_csv(DATASET / "synthetic_demo/metadata.csv")
    s = preprocessing.summary(df)
    assert s["records"] == 20 and s["speakers"] == 1 and s["audio_quality"] == {"Not Available": 20}


def test_rewards_participation():
    from app.schemas.practice import ActivityType
    from app.services import rewards_service

    assert rewards_service.stars_for(ActivityType.LISTEN_PICK, completed=False) == 1
    sessions = [{"activity_type": "basket"}] * 5
    assert {"first_steps", "good_listener"} <= rewards_service.earned_badges(sessions, 10)
