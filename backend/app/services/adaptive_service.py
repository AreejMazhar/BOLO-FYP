"""Adaptive recommendations built on per-target BKT estimates. Independent of any UI."""
from __future__ import annotations

from app.config import Settings
from app.ml import bkt_service
from app.schemas.practice import AdaptiveState, Recommendation
from app.services import content_service
from app.services.repository import Repository, utcnow

MSG_REPEAT = "Let's practise this word once more!"
MSG_PROGRESS = "Wonderful! You're ready for another word!"
MSG_MORE_DATA = "Bolo needs a little more practice data for this word."


def params_from(settings: Settings) -> bkt_service.BktParams:
    return bkt_service.BktParams(settings.bkt_prior, settings.bkt_learn, settings.bkt_guess, settings.bkt_slip)


def observations_for(sessions: list[dict], target_id: str) -> list[int]:
    obs: list[int] = []
    for s in sorted(sessions, key=lambda s: s["createdAt"]):
        for o in s.get("outcomes", []):
            if o.get("target_id") == target_id and o.get("correct") is not None:
                obs.append(1 if o["correct"] else 0)
    return obs


def compute_state(target_id: str, obs: list[int], settings: Settings) -> AdaptiveState:
    est = bkt_service.estimate(obs, params_from(settings), settings.bkt_engine, skill=target_id)
    if est.observations < settings.bkt_min_observations:
        rec, msg, mastered = "needs_more_data", MSG_MORE_DATA, False
    elif est.p_known >= settings.bkt_mastery_threshold:
        rec, msg, mastered = "progress", MSG_PROGRESS, True
    else:
        rec, msg, mastered = "repeat", MSG_REPEAT, False
    return AdaptiveState(
        target_id=target_id, p_known=est.p_known, observations=est.observations,
        correct_observations=est.correct, mastered=mastered, recommendation=rec,
        message=msg, engine=est.engine, updated_at=utcnow(),
    )


def update_targets(repo: Repository, parent_uid: str, child_id: str, target_ids: list[str], settings: Settings) -> list[AdaptiveState]:
    sessions = repo.list_sessions(parent_uid, child_id)
    states = []
    for tid in dict.fromkeys(target_ids):
        state = compute_state(tid, observations_for(sessions, tid), settings)
        repo.save_adaptive(parent_uid, child_id, tid, state.model_dump(mode="json"))
        states.append(state)
    return states


def recommendation(repo: Repository, parent_uid: str, child_id: str, settings: Settings) -> Recommendation:
    stored = {s["target_id"]: AdaptiveState(**s) for s in repo.list_adaptive(parent_uid, child_id)}
    again = sorted([s for s in stored.values() if s.recommendation == "repeat"], key=lambda s: s.p_known)
    ready = [s for s in stored.values() if s.recommendation == "progress"]
    active = [t["targetId"] for t in content_service.targets()]
    needs = [t for t in active if t not in stored or stored[t].recommendation == "needs_more_data"]
    # Next: words needing repetition first, then words with too little data (introduced order).
    next_ids = [s.target_id for s in again][:3]
    next_ids += [t for t in needs if t not in next_ids][: max(0, 5 - len(next_ids))]
    engines = {s.engine for s in stored.values()}
    engine = engines.pop() if len(engines) == 1 else (", ".join(sorted(engines)) or bkt_service.PYBKT_LABEL)
    return Recommendation(child_id=child_id, practise_again=again, ready_to_progress=ready,
                          needs_more_data=needs, next_target_ids=next_ids, engine=engine)
