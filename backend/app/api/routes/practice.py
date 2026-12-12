from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.api.deps import Parent, current_parent, owned_child, repository
from app.config import Settings, get_settings
from app.schemas.practice import PracticeAttemptIn, PracticeAttemptOut
from app.services import adaptive_service, content_service, rewards_service
from app.services.repository import Repository, utcnow

router = APIRouter(prefix="/api/v1/practice", tags=["practice"])


@router.post("/attempt", response_model=PracticeAttemptOut, status_code=status.HTTP_201_CREATED)
def record_attempt(body: PracticeAttemptIn, parent: Parent = Depends(current_parent),
                   repo: Repository = Depends(repository), settings: Settings = Depends(get_settings)):
    owned_child(body.child_id, parent, repo)
    known = content_service.target_ids()
    unknown = [o.target_id for o in body.outcomes if o.target_id not in known]
    if unknown:
        raise HTTPException(422, f"Unknown target ids: {unknown}")

    stars = rewards_service.stars_for(body.activity_type, body.completed)
    data = body.model_dump(mode="json")
    data["outcomes"] = [o.model_dump(mode="json") for o in body.outcomes]
    data["createdAt"] = utcnow().isoformat()
    data["source"] = "backend"
    created, total, badges = repo.create_session_once(parent.uid, body.child_id, body.attempt_id, data, stars,
                                                      rewards_service.new_badges)
    adaptive = adaptive_service.update_targets(repo, parent.uid, body.child_id,
                                               [o.target_id for o in body.outcomes], settings)
    return PracticeAttemptOut(session_id=body.attempt_id, duplicate=not created,
                              stars_awarded=stars if created else 0, total_stars=total,
                              adaptive=adaptive, new_badges=badges)


@router.get("/history/{child_id}")
def history(child_id: str, limit: int = Query(100, ge=1, le=500), parent: Parent = Depends(current_parent),
            repo: Repository = Depends(repository)):
    owned_child(child_id, parent, repo)
    sessions = repo.list_sessions(parent.uid, child_id, limit)
    return {"child_id": child_id, "count": len(sessions), "sessions": list(reversed(sessions))}
