from typing import List, Dict, Any
import numpy as np

import config
from utils.security import decrypt_embedding


def match_embedding(
    probe_vec: np.ndarray,
    candidates: List[Dict[str, Any]],
    threshold: float = None,
) -> Dict[str, Any]:
    """
    Compares 128-D normalized probe embedding against candidate encrypted templates using cosine similarity.
    Applies calibrated threshold and margin validation to reject unknown or ambiguous faces.
    """
    cutoff = threshold if threshold is not None else config.MATCH_COSINE_THRESHOLD
    if not candidates:
        return {
            "matched": False,
            "student_id": None,
            "match_score": 0.0,
            "second_score": 0.0,
            "reason": "NO_ENROLLED_FACES: No active registered student face templates exist for this session."
        }

    scored = []
    for cand in candidates:
        sid = cand.get("student_id")
        enc = cand.get("encrypted_embedding")
        if sid is None or not enc:
            continue
        ref_vec = decrypt_embedding(enc)
        ref_norm = float(np.linalg.norm(ref_vec))
        if ref_norm > 1e-8:
            ref_vec = ref_vec / ref_norm
        score = float(np.dot(probe_vec, ref_vec))
        scored.append((score, sid, cand.get("roll_no"), cand.get("name")))

    if not scored:
        return {
            "matched": False,
            "student_id": None,
            "match_score": 0.0,
            "second_score": 0.0,
            "reason": "NO_VALID_TEMPLATES: Candidate list contained no valid templates."
        }

    scored.sort(key=lambda x: x[0], reverse=True)
    best_score, best_sid, best_roll, best_name = scored[0]
    second_score = scored[1][0] if len(scored) > 1 else -1.0

    if best_score < cutoff:
        return {
            "matched": False,
            "student_id": None,
            "match_score": round(best_score, 4),
            "second_score": round(max(0.0, second_score), 4),
            "reason": f"UNKNOWN_FACE: Best similarity ({best_score:.3f}) is below calibrated threshold ({cutoff:.3f})."
        }

    # If a second student also scored closely above or near threshold, reject ambiguous match
    if len(scored) > 1 and second_score >= cutoff and (best_score - second_score) < config.AMBIGUITY_MARGIN:
        return {
            "matched": False,
            "student_id": None,
            "match_score": round(best_score, 4),
            "second_score": round(second_score, 4),
            "reason": f"AMBIGUOUS_MATCH: Similarity margin ({best_score - second_score:.3f}) between top candidates is too narrow."
        }

    return {
        "matched": True,
        "student_id": best_sid,
        "roll_no": best_roll,
        "name": best_name,
        "match_score": round(best_score, 4),
        "second_score": round(max(0.0, second_score), 4),
        "reason": "MATCHED"
    }
