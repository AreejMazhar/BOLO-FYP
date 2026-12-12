# Deployment
`docker compose up --build` runs the backend (`backend/Dockerfile`). Set `ENVIRONMENT=production`, `AUTH_DEV_BYPASS=false`, `REPOSITORY=firestore`, service-account env, and serve over HTTPS (Cloud Run/any VM). Deploy rules with the Firebase CLI. Build the APK with `--dart-define=API_BASE_URL=https://...`.
