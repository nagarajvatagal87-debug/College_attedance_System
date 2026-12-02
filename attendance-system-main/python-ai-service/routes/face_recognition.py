from flask import Blueprint, jsonify, request

import config
from services.face_detection import detect_single_face
from services.face_embedding import extract_embedding
from services.face_matching import match_embedding
from services.liveness_detection import check_liveness
from utils.image_validation import decode_base64_image
from utils.security import verify_api_key

face_recognition_bp = Blueprint("face_recognition", __name__)


@face_recognition_bp.route("/api/face/recognize", methods=["POST"])
@verify_api_key
def recognize_face():
    data = request.get_json(silent=True)
    if not data:
        return jsonify({
            "success": False,
            "matched": False,
            "error_code": "INVALID_JSON",
            "message": "Expected JSON request body."
        }), 400

    raw_img = data.get("image")
    burst_raw = data.get("burst_frames") or []
    candidates = data.get("candidates") or []
    threshold = data.get("threshold")
    if threshold is not None:
        try:
            threshold = float(threshold)
        except (TypeError, ValueError):
            threshold = config.MATCH_COSINE_THRESHOLD

    try:
        img_bgr, resolution = decode_base64_image(raw_img)

        aux_frames = []
        if isinstance(burst_raw, list):
            for bf in burst_raw[:2]:
                if isinstance(bf, str) and bf.strip():
                    f_bgr, _ = decode_base64_image(bf)
                    aux_frames.append(f_bgr)

        face_row = detect_single_face(img_bgr)
        liveness_info = check_liveness(img_bgr, face_row, aux_frames=aux_frames)
        probe_vec = extract_embedding(img_bgr, face_row)
        match_res = match_embedding(probe_vec, candidates, threshold=threshold)

        matched = bool(match_res.get("matched"))
        return jsonify({
            "success": True,
            "matched": matched,
            "student_id": match_res.get("student_id"),
            "roll_no": match_res.get("roll_no"),
            "name": match_res.get("name"),
            "liveness_verified": bool(liveness_info.get("liveness_verified")),
            "motion_checked": bool(liveness_info.get("motion_checked")),
            "quality_score": liveness_info.get("quality_score"),
            "model_version": config.MODEL_VERSION,
            "match_score": match_res.get("match_score"),
            "resolution": resolution,
            "reason": match_res.get("reason"),
            "message": (
                f"Matched student {match_res.get('name')} (score {match_res.get('match_score'):.3f})"
                if matched else match_res.get("reason")
            )
        }), 200

    except ValueError as ve:
        return jsonify({
            "success": False,
            "matched": False,
            "liveness_verified": False,
            "error_code": "QUALITY_OR_LIVENESS_REJECTED",
            "model_version": config.MODEL_VERSION,
            "message": str(ve)
        }), 422
    except Exception as exc:
        return jsonify({
            "success": False,
            "matched": False,
            "liveness_verified": False,
            "error_code": "INTERNAL_AI_ERROR",
            "model_version": config.MODEL_VERSION,
            "message": f"Face recognition processing failed: {exc}"
        }), 500
