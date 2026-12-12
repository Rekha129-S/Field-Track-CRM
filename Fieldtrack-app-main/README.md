# FieldTrack Employee (Flutter + Face Recognition)

Additive Flutter employee client + `face_verify` backend for FieldTrack.

**Approved decisions:** A1 (WebView + face-api.js), B1 (face OR selfie), D1 (1:1 self templates), F1 (FaceAttend zip SoT).

## Layout

```
fieldtrack_employee_flutter/
  apps/employee/              # Flutter (android + web PWA)
  packages/ft_core|ft_supabase|ft_face|ft_ui
  backend/face_verify/        # FastAPI enroll/verify (JWT-bound)
  supabase/migrations/        # Additive face tables + B1 guard
  reference/                  # FaceAttend + FieldTrack schema snapshots
  docs/                       # Run / build notes (also mirrored in Project store)
```

## Quick start

### 1) Apply Supabase migration (staging first)

```bash
# In Supabase SQL editor, or via CLI against your FieldTrack project:
psql "$DATABASE_URL" -f supabase/migrations/202611270001_employee_face_profiles.sql
psql "$DATABASE_URL" -f supabase/migrations/202612010002_face_enrollment_photo_storage.sql
psql "$DATABASE_URL" -f supabase/migrations/202612020002_remove_sample_seed_and_attendance_reset.sql
psql "$DATABASE_URL" -f supabase/migrations/202612040001_50m_worksite_customer_geofence.sql
psql "$DATABASE_URL" -f supabase/migrations/202612040003_optional_worksite_attendance.sql
psql "$DATABASE_URL" -f supabase/migrations/202612100001_scheduled_customer_visits.sql
```

The scheduled customer visit migration is required for Add Visit, scheduled visit
listing, cancellation, and starting a scheduled visit. Apply it before using
those features in an existing Supabase project.

The geofence migration supports optional employee worksite assignments. Check-in
and check-out always capture valid GPS; an assigned active worksite additionally
enforces the 50 m attendance boundary. Employees without an assigned worksite
can still record attendance after face verification. For existing projects,
apply `supabase/migrations/202612040003_optional_worksite_attendance.sql` after
the worksite geofence migration. Existing distributor records keep null
coordinates; record their verified location from the employee app before
starting a visit. PostgreSQL continues to enforce the 50 m radius for customer
visit check-in/check-out. After a successful face-verified check-in, the
employee app opens the current user's manager-assigned tasks.

The sample cleanup migration drops two functions only (`seed_employee_demo_data`,
`reset_my_today_attendance`). It deletes no rows. Optional manual cleanup of old `[SAMPLE]`
rows: `supabase/optional/remove_sample_rows.sql`.

The face API stores only the latest enrollment JPEG in a **private** Storage
bucket; descriptors remain server-side. The API requires the Supabase service
role key, and revoking consent deletes the image and clears the templates.

If creating a lead fails with a foreign-key error on
`leads_assigned_to_fkey`, apply
`supabase/migrations/202612040009_lead_assignment_profile_fk.sql` in the
Supabase SQL Editor (or with `psql`). It removes the stale FK to `employees`;
the migration also finds that FK if its constraint name differs. Lead access
and assignment remain controlled by the app's existing database policies and
assignment guard.

For an existing `attendance` table with a required legacy `date` column, apply
the compatibility migration after the core schema:

```bash
psql "$DATABASE_URL" -f supabase/migrations/202612010001_legacy_attendance_date_compat.sql
```

If check-in reports SQLSTATE `23502` for `attendance.date`, open the Supabase
Dashboard SQL Editor, paste the complete contents of that migration, and run it.
It synchronizes `date` from `work_date` before the not-null check and requests a
PostgREST schema refresh. Retry check-in after the query succeeds.

For camera-photo-required checkout, first apply
`supabase/migrations/202611280002_field_photos_and_payments.sql` (private photo
storage), then run `supabase/migrations/202612010003_photo_required_checkout.sql`
in the Supabase Dashboard SQL Editor. The migration keeps face verification on
check-in, removes it from checkout, and requires a private checkout photo plus
valid GPS before ending a shift.

### 2) Face verify API

```bash
cd backend/face_verify
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env   # fill SUPABASE_* secrets
uvicorn main:app --host 0.0.0.0 --port 8088
# health: curl http://localhost:8088/health
pytest -q
```

