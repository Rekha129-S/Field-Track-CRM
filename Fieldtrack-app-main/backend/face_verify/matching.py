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


def stabilize_enrollment_descriptors(
    descriptors: list[list[float]],
    threshold: float,
) -> list[list[float]] | None:
    """Replace one noisy pose only when a front-anchored consensus remains."""
    if len(descriptors) != 4 or not valid_descriptors(descriptors, min_count=4):
        return None

    values = np.asarray(descriptors, dtype=np.float32)
    distances = np.linalg.norm(values[:, None, :] - values[None, :, :], axis=2)
    if np.all(distances <= threshold):
        return descriptors

    candidates: list[tuple[float, float, int, list[int]]] = []
    for omitted in range(1, len(descriptors)):
        inliers = [index for index in range(len(descriptors)) if index != omitted]
        pair_distances = distances[np.ix_(inliers, inliers)][np.triu_indices(3, k=1)]
        if np.all(pair_distances <= threshold):
            candidates.append(
                (
                    float(pair_distances.max()),
                    float(pair_distances.sum()),
                    omitted,
                    inliers,
                )
            )
    if not candidates:
        return None

    _, _, omitted, inliers = min(candidates)
    representative = values[inliers].mean(axis=0)
    norm = float(np.linalg.norm(representative))
    if norm <= 1e-12:
        return None
    representative /= norm
    if not np.all(np.linalg.norm(values[inliers] - representative, axis=1) <= threshold):
        medoid = min(inliers, key=lambda index: float(distances[index, inliers].sum()))
        representative = values[medoid]

    stabilized = values.copy()
    stabilized[omitted] = representative
    return [[float(value) for value in descriptor] for descriptor in stabilized]


def is_match(distance: float, threshold: float) -> bool:
    return distance <= threshold
