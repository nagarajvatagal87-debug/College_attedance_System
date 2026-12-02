FROM python:3.11-slim

WORKDIR /app

# OpenCV minimal shared libs
RUN apt-get update && apt-get install -y --no-install-recommends \
    libglib2.0-0 libsm6 libxext6 libxrender1 libgomp1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

ENV AI_SERVICE_HOST=0.0.0.0
EXPOSE 5001

CMD ["sh", "-c", "gunicorn -w 2 -b 0.0.0.0:${PORT:-5001} --timeout 60 app:app"]
