# FaceAttend → FieldTrack integration

Source: Balappa’s uploaded `Employee-Face-Recognition-Attendance` zip.

## Mapped into FieldTrack

| FaceAttend | FieldTrack |
|---|---|
| `static/common.js` (face-api models + detectOne) | `apps/employee/assets/face_bridge/common.js` |
| `static/enroll.html` Capture ×5 samples | `face_bridge/index.html` mode=enroll + Capture |
| `static/index.html` auto check-in | `face_bridge/index.html` mode=verify auto-start |
| `app.py` 128-d Euclidean ≤ 0.55 | `backend/face_verify/matching.py` (+ DemoStore min L2) |
| SQLite employee embeddings | Supabase via face_verify (prod) / in-memory DemoStore (DEMO) |

## UX kept

- Register: tap **Capture face (5 samples)** — not auto.
- Check in: auto match → show name → Present (no Confirm).
- **No oval** overlay on the camera preview.

## Not ported

- FaceAttend Flask admin dashboard / SQLite hosting (FieldTrack uses Supabase + employee JWT).
- Without-face enrollment path.
