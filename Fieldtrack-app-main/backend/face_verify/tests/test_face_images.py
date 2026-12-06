from __future__ import annotations

import base64
from io import BytesIO

import pytest
from PIL import Image

from face_images import FaceImageError, decode_face_image


def _jpeg_base64(width: int = 640, height: int = 480) -> str:
    buffer = BytesIO()
    Image.new("RGB", (width, height), color=(128, 128, 128)).save(
        buffer,
        format="JPEG",
    )
    return base64.b64encode(buffer.getvalue()).decode("ascii")


def test_decode_face_image_accepts_camera_jpeg():
    encoded = _jpeg_base64()

    assert decode_face_image(encoded)


@pytest.mark.parametrize(
    ("encoded", "message"),
    [
        ("not base64", "base64"),
        (_jpeg_base64(160, 120), "at least"),
    ],
)
def test_decode_face_image_rejects_invalid_or_small_capture(encoded, message):
    with pytest.raises(FaceImageError, match=message):
        decode_face_image(encoded)


def test_decode_face_image_rejects_non_jpeg():
    buffer = BytesIO()
    Image.new("RGB", (640, 480), color=(128, 128, 128)).save(buffer, format="PNG")

    with pytest.raises(FaceImageError, match="JPEG"):
        decode_face_image(base64.b64encode(buffer.getvalue()).decode("ascii"))
