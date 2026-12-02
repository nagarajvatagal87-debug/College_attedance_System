import os
from flask import Flask, jsonify

import config
from routes.face_registration import face_registration_bp
from routes.face_recognition import face_recognition_bp


def create_app() -> Flask:
    app = Flask(__name__)
    app.config["MAX_CONTENT_LENGTH"] = 24 * 1024 * 1024  # 24 MB JSON burst safety cap

    app.register_blueprint(face_registration_bp)
    app.register_blueprint(face_recognition_bp)

    @app.route("/health", methods=["GET"])
    def health():
        yunet_ok = os.path.exists(config.YUNET_MODEL_PATH)
        sface_ok = os.path.exists(config.SFACE_MODEL_PATH)
        status = "healthy" if (yunet_ok and sface_ok) else "degraded"
        return jsonify({
            "status": status,
            "service": "SmartAttend Python AI Face Recognition Service",
            "model_version": config.MODEL_VERSION,
            "models_loaded": {
                "yunet_detector": yunet_ok,
                "sface_recognizer": sface_ok,
            },
            "calibrated_threshold": config.MATCH_COSINE_THRESHOLD,
        }), 200 if status == "healthy" else 503

    return app


app = create_app()

if __name__ == "__main__":
    app.run(host=config.AI_HOST, port=config.AI_PORT, threaded=True)
