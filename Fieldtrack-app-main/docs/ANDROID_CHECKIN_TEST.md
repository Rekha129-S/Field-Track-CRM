# Android (Samsung) check-in test checklist

Nothing in this change has been run on a physical phone yet. Run these on a real
Samsung Galaxy (One UI) before release. Use a release/profile build, not debug.

Setup: apply the Supabase migrations in order through
`supabase/migrations/202612030005_face_verified_checkout.sql`, redeploy
`backend/face_verify` (liveness is now required server-side), then `flutter pub get`
(adds permission_handler to the flutter tree) and build with `FACE_VERIFY_URL`
pointing at a reachable HTTPS endpoint.

| # | Scenario | Expected |
|---|----------|----------|
| 1 | Fresh install, airplane mode ON, tap Check-in | Face engine loads from the APK (no CDN); then fails only at the server call with "Cannot reach the face service" - no attendance |
| 2 | Deny camera permission | "Camera permission needed" + Try again; deny twice -> "Open app settings" button |
| 3 | Allow camera, registered employee | Statuses: Position your face -> Detecting face -> Blink once -> Blink detected -> Verifying identity -> Face verified; row has check_in, check_in_lat/lng, user_id |
| 4 | Time from tap to "Face verified" (warm start) | Record it; target under ~4 s on a mid-range Galaxy A/M |
| 5 | A different person's face | "Face not recognized", no attendance row; 5 misses -> 30 s lockout |
| 6 | Two people in frame / very dark room | Coaching message, no capture |
| 7 | Check in twice the same day | Second tap shows "Already checked in today"; no new row |
| 8 | Location services OFF | "Location needed", no verification event, no attendance |
| 9 | Kill network after the face scan | Clear network error, no attendance |
| 10 | Existing registered employee (enrolled before this change) | Matches without re-registering (same recognition model) |
| 11 | Register a new face | Still works; then check-in matches |
| 12 | Hold a printed photo / a photo on another phone in front of the camera | Never reaches "Blink detected"; "Liveness check failed" after ~15 s; no attendance |
| 13 | Face the camera but do not blink | Times out with "Liveness check failed"; no attendance |
| 14 | Blink while another person swaps in front of the camera | "The face changed during the check"; no attendance |
| 15 | Register a new face | Blink is asked first, then samples are captured; server rejects enrolment without liveness (HTTP 400) |
| 16 | Check in, then lock the screen for 10 min while walking | `locations` rows keep arriving (persistent "FieldTrack is tracking your shift" notification visible); if not, set Battery > Unrestricted for FieldTrack |
| 17 | Android 13+: deny notification permission | Tracking still runs; the notification may be hidden |
| 18 | Airplane mode for 3 min mid-shift, then back online | Banner shows queued updates; they upload with their original `shared_at` times |
| 19 | Build without `FACE_VERIFY_URL` | Home shows "Face service unavailable: FACE_VERIFY_URL was not set..."; Register/Check in show the same reason |
| 20 | Search the app and DB for `[SAMPLE]` / demo wording | None in the UI; old `[SAMPLE]` rows can be removed with `supabase/optional/remove_sample_rows.sql` |
| 21 | Register employee A and employee B using separate accounts | Each face profile is stored under its own Auth user ID; verification for either account never matches the other account's template |
| 22 | Check out after checking in | Face verification succeeds for the signed-in employee and a completed-work photo is still required; wrong face or missing verification records no checkout |
| 23 | Replace a registered face from Profile | Existing profile is revoked, new face capture enrolls under the same employee ID, then Home shows Check in / Check out |
