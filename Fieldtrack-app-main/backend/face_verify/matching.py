"""Euclidean 128-d face matching — ported from FaceAttend app.py (numpy L2)."""
from __future__ import annotations

import math
from typing import Sequence

import numpy as np

DESCRIPTOR_DIM = 128


def valid_descriptor(d: object) -> bool:
    return (
        isinstance(d, list)
        and len(d) == DESCRIPTOR_DIM
        and all(
            isinstance(x, (int, float))
            and not isinstance(x, bool)
            and math.isfinite(float(x))
            and abs(float(x)) <= 2.0
            for x in d
        )
    )


def valid_descriptors(items: object, min_count: int = 1) -> bool:
    return (
        isinstance(items, list)
        and len(items) >= min_count
        and all(valid_descriptor(d) for d in items)
    )


def min_euclidean_distance(
    probe: Sequence[float],
    enrolled: Sequence[Sequence[float]],
) -> float:
    """Return min L2 distance of probe vs enrolled vectors (FaceAttend semantics)."""
    if not enrolled:
        return float("inf")
    probe_arr = np.asarray(probe, dtype=np.float32)
    enrolled_arr = np.asarray(enrolled, dtype=np.float32)
    if enrolled_arr.ndim != 2 or enrolled_arr.shape[1] != DESCRIPTOR_DIM:
        raise ValueError("enrolled embeddings must be Nx128")
    dists = np.linalg.norm(enrolled_arr - probe_arr, axis=1)
    return float(np.min(dists))


def is_match(distance: float, threshold: float) -> bool:
    return distance <= threshold
