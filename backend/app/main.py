"""Bolo FastAPI application entry point.

Run locally:  uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
Swagger UI:   http://localhost:8000/docs
"""
from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.routes import adaptive, content, dataset, practice, reports, speech
from app.config import get_settings
from app.ml import bkt_service
from app.ml.model_loader import get_engine

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("bolo")


@asynccontextmanager
async def lifespan(app: FastAPI):
    s = get_settings()
    if s.environment == "production" and s.auth_dev_bypass:
        raise RuntimeError("AUTH_DEV_BYPASS must be false in production")
    if s.preload_model:
        log.info("Preloading ASR model (%s) available=%s", s.asr_model, get_engine().is_available())
    yield


app = FastAPI(
    title="Bolo API",
    version="1.0.0",
    description="Backend for Bolo: AI-Based Urdu Speech Therapy Support App for Children. "
                "Supplementary home practice only - not a diagnostic tool.",
    lifespan=lifespan,
)
app.add_middleware(CORSMiddleware, allow_origins=get_settings().cors_origins, allow_methods=["*"], allow_headers=["*"])

for r in (speech.router, practice.router, adaptive.router, dataset.router, content.router, reports.router):
    app.include_router(r)


@app.get("/health", tags=["health"])
def health():
    s = get_settings()
    return {
        "status": "ok",
        "environment": s.environment,
        "asr_model": s.asr_model,
        "asr_loaded": None if not s.preload_model else get_engine().is_available(),
        "bkt_engine": bkt_service.PYBKT_LABEL if (s.bkt_engine == "pybkt" and bkt_service.pybkt_available())
        else bkt_service.FALLBACK_LABEL,
        "repository": s.repository_backend,
        "audio_retention_enabled": s.audio_retention_enabled,
    }
