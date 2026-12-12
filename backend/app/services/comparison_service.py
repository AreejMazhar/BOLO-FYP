"""Urdu text normalisation and target-to-transcription comparison.

RapidFuzz similarity is reported as an *exploratory* number only. It is never used as a
pronunciation score; the recognition status is decided by exact (normalised) matching.
"""
from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass
from typing import Optional

from rapidfuzz import fuzz

# Arabic-script code points that commonly appear in ASR output but have Urdu equivalents.
_CHAR_MAP = {
    "ي": "ی",  # Arabic yeh -> Farsi/Urdu yeh
    "ى": "ی",  # alef maksura -> Urdu yeh
    "ك": "ک",  # Arabic kaf -> keheh
    "ه": "ہ",  # Arabic heh -> heh goal
    "ە": "ہ",  # ae -> heh goal
    "ة": "ہ",  # teh marbuta -> heh goal
    "ۀ": "ہ",  # heh with yeh above -> heh goal (hamza handled separately)
    "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
    "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
    "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
    "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9",
}
# Harakat / diacritics, superscript alef, tatweel and zero-width characters.
_STRIP = re.compile("[ؐ-ًؚ-ٰٟۖ-ۭـ​-‏‪-‮⁦-⁩﻿]")
_PUNCT = re.compile(r"[،؛؟۔.,!?;:\"'()\[\]{}<>\-_/\\|*`~@#$%^&+=]")
_WS = re.compile(r"\s+")


def normalize_urdu(text: Optional[str]) -> str:
    if not text:
        return ""
    t = unicodedata.normalize("NFC", text)
    t = "".join(_CHAR_MAP.get(ch, ch) for ch in t)
    t = _STRIP.sub("", t)
    t = _PUNCT.sub(" ", t)
    t = _WS.sub(" ", t).strip()
    return t.lower()  # affects only Latin characters (e.g. Whisper romanisation)


@dataclass
class Comparison:
    normalized_target: str
    normalized_transcription: str
    is_empty: bool
    contains_target: bool
    similarity: Optional[float]


def compare(target: str, transcription: Optional[str]) -> Comparison:
    nt = normalize_urdu(target)
    nh = normalize_urdu(transcription)
    if not nh:
        return Comparison(nt, nh, True, False, None)
    tokens = nh.split(" ")
    contains = nh == nt or nt in tokens or (" " in nt and nt in nh)
    sim = float(fuzz.ratio(nt, nh))
    return Comparison(nt, nh, False, contains, round(sim, 1))


def error_rates(references: list[str], hypotheses: list[str]) -> dict[str, float]:
    """WER/CER for evaluation on *real, annotated* data only."""
    import jiwer

    refs = [normalize_urdu(r) for r in references]
    hyps = [normalize_urdu(h) for h in hypotheses]
    return {"wer": float(jiwer.wer(refs, hyps)), "cer": float(jiwer.cer(refs, hyps))}
