# API (base `/api/v1`, interactive docs at `/docs`)
`GET /health` · `GET /content` · `POST /speech/transcribe` · `POST /speech/analyze` (multipart: audio, child_id, target_id, retain_audio) ·
`DELETE /speech/retained/{child_id}` · `POST /practice/attempt` · `GET /adaptive/{child_id}` · `GET /reports/...` · `GET /dataset/summary`.
All except health/content require a Firebase ID token. Responses never contain fabricated transcriptions; unavailable models give `status: "unavailable"`.
