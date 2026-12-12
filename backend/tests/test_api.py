import uuid

from tests.conftest import CHILD, make_wav


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok"
    assert body["bkt_engine"] in ("pyBKT", "fallback-rule-based (not BKT)")


def test_content_endpoints(client):
    cats = client.get("/api/v1/content/categories").json()["categories"]
    assert len(cats) == 9
    assert sum(c["isActive"] for c in cats) == 4
    targets = client.get("/api/v1/content/targets").json()["targets"]
    assert len(targets) == 20
    apple = client.get("/api/v1/content/targets/food_03").json()
    assert apple["urduWord"] == "سیب" and apple["referenceAudioUrl"] is None
    assert client.get("/api/v1/content/targets/nope").status_code == 404


def test_missing_token_rejected(client):
    assert client.get(f"/api/v1/practice/history/{CHILD}").status_code == 401


def test_invalid_token_rejected(client):
    r = client.get(f"/api/v1/practice/history/{CHILD}", headers={"Authorization": "Bearer garbage"})
    assert r.status_code == 401


def test_unauthorized_child_access(client, auth):
    # parent_A must not see parent_B's child
    assert client.get("/api/v1/practice/history/child_other", headers=auth).status_code == 404
    assert client.get("/api/v1/adaptive/recommendation/child_other", headers=auth).status_code == 404
    assert client.get("/api/v1/reports/progress/child_other", headers=auth).status_code == 404


def test_dev_token_disabled_in_production(monkeypatch, client):
    from app.config import get_settings

    s = get_settings()
    monkeypatch.setattr(s, "environment", "production")
    r = client.get(f"/api/v1/practice/history/{CHILD}", headers={"Authorization": "Bearer dev:parent_A"})
    assert r.status_code == 401


def _attempt(activity="listen_pick", correct=True, target="food_03", attempt_id=None):
    return {
        "attempt_id": attempt_id or uuid.uuid4().hex,
        "child_id": CHILD,
        "activity_type": activity,
        "difficulty": "beginner",
        "outcomes": [{"target_id": target, "correct": correct}],
        "completed": True,
        "duration_ms": 30000,
    }


def test_practice_attempt_storage_and_idempotency(client, auth, repo):
    body = _attempt(attempt_id="attempt-001")
    r1 = client.post("/api/v1/practice/attempt", json=body, headers=auth)
    assert r1.status_code == 201
    first = r1.json()
    assert first["duplicate"] is False and first["stars_awarded"] == 2
    assert "first_steps" in first["new_badges"]
    r2 = client.post("/api/v1/practice/attempt", json=body, headers=auth)
    second = r2.json()
    assert second["duplicate"] is True and second["stars_awarded"] == 0
    assert second["total_stars"] == first["total_stars"]
    hist = client.get(f"/api/v1/practice/history/{CHILD}", headers=auth).json()
    assert hist["count"] == 1


def test_practice_rejects_unknown_target(client, auth):
    r = client.post("/api/v1/practice/attempt", json=_attempt(target="pen_01"), headers=auth)
    assert r.status_code == 422


def test_adaptive_needs_more_data_then_progress(client, auth):
    r = client.post("/api/v1/practice/attempt", json=_attempt(), headers=auth).json()
    assert r["adaptive"][0]["recommendation"] == "needs_more_data"
    for _ in range(5):
        r = client.post("/api/v1/practice/attempt", json=_attempt(), headers=auth).json()
    st = r["adaptive"][0]
    assert st["recommendation"] == "progress" and st["mastered"] is True
    assert st["engine"] == "pyBKT"
    rec = client.get(f"/api/v1/adaptive/recommendation/{CHILD}", headers=auth).json()
    assert any(s["target_id"] == "food_03" for s in rec["ready_to_progress"])
    assert "food_03" not in rec["needs_more_data"]


def test_adaptive_repeat_recommendation(client, auth):
    for c in (False, False, False, True):
        r = client.post("/api/v1/practice/attempt", json=_attempt(target="ani_01", correct=c), headers=auth).json()
    assert r["adaptive"][0]["recommendation"] == "repeat"
    rec = client.get(f"/api/v1/adaptive/recommendation/{CHILD}", headers=auth).json()
    assert rec["next_target_ids"][0] == "ani_01"


