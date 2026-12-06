"""Validation helpers for camera images submitted by the employee app."""
from __future__ import annotations

import base64
import binascii
from io import BytesIO

from PIL import Image, UnidentifiedImageError

MAX_IMAGE_BYTES = 2 * 1024 * 1024
MAX_IMAGE_BASE64_CHARS = 2_800_000
MIN_IMAGE_WIDTH = 320
MIN_IMAGE_HEIGHT = 240
MAX_IMAGE_PIXELS = 2_500_000


class FaceImageError(ValueError):
    pass


def decode_face_image(encoded: str) -> bytes:
    if not encoded or len(encoded) > MAX_IMAGE_BASE64_CHARS:
        raise FaceImageError("Face image is missing or too large.")
    try:
        image_bytes = base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise FaceImageError("Face image is not valid base64.") from exc

    if not image_bytes or len(image_bytes) > MAX_IMAGE_BYTES:
        raise FaceImageError("Face image is missing or exceeds the 2 MB limit.")

    try:
        with Image.open(BytesIO(image_bytes)) as image:
            if image.format != "JPEG":
                raise FaceImageError("Face capture must be a JPEG image.")
            if image.width < MIN_IMAGE_WIDTH or image.height < MIN_IMAGE_HEIGHT:
                raise FaceImageError(
                    f"Face image must be at least {MIN_IMAGE_WIDTH}x{MIN_IMAGE_HEIGHT}."
                )
            if image.width * image.height > MAX_IMAGE_PIXELS:
                raise FaceImageError("Face image dimensions exceed the supported limit.")
            image.verify()
    except UnidentifiedImageError as exc:
        raise FaceImageError("Face image could not be decoded.") from exc
    except OSError as exc:
        raise FaceImageError("Face image is corrupt.") from exc

    return image_bytes