**Registration guides employees through front, left, right, and up face poses**
and captures all four samples, with a forehead-to-shoulder framing guide.
Registration, check-in, and check-out do not require a blink by default. A camera image
and 1:1 server-side match to the signed-in employee are still required. Set
`REQUIRE_BLINK_DEFAULT=true` to enable the optional blink challenge; `FACE_REQUIRE_BLINK`
is the client fallback when face-service status is unavailable. Disabling blink reduces
protection against photo or video spoofing.

**Face service URL:** `FACE_VERIFY_URL` has no default. A phone cannot reach
`localhost`, so deploy `backend/face_verify` over HTTPS and build the app with that URL.

### 3) Flutter app

```bash
export PATH="$HOME/flutter-sdk/flutter/bin:$PATH"   # or your Flutter install
cd apps/employee
flutter pub get
flutter run -d <android-device-id> \
  --dart-define=SUPABASE_URL=https://YOUR.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJ... \
  --dart-define=FACE_VERIFY_URL=https://face.your-domain.com
```

### PWA build

```bash
cd apps/employee
flutter build web --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=... \
  --dart-define=FACE_VERIFY_URL=https://face.example.com
# Serve build/web over HTTPS; Chrome → Install app
```

### Deploy the employee PWA to Vercel

The repository root contains `vercel.json`; keep the Vercel Root Directory set to
the repository root. Its build script installs Flutter 3.50.1, resolves the
employee app's local package dependencies, and builds
`Fieldtrack-app-main/apps/employee/build/web`. Vercel rewrites app routes to
`index.html`.

Add these Vercel environment variables for Production and Preview builds:

| Variable | Value |
| --- | --- |
| `SUPABASE_URL` | Existing Supabase project URL |
| `SUPABASE_ANON_KEY` | Supabase publishable/anon client key |
| `FACE_VERIFY_URL` | Public HTTPS base URL of the separately deployed face API |
| `FACE_REQUIRE_BLINK` | Optional `true` or `false` fallback; defaults to `false` |
| `FIELDTRACK_ROUTING_URL` | Optional OSRM-compatible routing service URL |

These are Flutter compile-time values, so changing them requires a new Vercel
build. The Supabase anon key is public client configuration; never put the
Supabase service-role key or JWT secret in Vercel or Flutter build variables.
The face camera and GPS require a secure HTTPS origin. The face bridge files
and models are bundled with the Flutter web build; do not run the optional
`tool/post_web_build.py` demo optimizer, which removes those bundled assets.

### Deploy the face API separately

`backend/face_verify` is the FastAPI service used for face enrollment,
verification, and revocation. Deploy it as a container on a Python/container
host that provides HTTPS and sets a runtime `PORT`. From the repository root:

```bash
docker build -t fieldtrack-face-api -f Fieldtrack-app-main/backend/face_verify/Dockerfile Fieldtrack-app-main/backend/face_verify
```

Set these variables in the backend host's secret/environment settings:
`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`,
`SUPABASE_ANON_KEY`, and `CORS_ORIGINS`. `CORS_ORIGINS` must contain the exact
Vercel production origin and any custom app domain, comma-separated. Keep the
service-role key and JWT secret only on the backend host. Set the Vercel
`FACE_VERIFY_URL` to this service's HTTPS base URL (without an endpoint path).
The `/health` endpoint checks service configuration and Supabase connectivity.

### Android APK (no Play Store)

```bash
cd apps/employee
flutter build apk --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=... \
  --dart-define=FACE_VERIFY_URL=https://face.example.com
# Artifact: build/app/outputs/flutter-apk/app-release.apk
```

See `docs/RUNBOOK.md` for env vars, permissions, and UAT notes.  
**VS Code / Windows run:** see `docs/VSCODE_RUN.md` (copy `apps/employee/dart_defines.example.json` → `dart_defines.json`).  
**Windows APK:** see `docs/WINDOWS_APK_BUILD.md`.


## Tests that run without a phone

```bash
node apps/employee/tool/face_logic_test.js          # blink / EAR liveness logic
cd backend/face_verify && pytest -q                 # includes tests/test_liveness.py
cd apps/employee && flutter test && flutter analyze  # Dart unit/widget tests + analyzer
```

Face recognition, camera permission, GPS and the Android foreground service can only be
proven on a real device: follow `docs/ANDROID_CHECKIN_TEST.md` (Samsung checklist).
