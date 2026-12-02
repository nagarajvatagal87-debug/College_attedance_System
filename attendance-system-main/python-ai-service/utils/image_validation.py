import base64
import re
from typing import Tuple

import cv2
import numpy as np

import config

_DATA_URI_RE = re.compile(r"^data:image/(jpeg|jpg|png|webp);base64,", re.IGNORECASE)


def decode_base64_image(raw_b64: str) -> Tuple[np.ndarray, str]:
    if not raw_b64 or not isinstance(raw_b64, str):
        raise ValueError("Empty or missing image payload.")

    cleaned = raw_b64.strip()
    if _DATA_URI_RE.match(cleaned):
        cleaned = _DATA_URI_RE.sub("", cleaned, count=1)

    if len(cleaned) > config.MAX_IMAGE_BYTES * 4 // 3 + 64:
        raise ValueError("Image size exceeds the 5 MB maximum limit.")

    try:
        binary = base64.b64decode(cleaned, validate=True)
    except Exception:
        raise ValueError("Invalid base64 image encoding.")

    if len(binary) == 0 or len(binary) > config.MAX_IMAGE_BYTES:
        raise ValueError("Invalid or oversized binary image payload.")

    arr = np.frombuffer(binary, dtype=np.uint8)
    img = cv2.imdecode(arr, cv2.IMREAD_COLOR)
    if img is None:
        raise ValueError("Unsupported or corrupted image file. Use JPEG, PNG, or WEBP.")

    h, w = img.shape[:2]
    if h < config.MIN_IMAGE_DIM or w < config.MIN_IMAGE_DIM:
        raise ValueError(f"Image resolution ({w}x{h}) is too small. Minimum is {config.MIN_IMAGE_DIM}x{config.MIN_IMAGE_DIM}.")
    if h > config.MAX_IMAGE_DIM or w > config.MAX_IMAGE_DIM:
        raise ValueError(f"Image resolution ({w}x{h}) exceeds supported dimensions.")

    return img, f"{w}x{h}"
