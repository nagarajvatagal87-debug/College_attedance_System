import os
import threading
from typing import List

import cv2
import numpy as np

import config

_recognizer_lock = threading.Lock()
_recognizer = None


def _get_recognizer():
    global _recognizer
    if _recognizer is None:
        if not os.path.exists(config.SFACE_MODEL_PATH):
            raise RuntimeError(f"SFace model file missing: {config.SFACE_MODEL_PATH}")
        _recognizer = cv2.FaceRecognizerSF_create(
            model=config.SFACE_MODEL_PATH,
            config="",
        )
    return _recognizer


def extract_embedding(img_bgr: np.ndarray, face_row: np.ndarray) -> np.ndarray:
    """
    Aligns face using YuNet 5-point landmarks and extracts L2-normalized 128-D SFace embedding.
    """
    with _recognizer_lock:
        rec = _get_recognizer()
        aligned = rec.alignCrop(img_bgr, face_row)
        feat = rec.feature(aligned)

    vec = feat.flatten().astype(np.float32)
    norm = float(np.linalg.norm(vec))
    if norm <= 1e-8:
        raise ValueError("Failed to compute valid non-zero face embedding.")
    return vec / norm


def aggregate_embeddings(embeddings: List[np.ndarray]) -> np.ndarray:
    """
    Validates internal consistency across registration samples (prevents mixing different people)
    and computes the L2-normalized centroid embedding.
    """
    if not embeddings:
        raise ValueError("No valid face embeddings captured.")

    if len(embeddings) > 1:
        anchor = embeddings[0]
        for idx, emb in enumerate(embeddings[1:], start=2):
            sim = float(np.dot(anchor, emb))
            if sim < 0.35:
                raise ValueError(f"INCONSISTENT_SAMPLES: Registration sample #{idx} does not match sample #1 (score {sim:.2f}). Ensure only the same student poses.")

    centroid = np.mean(np.vstack(embeddings), axis=0).astype(np.float32)
    norm = float(np.linalg.norm(centroid))
    if norm <= 1e-8:
        raise ValueError("Failed to normalize aggregated face embedding.")
    return centroid / norm
