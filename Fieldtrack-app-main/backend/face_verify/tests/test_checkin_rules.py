"""Unit tests for pure check-in rules (IST work date, name match, failure budget)."""
from __future__ import annotations

import sys
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from checkin_rules import names_match, normalize_name, too_many_failures, work_date_ist  # noqa: E402


def test_work_date_is_ist_not_utc():
    # 20:00 UTC on 1 Dec is already 01:30 on 2 Dec in India.
    assert work_date_ist(datetime(2026, 12, 1, 20, 0, tzinfo=timezone.utc)) == "2026-12-02"
    # 18:29 UTC is still 1 Dec 23:59 IST.
    assert work_date_ist(datetime(2026, 12, 1, 18, 29, tzinfo=timezone.utc)) == "2026-12-01"


def test_names_match_tolerates_case_space_punctuation():
    assert names_match("  Ravi   Kumar ", "ravi kumar")
    assert names_match("Ravi K.", "ravi k")
    assert normalize_name(None) == ""


def test_names_do_not_match_when_different_or_empty():
    assert not names_match("Ravi Kumar", "Ravi Kumari")
    assert not names_match("", "")
    assert not names_match(None, "Ravi")


def test_failure_budget():
    assert not too_many_failures(9, 10)
    assert too_many_failures(10, 10)
    assert too_many_failures(25, 10)
