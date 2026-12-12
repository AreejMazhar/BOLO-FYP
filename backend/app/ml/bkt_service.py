"""Bayesian Knowledge Tracing per (child, target).

Primary engine: pyBKT with the configured (or later fitted) parameters held fixed, used to
compute the learner's posterior P(known) after the observed sequence.
Fallback: a clearly-labelled rule-based estimate used only when pyBKT is unavailable.
"""
from __future__ import annotations

import logging
from dataclasses import dataclass
from typing import Optional, Sequence

log = logging.getLogger("bolo.bkt")

PYBKT_LABEL = "pyBKT"
FALLBACK_LABEL = "fallback-rule-based (not BKT)"


@dataclass(frozen=True)
class BktParams:
    prior: float = 0.2
    learn: float = 0.15
    guess: float = 0.2
    slip: float = 0.1

    def validate(self) -> None:
        for name, v in (("prior", self.prior), ("learn", self.learn), ("guess", self.guess), ("slip", self.slip)):
            if not 0.0 < v < 1.0:
                raise ValueError(f"BKT parameter {name} must be in (0,1), got {v}")
        if self.guess + self.slip >= 1.0:
            raise ValueError("guess + slip must be < 1 for an identifiable BKT model")


@dataclass
class BktEstimate:
    p_known: float
    observations: int
    correct: int
    engine: str


def pybkt_available() -> bool:
    try:
        import pyBKT.models  # noqa: F401

        return True
    except Exception:
        return False


def bkt_posterior_closed_form(observations: Sequence[int], p: BktParams) -> float:
    """Standard BKT forward update (Corbett & Anderson 1995). Used to cross-check pyBKT."""
    pl = p.prior
    for obs in observations:
        if obs:
            num = pl * (1 - p.slip)
            den = num + (1 - pl) * p.guess
        else:
            num = pl * p.slip
            den = num + (1 - pl) * (1 - p.guess)
        cond = num / den if den > 0 else pl
        pl = cond + (1 - cond) * p.learn
    return pl


def estimate_pybkt(observations: Sequence[int], p: BktParams, skill: str = "target") -> float:
    import numpy as np
    import pandas as pd
    from pyBKT.models import Model

    # A trailing dummy row lets us read the posterior AFTER the last real observation:
    # pyBKT's state_predictions[i] is P(L) before observation i (independent of row i's value).
    seq = list(observations) + [0]
    df = pd.DataFrame({
        "order_id": list(range(1, len(seq) + 1)),
        "user_id": ["learner"] * len(seq),
        "skill_name": [skill] * len(seq),
        "correct": seq,
    })
    model = Model(seed=7, num_fits=1)
    model.coef_ = {skill: {
        "prior": float(p.prior),
        "learns": np.array([p.learn]),
        "guesses": np.array([p.guess]),
        "slips": np.array([p.slip]),
        "forgets": np.array([0.0]),
    }}
    model.fit(data=df, fixed=True)
    preds = model.predict(data=df)
    return float(preds["state_predictions"].iloc[-1])


def estimate_fallback(observations: Sequence[int], p: BktParams) -> float:
    """Rule-based heuristic: weighted recent accuracy. NOT Bayesian Knowledge Tracing."""
    if not observations:
        return p.prior
    recent = list(observations)[-5:]
    weights = list(range(1, len(recent) + 1))
    acc = sum(w * o for w, o in zip(weights, recent)) / sum(weights)
    return round(0.15 + 0.8 * acc, 4)


def estimate(observations: Sequence[int], p: BktParams, engine: str = "pybkt", skill: str = "target") -> BktEstimate:
    p.validate()
    obs = [1 if o else 0 for o in observations]
    if engine == "pybkt" and pybkt_available():
        try:
            pk = estimate_pybkt(obs, p, skill) if obs else p.prior
            return BktEstimate(round(pk, 4), len(obs), sum(obs), PYBKT_LABEL)
        except Exception as exc:  # pragma: no cover - defensive
            log.warning("pyBKT failed, using labelled fallback: %s", exc)
    return BktEstimate(estimate_fallback(obs, p), len(obs), sum(obs), FALLBACK_LABEL)


def fit_parameters(rows: list[dict], skill: Optional[str] = None) -> dict:
    """Fit BKT parameters with pyBKT EM on accumulated real practice data (research use).

    rows: [{user_id, skill_name, correct, order_id}]
    """
    import pandas as pd
    from pyBKT.models import Model

    df = pd.DataFrame(rows)
    model = Model(seed=7, num_fits=5)
    model.fit(data=df, skills=skill) if skill else model.fit(data=df)
    return {k: {pk: (float(v) if not hasattr(v, "__len__") else [float(x) for x in v]) for pk, v in d.items()}
            for k, d in model.coef_.items()}
