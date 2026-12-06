# Run FieldTrack Flutter in VS Code (Windows)

**Open the right folder:** unzip, then open **`fieldtrack_employee_flutter`** (or double-click `fieldtrack_employee.code-workspace`).  
Do **not** open only `apps/employee` — path packages (`../../packages/...`) break.

After open: `Terminal` → run `flutter pub get` inside `apps/employee` before Run/Debug.

If Analyzer shows red errors before `pub get`, wait for packages to resolve or run:

```powershell
cd apps\employee
flutter pub get
flutter analyze
```

Expected: `No issues found!`

## Prerequisites

1. [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) on PATH (`flutter doctor`)
2. Chrome (for web)
3. Python 3.11+ (for `face_verify`)
4. Your FieldTrack **Supabase** project URL + **anon** key  
5. Apply face migration once (SQL editor or `psql`):  
   `supabase/migrations/202611270001_employee_face_profiles.sql`
6. If the existing `attendance` table has a required `date` column, apply  
   `supabase/migrations/202612010001_legacy_attendance_date_compat.sql` after the core schema.
   In Supabase Dashboard > SQL Editor, paste and run the complete migration file.
   This is required if check-in reports SQLSTATE `23502` for `attendance.date`.
7. Apply `supabase/migrations/202612010002_face_enrollment_photo_storage.sql` after the face migration. It creates a private bucket for enrollment images.
8. Apply `supabase/migrations/202612030001_server_verified_face_enrollment.sql` after the photo-storage migration. It creates the service-role-only enrollment RPC and does not modify existing face profiles.
9. For checkout, apply `supabase/migrations/202611280002_field_photos_and_payments.sql` and then `supabase/migrations/202612010003_photo_required_checkout.sql` in the Supabase SQL Editor. Checkout then requires a camera-captured work photo and GPS, but no face scan.

**Do not commit secrets.** Copy examples only.
Face capture requires HTTPS in browsers (localhost is permitted). GPS is
foreground-only and stops when the shift ends; queued points retry while the
app remains open. Browser blink/image checks are not certified anti-spoofing.

## 1) Flutter packages

```powershell
cd fieldtrack_employee_flutter\apps\employee
flutter pub get
flutter analyze
```

Optional demo (no Supabase):

```powershell
flutter run -d chrome --dart-define=DEMO_MODE=true --dart-define=FACE_VERIFY_URL=http://127.0.0.1:8088
```

Demo login: `rekha@fieldtrack.app` / `demo1234`

## 2) face_verify API

```powershell
cd fieldtrack_employee_flutter\backend\face_verify
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env
# Edit .env: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, SUPABASE_JWT_SECRET
uvicorn main:app --host 127.0.0.1 --port 8088
```

Health check: http://127.0.0.1:8088/health

## 3) Flutter employee app (real Supabase)

In a **second** terminal:

```powershell
cd fieldtrack_employee_flutter\apps\employee
flutter pub get

flutter run -d chrome `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY `
  --dart-define=FACE_VERIFY_URL=http://127.0.0.1:8088 `
  --dart-define=ALLOW_LEGACY_SELFIE=true
```

Or create `apps/employee/dart_defines.json` from `dart_defines.example.json` and run:

```powershell
flutter run -d chrome --dart-define-from-file=dart_defines.json
```

(`dart_defines.json` is gitignored — keep secrets local.)

## 4) VS Code launch (optional)

Use **Run and Debug** with the included `.vscode/launch.json` configurations:

- `Employee · Chrome (dart_defines.json)` — needs your local `dart_defines.json`
- `Employee · Chrome (DEMO_MODE)` — no secrets

## Android APK

See `docs/WINDOWS_APK_BUILD.md`.

## Layout reminder

```
fieldtrack_employee_flutter/
  apps/employee/          ← Flutter app
  packages/               ← ft_core, ft_supabase, ft_face, ft_ui
  backend/face_verify/    ← FastAPI
  supabase/migrations/    ← additive face SQL
  docs/VSCODE_RUN.md      ← this file
```
