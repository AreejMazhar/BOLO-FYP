# Android setup (read this first)

The Flutter Android shell (gradle wrapper, launcher icons, styles) was **not generated here** because the Flutter SDK was
unavailable. On your machine, from `mobile/`:

```bash
flutter create --platforms=android --org com.cs8 --project-name bolo .   # fills in missing Android files; keeps lib/ and pubspec
```

Then make sure that:
1. `android/app/src/main/AndroidManifest.xml` still has `INTERNET` and `RECORD_AUDIO` (the file in this repo does; restore it if `flutter create` replaced it).
2. `applicationId` in `android/app/build.gradle(.kts)` is `com.cs8.bolo` (or your own id; it must match Firebase).
3. `minSdk` is at least 23 (needed by `record` and Firebase).
4. Run `dart pub global activate flutterfire_cli && flutterfire configure` — this creates `lib/firebase_options.dart` and `android/app/google-services.json`.
   Never commit real credentials to a public repo.
5. Release signing: create a keystore, add `android/key.properties` (git-ignored) and a `signingConfigs.release` block. Until then `flutter build apk --release` signs with the debug key (fine for demos).

Build:
```bash
flutter pub get && flutter analyze && flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR-BACKEND
```
Android emulators reach a backend on your machine at `http://10.0.2.2:8000` (needs `usesCleartextTraffic` for dev only).

**Before a real release:** set `android:usesCleartextTraffic="false"` in the manifest (it is `true` here only so the emulator can reach a local HTTP backend) and use an HTTPS backend.
