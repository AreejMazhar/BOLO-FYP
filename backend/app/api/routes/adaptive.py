from __future__ import annotations

from fastapi import APIRouter, Depends

from app.api.deps import Parent, current_parent, owned_child, repository
from app.config import Settings, get_settings
from app.schemas.practice import AdaptiveState, AdaptiveUpdateIn, Recommendation
from app.services import adaptive_service
from app.services.repository import Repository

router = APIRouter(prefix="/api/v1/adaptive", tags=["adaptive"])


@router.post("/update", response_model=list[AdaptiveState])
def update(body: AdaptiveUpdateIn, parent: Parent = Depends(current_parent), repo: Repository = Depends(repository),
           settings: Settings = Depends(get_settings)):
    owned_child(body.child_id, parent, repo)
    return adaptive_service.update_targets(repo, parent.uid, body.child_id, body.target_ids, settings)


@router.get("/recommendation/{child_id}", response_model=Recommendation)
def recommendation(child_id: str, parent: Parent = Depends(current_parent), repo: Repository = Depends(repository),
                   settings: Settings = Depends(get_settings)):
    owned_child(child_id, parent, repo)
    return adaptive_service.recommendation(repo, parent.uid, child_id, settings)
