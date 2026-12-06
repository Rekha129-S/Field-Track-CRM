import pytest

from checkin_rules import validate_liveness

GOOD = {
    "version": 1, "challenge": "blink", "passed": True, "blinks": 1, "frames": 24,
    "baseline_ear": 0.29, "min_ear": 0.11, "max_ear": 0.31, "duration_ms": 2400,
    "identity_drift": 0.21,
}


def test_valid_blink_passes():
    assert validate_liveness(GOOD) == (True, "")


@pytest.mark.parametrize("patch", [
    {"passed": False},
    {"blinks": 0},
    {"frames": 3},
    {"duration_ms": 50},
    {"duration_ms": 90_000},
    {"baseline_ear": 0.9},
    {"min_ear": 0.30, "max_ear": 0.31},          # flat EAR: static photo
    {"identity_drift": 0.9},                     # face changed mid-challenge
    {"challenge": "smile"},
])
def test_rejects_implausible_evidence(patch):
    ok, reason = validate_liveness({**GOOD, **patch})
    assert not ok and reason


@pytest.mark.parametrize("bad", [None, {}, "x", [], {"passed": True}])
def test_rejects_missing_or_malformed(bad):
    assert validate_liveness(bad)[0] is False
