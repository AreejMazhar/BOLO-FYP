"""Dataset management endpoints. Protected: require an authenticated account."""
from __future__ import annotations

from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel

from app.api.deps import Parent, current_parent
from app.config import Settings, get_settings
from app.dataset import loader, preprocessing, validator
from app.services import content_service

router = APIRouter(prefix="/api/v1/dataset", tags=["dataset"])


class SubsetIn(BaseModel):
    subset: str = "synthetic_demo"


def _load(settings: Settings, subset: str):
    root = Path(settings.dataset_root)
    try:
        path = loader.subset_path(root, subset)
    except ValueError as exc:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(exc))
    if not path.exists():
        return None, root / subset
    return loader.load_csv(path), root / subset


@router.get("/status")
def dataset_status(parent: Parent = Depends(current_parent), settings: Settings = Depends(get_settings)):
    out = {}
    for subset in loader.SUBSETS:
        df, _ = _load(settings, subset)
        out[subset] = {"metadata_present": df is not None, "records": 0 if df is None else len(df)}
    out["note"] = "Synthetic demo records are for app testing only and are never used for training or evaluation."
    return out


@router.post("/validate")
def validate(body: SubsetIn, parent: Parent = Depends(current_parent), settings: Settings = Depends(get_settings)):
    df, audio_root = _load(settings, body.subset)
    if df is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, f"No metadata.csv for subset {body.subset}")
    rep = validator.validate(df, subset=body.subset, known_target_ids=content_service.target_ids(), audio_root=audio_root)
    return rep.as_dict()


@router.post("/preprocess")
def preprocess(body: SubsetIn, parent: Parent = Depends(current_parent), settings: Settings = Depends(get_settings)):
    df, audio_root = _load(settings, body.subset)
    if df is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, f"No metadata.csv for subset {body.subset}")
    rep = validator.validate(df, subset=body.subset, known_target_ids=content_service.target_ids(), audio_root=audio_root)
    if not rep.ok:
        raise HTTPException(422, {"message": "Fix validation errors first", **rep.as_dict()})
    out_root = Path(settings.dataset_root) / "processed" / body.subset
    cleaned, log = preprocessing.preprocess_subset(df, audio_root=audio_root, output_root=out_root / "audio")
    out_root.mkdir(parents=True, exist_ok=True)
    cleaned.to_csv(out_root / "metadata_clean.csv", index=False)
    return {"subset": body.subset, "processed": len(log), "log": log,
            "output": str(out_root.relative_to(Path(settings.dataset_root)))}


@router.get("/summary")
def summary(subset: str = "synthetic_demo", parent: Parent = Depends(current_parent),
            settings: Settings = Depends(get_settings)):
    df, _ = _load(settings, subset)
    if df is None:
        return {"subset": subset, "records": 0}
    return {"subset": subset, **preprocessing.summary(df)}
