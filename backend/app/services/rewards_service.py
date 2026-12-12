"""Participation-based stars and badges. Stars never depend on perfect answers."""
from __future__ import annotations

from app.schemas.practice import EXPRESSIVE, ActivityType

STARS = {
    ActivityType.LISTEN_PICK: 1,
    ActivityType.BASKET: 2,
    ActivityType.MEMORY: 2,
    ActivityType.SEQUENCING: 2,
    ActivityType.GUIDED_SPEECH: 2,
    ActivityType.PICTURE_NAMING: 2,
    ActivityType.LISTEN_THEN_SAY: 2,
}
COMPLETION_BONUS = 1

BADGES = {
    "first_steps": "First Steps",
    "good_listener": "Good Listener",
    "memory_star": "Memory Star",
    "speaking_star": "Speaking Star",
    "super_learner": "Super Learner",
    "bolo_champion": "Bolo Champion",
}


def stars_for(activity: ActivityType, completed: bool) -> int:
    return STARS[activity] + (COMPLETION_BONUS if completed else 0)


def earned_badges(sessions: list[dict], total_stars: int) -> set[str]:
    kinds = [s.get("activity_type") for s in sessions]
    out: set[str] = set()
    if sessions:
        out.add("first_steps")
    if sum(k in ("listen_pick", "basket") for k in kinds) >= 5:
        out.add("good_listener")
    if sum(k in ("memory", "sequencing") for k in kinds) >= 5:
        out.add("memory_star")
    if sum(k in {a.value for a in EXPRESSIVE} for k in kinds) >= 10:
        out.add("speaking_star")
    if len({k for k in kinds}) >= 5:
        out.add("super_learner")
    if total_stars >= 100:
        out.add("bolo_champion")
    return out


def new_badges(all_sessions: list[dict], total_stars_after: int, existing: list[str]) -> list[str]:
    return sorted(earned_badges(all_sessions, total_stars_after) - set(existing))
