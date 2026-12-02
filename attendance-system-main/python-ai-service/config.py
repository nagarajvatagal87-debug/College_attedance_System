import os

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODELS_DIR = os.path.join(BASE_DIR, "models")

AI_HOST = os.environ.get("AI_SERVICE_HOST", "0.0.0.0" if os.environ.get("PORT") else "127.0.0.1")
AI_PORT = int(os.environ.get("PORT", os.environ.get("AI_SERVICE_PORT", "5001")))

# Shared-secret service auth between Java backend and Python AI microservice
AI_API_KEY = os.environ.get("AI_SERVICE_API_KEY", "smartattend-internal-ai-key-2026")

# Symmetric AES-128 Fernet key path (persisted locally outside webroot if env var not provided)
AI_FERNET_KEY_ENV = os.environ.get("AI_FERNET_KEY", "")
KEY_FILE_PATH = os.path.join(BASE_DIR, ".embedding_fernet.key")

YUNET_MODEL_PATH = os.path.join(MODELS_DIR, "face_detection_yunet_2023mar.onnx")
SFACE_MODEL_PATH = os.path.join(MODELS_DIR, "face_recognition_sface_2021dec.onnx")
MODEL_VERSION = "SFace-2021dec+YuNet-2023mar"

# Calibrated thresholds for SFace cosine similarity (OpenCV official cutoff ~ 0.363)
MATCH_COSINE_THRESHOLD = float(os.environ.get("FACE_MATCH_THRESHOLD", "0.38"))
DUPLICATE_COSINE_THRESHOLD = float(os.environ.get("FACE_DUPLICATE_THRESHOLD", "0.42"))
AMBIGUITY_MARGIN = 0.04

# Image quality and anti-spoofing parameters
MAX_IMAGE_BYTES = 5 * 1024 * 1024
MIN_IMAGE_DIM = 140
MAX_IMAGE_DIM = 4096
MIN_FACE_SIZE_PX = 55
MIN_DET_SCORE = 0.70
MIN_LAPLACIAN_VAR = 30.0
MIN_BRIGHTNESS = 38.0
MAX_BRIGHTNESS = 228.0
MAX_GLARE_RATIO = 0.32
