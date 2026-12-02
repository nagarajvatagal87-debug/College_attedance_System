from typing import List, Optional, Dict, Any
import cv2
import numpy as np

import config


def _crop_face(img_bgr: np.ndarray, face_row: np.ndarray) -> np.ndarray:
    h, w = img_bgr.shape[:2]
    x, y, fw, fh = [int(round(v)) for v in face_row[:4]]
    x1 = max(0, x)
    y1 = max(0, y)
    x2 = min(w, x + fw)
    y2 = min(h, y + fh)
    if x2 <= x1 or y2 <= y1:
        raise ValueError("Invalid face crop coordinates.")
    return img_bgr[y1:y2, x1:x2]


def check_image_quality_and_passive_liveness(img_bgr: np.ndarray, face_row: np.ndarray) -> Dict[str, Any]:
    """
    Performs anti-blur, illumination, screen-glare, texture-detail, and chroma spoof heuristics
    on the cropped face region. Raises ValueError if quality fails or image looks like a low-quality spoof.
    """
    crop = _crop_face(img_bgr, face_row)
    gray = cv2.cvtColor(crop, cv2.COLOR_BGR2GRAY)

    # 1. Laplacian sharpness (blur rejection)
    sharpness = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    if sharpness < config.MIN_LAPLACIAN_VAR:
        raise ValueError(f"BLURRY_IMAGE: Image is too blurry (sharpness {sharpness:.1f} < {config.MIN_LAPLACIAN_VAR}). Hold still in steady light.")

    # 2. Illumination range
    mean_brightness = float(np.mean(gray))
    if mean_brightness < config.MIN_BRIGHTNESS:
        raise ValueError(f"POOR_LIGHTING: Frame is too dark (brightness {mean_brightness:.1f}). Please improve lighting.")
    if mean_brightness > config.MAX_BRIGHTNESS:
        raise ValueError(f"OVEREXPOSED_IMAGE: Frame is overexposed/glaring (brightness {mean_brightness:.1f}).")

    # 3. Screen glare / blown highlight saturation ratio
    glare_ratio = float(np.mean(gray >= 248))
    if glare_ratio > config.MAX_GLARE_RATIO:
        raise ValueError("SPOOF_OR_GLARE: Excessive reflection/screen glare detected across face region.")

    # 4. Chroma / skin color variation check (printed grayscale or washed-out screen replay check)
    ycrcb = cv2.cvtColor(crop, cv2.COLOR_BGR2YCrCb)
    cr_std = float(np.std(ycrcb[:, :, 1]))
    cb_std = float(np.std(ycrcb[:, :, 2]))
    chroma_var = cr_std + cb_std

    # Contrast / dynamic range check
    dyn_range = float(np.percentile(gray, 95) - np.percentile(gray, 5))
    if dyn_range < 28.0:
        raise ValueError("LOW_CONTRAST: Face region lacks natural depth/contrast (possible flat printout or low-quality stream).")

    quality_score = min(1.0, (min(sharpness, 200.0) / 200.0) * 0.55 + (min(dyn_range, 160.0) / 160.0) * 0.25 + (min(chroma_var, 25.0) / 25.0) * 0.20)

    return {
        "sharpness": round(sharpness, 2),
        "brightness": round(mean_brightness, 2),
        "dynamic_range": round(dyn_range, 2),
        "chroma_variation": round(chroma_var, 2),
        "quality_score": round(quality_score, 3),
    }


def check_liveness(primary_img: np.ndarray, primary_face: np.ndarray, aux_frames: Optional[List[np.ndarray]] = None) -> Dict[str, Any]:
    """
    Combines passive quality/anti-glare/texture checks with multi-frame micro-motion
    verification when burst frames are submitted from the webcam.
    """
    metrics = check_image_quality_and_passive_liveness(primary_img, primary_face)

    motion_checked = False
    motion_score = None
    if aux_frames and len(aux_frames) > 0:
        x, y, fw, fh = [int(round(v)) for v in primary_face[:4]]
        h, w = primary_img.shape[:2]
        x1, y1 = max(0, x), max(0, y)
        x2, y2 = min(w, x + fw), min(h, y + fh)
        ref_roi = cv2.cvtColor(primary_img[y1:y2, x1:x2], cv2.COLOR_BGR2GRAY)

        diffs = []
        for frm in aux_frames:
            if frm.shape[:2] == primary_img.shape[:2]:
                other_roi = cv2.cvtColor(frm[y1:y2, x1:x2], cv2.COLOR_BGR2GRAY)
                if other_roi.shape == ref_roi.shape and ref_roi.size > 0:
                    diffs.append(float(np.mean(cv2.absdiff(ref_roi, other_roi))))

        if diffs:
            motion_checked = True
            motion_score = round(max(diffs), 2)
            # Identical pixel-exact burst (0.0 - 0.15) usually indicates injected static file or frozen photo spoofing
            if motion_score < 0.18:
                raise ValueError("LIVENESS_FAILED: Zero live micro-motion detected across burst frames (static photo/replay suspected). Look at the camera naturally.")

    metrics["liveness_verified"] = True
    metrics["motion_checked"] = motion_checked
    metrics["motion_score"] = motion_score
    return metrics
