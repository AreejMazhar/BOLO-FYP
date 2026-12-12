# Architecture
Flutter (Riverpod, go_router) ⇄ FastAPI ⇄ Firebase (Auth, Firestore, Storage).
- **Auth:** Firebase ID token → `Authorization: Bearer`; backend verifies with firebase-admin and checks child ownership on every call (404 for others' children).
- **Speech:** app records WAV/M4A → `POST /api/v1/speech/analyze` → preprocess (mono 16 kHz, quality checks) → ASR engine (Wav2Vec2 default, Whisper optional) → Urdu normalisation + RapidFuzz → status in {recognized_target, different_word, inconclusive, unavailable}.
- **Adaptive:** pyBKT with fixed params (prior .2, learn .15, guess .2, slip .1; mastery ≥ .85 with ≥3 observations). Only recognized_target/different_word are evidence. If the server is unreachable the app writes to Firestore itself and labels adaptive state "fallback-rule-based (not BKT)".
- **Idempotency:** session id = client attempt id; duplicates never double-award stars.
- **Content:** one JSON library; missing audio/images degrade gracefully.
