"""Unit tests for FaceAttend-compatible Euclidean matching."""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from matching import (  # noqa: E402
    DESCRIPTOR_DIM,
    is_match,
    min_euclidean_distance,
    valid_descriptor,
    valid_descriptors,
)


def _vec(seed: int, scale: float = 1.0) -> list[float]:
    rng = np.random.default_rng(seed)
    v = rng.normal(0, 1, DESCRIPTOR_DIM).astype(np.float32) * scale
    # L2-normalize like face-api descriptors roughly are
    n = float(np.linalg.norm(v))
    return (v / n).tolist()


def test_valid_descriptor_rejects_wrong_length():
    assert not valid_descriptor([0.1] * 127)
    assert not valid_descriptor([0.1] * 129)
    assert valid_descriptor([0.1] * 128)


def test_valid_descriptor_rejects_bools_and_strings():
    bad = [True] * 128
    assert not valid_descriptor(bad)
    assert not valid_descriptor(["x"] * 128)


def test_valid_descriptor_rejects_non_finite_values():
    assert not valid_descriptor([float("nan")] + [0.1] * 127)
    assert not valid_descriptor([float("inf")] + [0.1] * 127)
    assert not valid_descriptor([3.0] + [0.1] * 127)


def test_valid_descriptors_min_count():
    d = _vec(1)
    assert not valid_descriptors([d, d], min_count=3)
    assert valid_descriptors([d, d, d], min_count=3)


def test_identical_vectors_distance_near_zero():
    a = _vec(42)
    dist = min_euclidean_distance(a, [a])
    assert dist == pytest.approx(0.0, abs=1e-5)


def test_match_threshold_0_55():
    a = _vec(1)
    # tiny noise still under 0.55
    b = (np.asarray(a, dtype=np.float32) + 0.01).tolist()
    dist = min_euclidean_distance(b, [a])
    assert is_match(dist, 0.55)


def test_far_vectors_no_match():
    a = _vec(1)
    b = _vec(999)
    dist = min_euclidean_distance(b, [a])
    assert dist > 0.55
    assert not is_match(dist, 0.55)


def test_min_over_multiple_enrolled():
    probe = _vec(7)
    far = _vec(8)
    near = (np.asarray(probe, dtype=np.float32) + 0.001).tolist()
    dist = min_euclidean_distance(probe, [far, near, far])
    assert dist < 0.05


def test_empty_enrolled_is_inf():
    assert math.isinf(min_euclidean_distance(_vec(1), []))
