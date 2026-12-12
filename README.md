# Bolo — AI-Based Urdu Speech Therapy Support App for Children (FYP CS-8)

Android app (Flutter) + FastAPI backend for children aged 5–8 and their parents. Bolo **supports** speech practice; it does **not** diagnose
or score pronunciation clinically. Recognition results are one of: recognized target / different word / inconclusive / unavailable.

## Honest status
| Part | Status |
|---|---|
| Backend (FastAPI, BKT, dataset tools, Firebase service) | Written and **tested**: `cd backend && pip install -r requirements.txt && pytest` → 38 passed |
| Real ASR model (Wav2Vec2 XLS-R Urdu / Whisper) | Code written, **never run** (torch/transformers not installed where this was built). Without models the API returns an honest "unavailable" result — never a made-up transcript |
| Flutter app | Fully written but **never compiled or analysed** (no Flutter SDK was available). Expect to fix some analyzer errors: run `flutter analyze` first |
| Firebase | Rules written, not deployed/tested. You must create the project |
| Media | **No audio or images exist.** The 20 words show Urdu text + placeholders; "Audio coming soon" is displayed. Add files, no code changes needed (see below) |
| Dataset | `dataset/synthetic_demo` is SYNTHETIC_DEMO_ONLY metadata (no audio). It is refused by the evaluation code |

## Layout
`backend/` FastAPI · `mobile/` Flutter · `content/content_library.json` single source of truth (synced to `mobile/assets/content/` by `scripts/sync_content.py`) ·
`firebase/` rules · `dataset/` · `scripts/` · `docs/`

## Quick start
1. **Backend (no ML):** `cd backend && cp .env.example .env && pip install -r requirements.txt && uvicorn app.main:app --reload` → http://localhost:8000/docs.
   For local dev set `ENVIRONMENT=development`, `AUTH_DEV_BYPASS=true` (token `Bearer dev:<uid>`). Never in production — the app refuses to start that way.
2. **ASR models:** `pip install -r requirements-ml.txt` (torch, transformers…). Wav2Vec2 XLS-R 300M runs on CPU slowly (~2–4 GB RAM); a GPU with ≥4 GB VRAM is better. Set `ASR_ENGINE=wav2vec2|whisper`.
3. **Firebase:** create a project, enable Email/Password Auth, Firestore, Storage; `firebase deploy --only firestore:rules,firestore:indexes,storage`; put a service account path in `GOOGLE_APPLICATION_CREDENTIALS` and `REPOSITORY=firestore` for the backend.
4. **Seed content:** `python scripts/seed_content.py` (writes categories/targets to Firestore).
5. **Mobile:** see `mobile/android/ANDROID_SETUP.md`, then
   `flutterfire configure && flutter pub get && flutter analyze && flutter test && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000`
6. **APK:** `flutter build apk --release --dart-define=API_BASE_URL=https://your-backend`

## Adding vocabulary and media
- Add rows to `content/content_library.json` (or Firestore `vocabularyTargets`), then run `scripts/sync_content.py`. Remaining ~64 targets are intentionally **not invented**.
- Audio: put recordings from a qualified Urdu speaker in `mobile/assets/audio/`, set `referenceAudioUrl`. Images: `mobile/assets/images/`, set `displayImage` and declare in `pubspec.yaml`.

## Privacy
Audio is processed in memory and discarded. Retention needs guardian consent (`datasetConsent`) **and** the server flag `AUDIO_RETENTION_ENABLED`. Parents can delete retained audio from Settings. Parent Mode is behind a parent gate.
No therapist role exists. Do not commit `google-services.json`, service accounts, keystores or real child recordings.

See `docs/` for architecture, schema, API and deployment notes, and `dataset/README.md`.
