# Build FieldTrack Android APK on Windows (Balappa)

Build the Android APK on a Windows machine with the Android SDK and NDK installed.

Face decisions stay **A1 / B1 / D1** — this only packages the same Flutter app.

## Prerequisites (Windows)

1. **Flutter SDK 3.50.1 or newer** — https://docs.flutter.dev/get-started/install/windows
2. **Android Studio** (or command-line SDK) with the Android SDK platform and
   build tools required by `flutter doctor`.
3. Install the NDK version requested by `flutter.ndkVersion` (currently
   `28.2.13676358`) and accept Android SDK licenses with
   `flutter doctor --android-licenses`.
4. **JDK 17 or newer**, compatible with this project's Gradle 9.3.1 wrapper.
   Run `flutter doctor` and resolve any Android toolchain issues before building.

## One-shot release APK

From PowerShell, use the app's local `dart_defines.json` or provide your deployed
Supabase and HTTPS `face_verify` values using `--dart-define`:

```powershell
cd apps\employee
flutter pub get

flutter build apk --release --dart-define-from-file=dart_defines.json
```

**Output artifact:**

```text
fieldtrack_employee_flutter\apps\employee\build\app\outputs\flutter-apk\app-release.apk
```

Sideload: copy APK to the phone → allow install from unknown sources if prompted → grant **Camera** + **Location**.

## Optional: split APKs / App Bundle

```powershell
flutter build apk --split-per-abi --release --dart-define=...
# or
flutter build appbundle --release --dart-define=...
```

Play Store is **not** required; sideload the APK.

## Signing note

Debug-signed release is fine for internal pilot. For a lasting install, create a keystore and configure `android/app/build.gradle` signingConfigs (standard Flutter release signing). Do **not** commit keystore passwords.

## Before building

1. Apply the project's Supabase migrations, including
   `supabase/migrations/202612030002_manager_live_tracking.sql` for the manager map
   and `supabase/migrations/202612030003_employee_invites.sql` for employee
   profile metadata and unique IDs (required by self-service signup and invites),
   plus `supabase/migrations/202612030004_face_enrollment_duplicate_consensus.sql`
   for face enrollment.
2. Run `face_verify` on HTTPS with `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`.
3. Use the same Supabase project the employees already use (existing auth / attendance).
4. For manager access, set the account's Supabase Auth **app metadata** to
   `{"fieldtrack_role":"manager"}` (or `admin`), then sign out and back in.
5. Redeploy `backend/face_verify` after changing the invitation or face verification API.

## Smoke checklist after install

- Login with real employee account  
- Face enroll (consent + 5 samples)  
- Face check-in (GPS + blink by default) → Present row
- After check-in, allow background location and the tracking notification; verify
  updates continue with the screen locked and stop after check-out
- Manager account with the required app-metadata claim → Live employees map
- Start visit (≤5) / add travel expense  
- Chrome PWA path is separate: `flutter build web` + HTTPS host
