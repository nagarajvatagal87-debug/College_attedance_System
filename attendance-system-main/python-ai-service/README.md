# SmartAttend Python AI Face Recognition Microservice

Provides YuNet face detection, 5-point landmark face alignment, SFace 128-D normalized embeddings, multi-frame / passive liveness checks, and Fernet AES encrypted template storage/matching.

## 1. Install Dependencies
```powershell
cd python-ai-service
python -m pip install -r requirements.txt
```

## 2. Verify ONNX Models
Ensure `models/` contains:
- `face_detection_yunet_2023mar.onnx`
- `face_recognition_sface_2021dec.onnx`

## 3. Environment Variables (Optional Overrides)
- `AI_SERVICE_HOST` (default `127.0.0.1`)
- `AI_SERVICE_PORT` (default `5001`)
- `AI_SERVICE_API_KEY` (must match Java `AiClient`, default `smartattend-internal-ai-key-2026`)
- `AI_FERNET_KEY` (optional base64 Fernet key; otherwise auto-persisted in `.embedding_fernet.key`)
- `FACE_MATCH_THRESHOLD` (default `0.38`)

## 4. Start the Microservice
```powershell
python app.py
```

## 5. Browser Webcam Requirement
`navigator.mediaDevices.getUserMedia()` works on `http://localhost:8085` or `http://127.0.0.1:8085`. When deployed to another LAN/cloud domain, serve Tomcat behind **HTTPS**.
