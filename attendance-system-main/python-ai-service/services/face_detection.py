import os
import threading
import cv2
import numpy as np

import config

_detector_lock = threading.Lock()
_detector = None


def _get_detector():
    global _detector
    if _detector is None:
        if not os.path.exists(config.YUNET_MODEL_PATH):
            raise RuntimeError(f"YuNet model file missing: {config.YUNET_MODEL_PATH}")
        _detector = cv2.FaceDetectorYN_create(
            model=config.YUNET_MODEL_PATH,
            config="",
            input_size=(320, 320),
            score_threshold=config.MIN_DET_SCORE,
            nms_threshold=0.3,
            top_k=10,
        )
    return _detector


def detect_single_face(img_bgr: np.ndarray):
    """
    Detects faces using OpenCV YuNet neural detector.
    Returns exact YuNet face row (15 floats: x, y, w, h, landmarks..., score).
    Raises ValueError if 0 faces, >1 face, or face too small.
    """
    h, w = img_bgr.shape[:2]
    with _detector_lock:
        detector = _get_detector()
        detector.setInputSize((w, h))
        _, faces = detector.detect(img_bgr)

    if faces is None or len(faces) == 0:
        raise ValueError("NO_FACE_DETECTED: No clear human face detected. Please face the camera in proper lighting.")

    # Filter detections by minimum confidence just in case
    valid_faces = [f for f in faces if float(f[-1]) >= config.MIN_DET_SCORE]
    if len(valid_faces) == 0:
        raise ValueError("NO_FACE_DETECTED: Face confidence too low. Move closer and ensure even lighting.")
    if len(valid_faces) > 1:
        raise ValueError(f"MULTIPLE_FACES_DETECTED: {len(valid_faces)} faces visible. Only one student must be in front of the camera.")

    face = valid_faces[0]
    fw, fh = float(face[2]), float(face[3])
    if fw < config.MIN_FACE_SIZE_PX or fh < config.MIN_FACE_SIZE_PX:
        raise ValueError(f"FACE_TOO_SMALL: Detected face ({int(fw)}x{int(fh)}px) is too far from the camera.")

    return face
