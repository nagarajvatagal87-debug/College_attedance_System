from flask import Blueprint, jsonify, request

import config
from services.face_detection import detect_single_face
from services.face_embedding import aggregate_embeddings, extract_embedding
from services.face_matching import match_embedding
from services.liveness_detection import check_image_quality_and_passive_liveness
from utils.image_validation import decode_base64_image
from utils.security import encrypt_embedding, verify_api_key

face_registration_bp = Blueprint("face_registration", __name__)


@face_registration_bp.route("/api/face/register", methods=["POST"])
@verify_api_key
def register_face():
    data = request.get_json(silent=True)
    if not data:
        return jsonify({
            "success": False,
            "error_code": "INVALID_JSON",
            "message": "Expected JSON request body."
        }), 400

    student_id = data.get("student_id")
    samples = data.get("samples") or []
    if not isinstance(samples, list) or len(samples) == 0:
        single_img = data.get("image")
        if single_img:
            samples = [single_img]

    if not student_id:
        return jsonify({
            "success": False,
            "error_code": "MISSING_STUDENT_ID",
            "message": "student_id is required."
        }), 400

    if not samples or len(samples) > 6:
        return jsonify({
            "success": False,
            "error_code": "INVALID_SAMPLE_COUNT",
            "message": "Provide between 1 and 6 face sample images."
        }), 400

    embeddings = []
    qualities = []
    try:
        for idx, raw_sample in enumerate(samples, start=1):
            img_bgr, _ = decode_base64_image(raw_sample)
            face_row = detect_single_face(img_bgr)
            q_metrics = check_image_quality_and_passive_liveness(img_bgr, face_row)
            emb = extract_embedding(img_bgr, face_row)
            embeddings.append(emb)
            qualities.append(q_metrics["quality_score"])

        final_embedding = aggregate_embeddings(embeddings)

        # Duplicate biometric identity check across other enrolled students (if provided by Java backend)
        other_templates = data.get("other_students") or []
        if other_templates:
            dup_res = match_embedding(
                final_embedding,
                other_templates,
                threshold=config.DUPLICATE_COSINE_THRESHOLD,
            )
            if dup_res.get("matched"):
                return jsonify({
                    "success": False,
                    "error_code": "DUPLICATE_FACE_TEMPLATE",
                    "duplicate_student_id": dup_res.get("student_id"),
                    "duplicate_student_name": dup_res.get("name"),
                    "match_score": dup_res.get("match_score"),
                    "message": (
                        f"Duplicate biometric face detected! This face closely matches an already enrolled student "
                        f"(#{dup_res.get('roll_no')} {dup_res.get('name')}, score {dup_res.get('match_score'):.2f})."
                    )
                }), 409

        encrypted_token = encrypt_embedding(final_embedding)
        avg_quality = round(sum(qualities) / len(qualities), 3)

        return jsonify({
            "success": True,
            "student_id": student_id,
            "encrypted_embedding": encrypted_token,
            "model_version": config.MODEL_VERSION,
            "sample_count": len(embeddings),
            "quality_score": avg_quality,
            "liveness_verified": True,
            "message": f"Face embedding generated and encrypted successfully from {len(embeddings)} validated sample(s)."
        }), 200

    except ValueError as ve:
        return jsonify({
            "success": False,
            "error_code": "VALIDATION_ERROR",
            "message": str(ve)
        }), 422
    except Exception as exc:
        return jsonify({
            "success": False,
            "error_code": "INTERNAL_AI_ERROR",
            "message": f"Face registration processing failed: {exc}"
        }), 500
