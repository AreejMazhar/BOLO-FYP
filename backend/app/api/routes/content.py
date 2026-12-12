from __future__ import annotations

from typing import Optional

from fastapi import APIRouter, HTTPException, status

from app.services import content_service

router = APIRouter(prefix="/api/v1/content", tags=["content"])


@router.get("/categories")
def categories(active_only: bool = False):
    return {"categories": content_service.categories(active_only)}


@router.get("/targets")
def targets(category_id: Optional[str] = None, include_inactive: bool = False):
    return {"targets": content_service.targets(category_id, active_only=not include_inactive)}


@router.get("/targets/{target_id}")
def target(target_id: str):
    t = content_service.target(target_id)
    if t is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Target not found")
    return t
