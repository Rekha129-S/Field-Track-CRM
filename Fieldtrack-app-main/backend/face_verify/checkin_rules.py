"""Pure check-in rules (no I/O) so they are trivially unit-testable."""
from __future__ import annotations

import re
import unicodedata
from datetime import datetime, timedelta, timezone

# FieldTrack attendance days are Asia/Kolkata calendar days (same as the DB guard trigger).
IST = timezone(timedelta(hours=5, minutes=30))


def work_date_ist(now: datetime | None = None) -> str:
    """YYYY-MM-DD for the current attendance day in IST."""
    now = now or datetime.now(timezone.utc)
    if now.tzinfo is None:
        now = now.replace(tzinfo=timezone.utc)
    return now.astimezone(IST).date().isoformat()


def normalize_name(value: object) -> str:
    text = unicodedata.normalize("NFKC", "" if value is None else str(value)).lower()
    text = re.sub(r"[^\w\s]", " ", text, flags=re.UNICODE).replace("_", " ")
    return re.sub(r"\s+", " ", text).strip()


def names_match(a: object, b: object) -> bool:
    x, y = normalize_name(a), normalize_name(b)
    return bool(x) and x == y


def validate_liveness(evidence: object) -> tuple[bool, str]:
    """Plausibility checks on the blink-challenge evidence sent by the face bridge.

    This is a *client-side* challenge (landmark eye-aspect-ratio), so it deters photo and
    printed-face spoofing and catches broken clients; it is not tamper-proof against a
    modified app or a video replay. Returns (ok, reason).
    """
    if not isinstance(evidence, dict):
        return False, "Liveness check is missing."
    try:
        if evidence.get("challenge") != "blink" or evidence.get("passed") is not True:
            return False, "Liveness check was not passed."
        blinks = int(evidence.get("blinks", 0))
        frames = int(evidence.get("frames", 0))
        duration = float(evidence.get("duration_ms", 0))
        baseline = float(evidence.get("baseline_ear", 0))
        lo = float(evidence.get("min_ear", 0))
        hi = float(evidence.get("max_ear", 0))
        drift = float(evidence.get("identity_drift", 0)) if "identity_drift" in evidence else None
    except (TypeError, ValueError):
        return False, "Liveness evidence is malformed."
    if blinks < 1:
        return False, "No blink was detected."
    if frames < 8:
        return False, "Liveness check was too short."
    if not 300 <= duration <= 30_000:
        return False, "Liveness check timing is not plausible."
    if not 0.16 <= baseline <= 0.50:
        return False, "Liveness eye measurements are not plausible."
    if not (0 < lo < hi) or lo > hi * 0.80:
        return False, "No eye movement was observed."
    if drift is not None and not 0 <= drift <= 0.5:
        return False, "The face changed during the liveness check."
    return True, ""


def too_many_failures(failed_count: int, max_failed: int) -> bool:
    """True once an employee has used up their failed-verification budget for the window."""
    return failed_count >= max_failed
