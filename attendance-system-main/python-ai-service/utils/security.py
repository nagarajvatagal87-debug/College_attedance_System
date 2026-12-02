import base64
import hashlib
import hmac
import json
import os
from functools import wraps

import numpy as np
from cryptography.fernet import Fernet, InvalidToken
from flask import jsonify, request

import config


def _load_or_create_fernet_key() -> bytes:
    if config.AI_FERNET_KEY_ENV.strip():
        return config.AI_FERNET_KEY_ENV.strip().encode("utf-8")
    if os.path.exists(config.KEY_FILE_PATH):
        with open(config.KEY_FILE_PATH, "rb") as f:
            key = f.read().strip()
            if key:
                return key
    key = Fernet.generate_key()
    with open(config.KEY_FILE_PATH, "wb") as f:
        f.write(key)
    return key


_FERNET = Fernet(_load_or_create_fernet_key())


def encrypt_embedding(vec: np.ndarray) -> str:
    payload = json.dumps([round(float(x), 6) for x in vec.tolist()]).encode("utf-8")
    return _FERNET.encrypt(payload).decode("utf-8")


def decrypt_embedding(token: str) -> np.ndarray:
    try:
        raw = _FERNET.decrypt(token.encode("utf-8"))
        arr = json.loads(raw.decode("utf-8"))
        return np.asarray(arr, dtype=np.float32)
    except (InvalidToken, ValueError, TypeError) as exc:
        raise ValueError(f"Failed to decrypt face template: {exc}")


def verify_api_key(fn):
    @wraps(fn)
    def wrapper(*args, **kwargs):
        provided = request.headers.get("X-AI-API-Key", "")
        if not provided or not hmac.compare_digest(provided, config.AI_API_KEY):
            return jsonify({
                "success": False,
                "error_code": "UNAUTHORIZED_AI_CLIENT",
                "message": "Invalid or missing X-AI-API-Key header"
            }), 401
        return fn(*args, **kwargs)
    return wrapper