def test_inconclusive_outcomes_ignored_by_bkt(client, auth):
    body = _attempt(activity="guided_speech")
    body["outcomes"] = [{"target_id": "obj_01", "correct": None, "recognition_status": "inconclusive"}]
    r = client.post("/api/v1/practice/attempt", json=body, headers=auth).json()
    assert r["adaptive"][0]["observations"] == 0
    assert r["stars_awarded"] == 3  # participation still rewarded


def test_speech_analyze_model_unavailable(client, auth):
    # ASR_MODEL=disabled in tests -> must NOT fabricate a result
    files = {"audio": ("a.wav", make_wav(), "audio/wav")}
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "model_unavailable"
    assert body["raw_transcription"] is None
    assert body["audio_retained"] is False


def test_speech_analyze_recognized(client, auth, fake_engine):
    files = {"audio": ("a.wav", make_wav(sr=48000, channels=2), "audio/wav")}
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    body = r.json()
    assert body["status"] == "recognized_target"
    assert body["audio"]["processed_sample_rate"] == 16000
    assert body["audio"]["original_channels"] == 2
    assert body["child_message"] in ("Bohat Khoob!", "Shabash!")


def test_speech_analyze_different_and_inconclusive(client, auth, fake_engine):
    files = {"audio": ("a.wav", make_wav(), "audio/wav")}
    fake_engine.text = "کیلا"
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    assert r.json()["status"] == "different_word"
    assert r.json()["raw_transcription"] == "کیلا"
    fake_engine.confidence = 0.1
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    assert r.json()["status"] == "inconclusive"
    fake_engine.text, fake_engine.confidence = "", 0.9
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    assert r.json()["status"] == "empty_transcription"


def test_speech_analyze_bad_audio(client, auth, fake_engine):
    files = {"audio": ("a.wav", b"not audio at all", "audio/wav")}
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": CHILD}, headers=auth)
    assert r.json()["status"] == "processing_failed"
    assert "Let's try once more!" == r.json()["child_message"]


def test_speech_requires_owned_child(client, auth, fake_engine):
    files = {"audio": ("a.wav", make_wav(), "audio/wav")}
    r = client.post("/api/v1/speech/analyze", files=files, data={"target_id": "food_03", "child_id": "child_other"}, headers=auth)
    assert r.status_code == 404


def test_reports(client, auth):
    client.post("/api/v1/practice/attempt", json=_attempt(attempt_id="sess-report-1"), headers=auth)
    client.post("/api/v1/practice/attempt", json=_attempt(activity="guided_speech", target="ani_01"), headers=auth)
    prog = client.get(f"/api/v1/reports/progress/{CHILD}", headers=auth).json()
    assert prog["totals"]["sessions"] == 2
    assert prog["totals"]["speaking_attempts"] == 1
    cats = {c["categoryId"]: c for c in prog["categories"]}
    assert cats["urdu_alphabets"]["percent"] is None  # no fake progress for empty categories
    assert cats["food_drinks"]["percent"] == 20
    assert sum(prog["weekly"]["sessions_by_weekday"]) == 2
    sess = client.get("/api/v1/reports/session/sess-report-1", headers=auth).json()
    assert sess["targets"][0]["urduWord"] == "سیب"
    other = {"Authorization": "Bearer dev:parent_B"}
    assert client.get("/api/v1/reports/session/sess-report-1", headers=other).status_code == 404


def test_dataset_endpoints(client, auth):
    st = client.get("/api/v1/dataset/status", headers=auth).json()
    assert st["synthetic_demo"]["records"] == 20
    v = client.post("/api/v1/dataset/validate", json={"subset": "synthetic_demo"}, headers=auth).json()
    assert v["ok"] is True and v["valid_records"] == 20
    s = client.get("/api/v1/dataset/summary", headers=auth).json()
    assert s["targets_covered"] == 20 and s["pronunciation_label"] == {"Pending": 20}
    assert client.post("/api/v1/dataset/validate", json={"subset": "real_child_speech"}, headers=auth).status_code == 404


def test_delete_retained_audio(client, auth):
    r = client.delete(f"/api/v1/speech/retained/{CHILD}", headers=auth)
    assert r.status_code == 200 and r.json()["deleted"] == 0
    assert client.delete("/api/v1/speech/retained/child_other", headers=auth).status_code == 404
    assert client.delete(f"/api/v1/speech/retained/{CHILD}").status_code == 401
