# FieldTrack Flutter + Face — Runbook

## Env vars

| Name | Where | Purpose |
|------|--------|---------|
| `SUPABASE_URL` | Flutter `--dart-define`, face_verify `.env` | Existing FieldTrack project |
| `SUPABASE_ANON_KEY` | Flutter `--dart-define` | Auth + RLS client |
| `SUPABASE_SERVICE_ROLE_KEY` | face_verify only | Read/write embeddings server-side |
| `SUPABASE_JWT_SECRET` | face_verify only | Validate employee Bearer JWT |
| `CORS_ORIGINS` | face_verify `.env` | Comma-separated exact browser origins |
| `HOST` / `PORT` | face_verify `.env` | Uvicorn bind address; defaults to `0.0.0.0:8088` |
| `MATCH_THRESHOLD` | face_verify (default `0.65`) | Euclidean L2 cutoff |
| `REQUIRE_BLINK_DEFAULT` | face_verify (default false) | Optional check-in/check-out blink challenge |
| `FACE_VERIFY_URL` | Flutter `--dart-define` | Base URL of face_verify |
| `FACE_REQUIRE_BLINK` | Flutter `--dart-define` (default false) | Client fallback when face-service status is unavailable |
| `ALLOW_LEGACY_SELFIE` | Flutter (default true) | B1 messaging / transition |

## Security notes

- Embeddings never returned from `/face/*` responses.
- Verify is **1:1** against JWT `sub` only (D1).
- Employee profile display-name lookup is not part of face verification; a valid
  match remains bound to the signed-in account ID.
- If face-service status cannot be fetched, the dashboard shows a retry state;
  it does not treat the profile as unregistered or start a replacement.
- Check-in does not require a client-side worksite lookup. When the optional
  worksite migration is applied, its database trigger enforces the 50 m radius
  only for employees who have an active assigned site.
- Apply `202612030001_server_verified_face_enrollment.sql` before enroll; it
  creates the service-role-only RPC that validates and saves face
  embeddings and the private enrollment-photo path. It does not modify existing
  face profiles.
- Apply `202612030004_face_enrollment_duplicate_consensus.sql` to avoid rejecting
  a different employee based on only one noisy face sample. It still rejects
  enrollment when a majority of samples match another active employee.
- Keep the API's `store_verified_employee_face_profile` RPC arguments aligned
  with that migration; enrollment errors include Supabase's response detail.
- Apply `202612030005_face_verified_checkout.sql` after `202612010003_photo_required_checkout.sql`.
  It requires a fresh, same-employee face verification for check-out and preserves the
  completed-work photo requirement.
- Apply `202612100001_scheduled_customer_visits.sql` before using Add Visit.
  It creates employee-owned scheduled visits and the atomic RPC that converts a
  schedule into an active visit; existing visit records are not modified.
- Employees can replace their face registration from Profile. The current enrollment is
  revoked before replacement capture, so the employee must complete enrollment again
  before checking in.
- Face registration requires the four ordered front, left, right, and up pose images;
  it does not require a blink. The client sends all four descriptors and pose labels,
  but uploads only the front image used as the stored enrollment photo.
- Blink challenge is disabled by default. When enabled, face-service status controls the
  client challenge; `FACE_REQUIRE_BLINK` is only the fallback when status cannot be read.
  Face matching and captured-image validation remain required either way.
- Production: HTTPS for PWA + face_verify; do not ship service role to the app.
- The current phone preview origin is `https://192.168.1.192:8100`; include that exact
  origin in `CORS_ORIGINS`. The app's current `FACE_VERIFY_URL` is
  `https://192.168.1.192:9443`, so a TLS reverse proxy must listen on port `9443` and
  forward requests to the face service's HTTP listener on port `8088`. Uvicorn's
  default listener is not HTTPS; do not point an Android Chrome build directly at it.
- The face API timeout is not a Wi-Fi diagnosis: the phone URL needs a running HTTPS
  listener and the service needs a private `backend/face_verify/.env`. No listener on
  `9443` means the phone cannot reach the API, even when internet access is healthy.
  `/health` checks required config and the Supabase face table before reporting ready.
- Windows local startup: create a Python virtual environment inside
  `backend\face_verify`, install `requirements.txt`, copy `.env.example` to `.env`,
  fill in fresh Supabase server credentials locally, and start Uvicorn on port `8088`.
  Keep `.env` private and configure a trusted HTTPS reverse proxy from `9443` to `8088`.
  Never paste server credentials into Flutter `dart_defines.json`.
- The prior example environment file contained credential-shaped values; it now uses
  placeholders. Rotate the Supabase service-role key and project JWT secret before
  configuring the backend.
- Apply `202612030002_manager_live_tracking.sql` before using the manager map. It adds
  an RPC that returns only recent positions for employees who are checked in and
  sharing. The RPC requires the signed JWT `app_metadata.fieldtrack_role` claim to be
  `manager` or `admin`.
