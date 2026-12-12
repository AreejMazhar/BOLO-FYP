"""Report data endpoints. The app renders PDFs; these return aggregates computed from stored records."""
from __future__ import annotations

from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status

from app.api.deps import Parent, current_parent, owned_child, repository
from app.config import Settings, get_settings
from app.schemas.practice import EXPRESSIVE, RECEPTIVE
from app.services import adaptive_service, content_service, rewards_service
from app.services.repository import Repository

router = APIRouter(prefix="/api/v1/reports", tags=["reports"])
_REC = {a.value for a in RECEPTIVE}
_EXP = {a.value for a in EXPRESSIVE}


def _ts(s: dict) -> datetime:
    return datetime.fromisoformat(str(s["createdAt"]).replace("Z", "+00:00"))


def build_progress(child: dict, sessions: list[dict], recommendation: dict) -> dict:
    by_target: dict[str, dict] = defaultdict(lambda: {"attempts": 0, "evidence": 0, "correct": 0})
    for s in sessions:
        for o in s.get("outcomes", []):
            t = by_target[o["target_id"]]
            t["attempts"] += 1
            if o.get("correct") is not None:
                t["evidence"] += 1
                t["correct"] += 1 if o["correct"] else 0

    categories = []
    targets = {t["targetId"]: t for t in content_service.targets(active_only=False)}
    for c in content_service.categories():
        ids = [tid for tid, t in targets.items() if t["categoryId"] == c["categoryId"] and t["isActive"]]
        if not c["isActive"] or not ids:
            categories.append({"categoryId": c["categoryId"], "name": c["englishName"], "active": False,
                               "practisedTargets": 0, "totalTargets": 0, "percent": None})
            continue
        practised = sum(1 for tid in ids if by_target.get(tid, {}).get("attempts"))
        categories.append({"categoryId": c["categoryId"], "name": c["englishName"], "active": True,
                           "practisedTargets": practised, "totalTargets": len(ids),
                           "percent": round(100 * practised / len(ids))})

    now = datetime.now(timezone.utc)
    week_start = (now - timedelta(days=now.weekday())).replace(hour=0, minute=0, second=0, microsecond=0)
    weekly = Counter()
    weekly_ms = 0
    for s in sessions:
        ts = _ts(s)
        if ts >= week_start:
            weekly[ts.weekday()] += 1
            weekly_ms += int(s.get("duration_ms") or 0)

    def perf(kinds: set[str]) -> dict:
        sel = [s for s in sessions if s.get("activity_type") in kinds]
        obs = [o for s in sel for o in s.get("outcomes", []) if o.get("correct") is not None]
        return {"sessions": len(sel), "completed": sum(1 for s in sel if s.get("completed")),
                "evidence": len(obs), "correct": sum(1 for o in obs if o["correct"])}

    return {
        "child": {"childId": child["childId"], "name": child.get("name"), "age": child.get("age")},
        "totals": {
            "sessions": len(sessions),
            "completed": sum(1 for s in sessions if s.get("completed")),
            "practice_time_ms": sum(int(s.get("duration_ms") or 0) for s in sessions),
            "stars": child.get("totalStars", 0),
            "speaking_attempts": sum(1 for s in sessions if s.get("activity_type") in _EXP),
        },
        "weekly": {"sessions_by_weekday": [weekly.get(i, 0) for i in range(7)], "practice_time_ms": weekly_ms},
        "receptive": perf(_REC),
        "expressive": perf(_EXP),
        "categories": categories,
        "targets": by_target,
        "badges": [rewards_service.BADGES[b] for b in child.get("badges", []) if b in rewards_service.BADGES],
        "recommendation": recommendation,
        "disclaimer": "Bolo provides guided home-practice activities. It does not diagnose speech disorders or "
                      "replace professional speech-language assessment or therapy.",
    }


@router.get("/progress/{child_id}")
def progress(child_id: str, parent: Parent = Depends(current_parent), repo: Repository = Depends(repository),
             settings: Settings = Depends(get_settings)):
    child = owned_child(child_id, parent, repo)
    sessions = repo.list_sessions(parent.uid, child_id)
    rec = adaptive_service.recommendation(repo, parent.uid, child_id, settings).model_dump(mode="json")
    return build_progress(child, sessions, rec)


@router.get("/session/{session_id}")
def session(session_id: str, parent: Parent = Depends(current_parent), repo: Repository = Depends(repository)):
    found = repo.get_session(parent.uid, session_id)
    if found is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Session not found")
    child_id, data = found
    child = repo.get_child(parent.uid, child_id) or {}
    targets = []
    for o in data.get("outcomes", []):
        t = content_service.target(o["target_id"]) or {}
        targets.append({**o, "urduWord": t.get("urduWord"), "englishWord": t.get("englishWord")})
    return {"session": data, "child": {"childId": child_id, "name": child.get("name"), "age": child.get("age")},
            "targets": targets}
