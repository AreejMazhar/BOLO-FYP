FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
RUN apt-get update && apt-get install -y --no-install-recommends libsndfile1 ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /srv/bolo
COPY backend/requirements.txt backend/requirements-ml.txt backend/
ARG INSTALL_ML=true
RUN pip install -r backend/requirements.txt \
 && if [ "$INSTALL_ML" = "true" ]; then pip install --extra-index-url https://download.pytorch.org/whl/cpu -r backend/requirements-ml.txt; fi

COPY backend/app backend/app
COPY content content
COPY dataset dataset

WORKDIR /srv/bolo/backend
ENV CONTENT_LIBRARY_PATH=/srv/bolo/content/content_library.json DATASET_ROOT=/srv/bolo/dataset HF_HOME=/srv/hf
RUN useradd -m bolo && mkdir -p /srv/hf && chown -R bolo /srv
USER bolo
EXPOSE 8000
HEALTHCHECK CMD python -c "import urllib.request;urllib.request.urlopen('http://localhost:8000/health')" || exit 1
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000}"]