- Apply `202612030003_employee_invites.sql` after the existing profile schema and
  before employee signup. It stores signup/invitation names and IDs in `profiles`
  and enforces case-insensitive employee-ID uniqueness. Existing duplicate IDs
  must be resolved before applying it.
- Employees can create their own email/password account from the sign-in screen.
  Supabase email-confirmation settings determine whether they can sign in
  immediately or must confirm their email first. This migration's profile trigger
  is required to save their submitted name and employee ID.
- Assign manager access in Supabase Auth by setting the manager account's **app
  metadata** to `{"fieldtrack_role":"manager"}` (not user metadata), then have that
  account sign out and back in. The manager map item is hidden without this claim;
  the RPC also rejects requests without it.
- The manager-only **Add employee** action sends a Supabase Auth email invitation
  with the employee name and ID. After accepting, the employee signs in and registers
  their own face; each face profile/photo remains bound to that employee's Auth user.
  Redeploy `backend/face_verify` to enable this invitation endpoint. Keep its service
  role key on the server only.

## Feature modules (employee app)

| Module | Create / write | Notes |
|--------|----------------|-------|
| Face enroll / verify | Yes | A1 WebView + face_verify; B1 attendance guard |
| Visits | Start + check-out | Max 5/day, one open visit, GPS; SQL guards |
| Expenses | Add + history | Needs Present attendance same date; travel = km × rate (default ₹2); approval state is read-only for employees |
| Leave | Request | pending status |
| Reports | New work report | title + summary |
| Live GPS | Foreground stream → `locations` | Present + `location_sharing` + 09:30–18:30; OSM map with pulsing live marker; tracking stops when sharing is disabled / employee checks out |
| Manager live map | Latest fresh `locations` per active employee | Manager-only RPC; refreshes every 10 seconds; only current shifts with sharing enabled |
| Employee invitations | Supabase Auth invitation | Manager/admin only; employee completes face enrollment in their own account |
| Leads | Create, list, profile, assignment, follow-up history | Apply `202612040002_crm_leads.sql` and `202612040007_lead_legacy_schema_compat.sql`; the latter reconciles legacy IDs/assignment constraints and makes the duplicate legacy `customer_name` optional; required `company_name` and RLS still govern writes |
| Quotations | Create and list employee-owned quotations | Apply `202612040008_quotations_and_expense_approval.sql`; quotations use owner-only RLS, and employees can create drafts but cannot alter their status |
| Employee signup | Supabase Auth email/password | Self-service; profile stores name and unique employee ID |
| Tasks / notifications / history | List + status | Existing tables under RLS |

## APK on Windows

See **`docs/WINDOWS_APK_BUILD.md`** (Android SDK on Balappa’s PC).

## Live GPS test (employee)

1. Apply existing FieldTrack schema (includes `locations` + `profiles.location_sharing`).
2. Login → Face/Present check-in (or already Present). Native Android tracking
   starts automatically after check-in while location sharing is enabled, requests
   updates every 20 seconds, and stops after check-out. A visible foreground-service
   notification indicates when tracking is active.
3. Open **Live GPS** to view the automatic location stream and current marker.
   Location sharing is controlled from Profile settings.
4. Allow foreground location permission; on Android, allow location **all the time**
   to keep updates during a locked screen, and allow the foreground-service notification.
5. During **09:30–18:30** Asia/Kolkata: status shows **LIVE**; the employee's map marker moves; rows appear in `locations` with `label=Live`, `address=Live location`.
6. Disable location sharing in Profile settings to pause pings; **check out**
   stops the tracker (`needShift`).
7. Deny permission → **BLOCKED** message with settings guidance (no silent fake success).
8. Outside working hours → paused with portal-parity copy.
9. Verify screen-locked updates and stop-after-checkout on a physical Android device;
   background behavior is not verified by a web build.

Managers with the required app-metadata claim can open **Live employees**. It refreshes
every 10 seconds and shows only fresh locations for employees who are checked in and
sharing. On the Android browser preview, keep the page open in the foreground; browsers
may suspend GPS when the screen is locked. The native Android app uses a visible
location foreground-service notification for background tracking.

Managers with the same claim can use **Add employee**. The invite endpoint requires
the updated `backend/face_verify` service and `SUPABASE_SERVICE_ROLE_KEY`; the employee
must accept the email and sign in before registering a face.

## Device blockers

- Real camera / blink / Chrome “Install app” / real GPS movement need Balappa’s phone or desktop Chrome over HTTPS.
- Android APK builds require the NDK version pinned by Flutter (`28.2.13676358`);
  install it from Android Studio's SDK Manager before building. Background tracking
  must be verified on a physical Android device.
