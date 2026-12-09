"""StyleAI — User Preference & Feedback Learning (v2).

Two-part system:
1. Static Preferences  — boost for user's preferred styles/colors
2. Feedback Learning   — learn from user accepts/rejects over time

v2 improvements over v1:
- Outfit fingerprints (color set + dominant style + category set)
  replace simple frequency counters — captures COMBINATIONS not just
  individual attributes.
- Cosine-style Jaccard similarity between fingerprints means the model
  rewards outfits that resemble previously liked ones holistically,
  not just "user likes Casual" counting.
- Recency weighting — recent feedback influences score more than old.
- Feedback file now stores fingerprints alongside raw counts.
"""

from __future__ import annotations

import json
import os
from collections import Counter
from datetime import datetime

FEEDBACK_DIR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    "..", "..", "..", "data", "user_feedback"
)

# How many fingerprints to keep per user (liked / disliked)
MAX_FINGERPRINTS = 200


# ──────────────────────────────────────────────────
# 1. Static Preference Scoring
# ──────────────────────────────────────────────────

# Core clothing slots only — accessories must not affect preference scoring.
# Including Watch/Ring in the item list dilutes style/color ratios because
# accessories carry AI-tagged styles (often "Formal") that don't match the
# user's clothing preferences, unfairly penalising outfits with accessories.
_PREF_CORE_SLOTS = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}


def preference_score(
    outfit: dict[str, dict],
    user_profile: dict | None = None,
) -> float:
    """Score based on user's stated preferences.

    Only core clothing items (Tops, Bottoms, Dresses, Shoes, Jackets) are
    considered — accessories are excluded so their AI-tagged styles do not
    dilute the style/color match ratios.

    Args:
        outfit:       Dict of slot -> item dict.
        user_profile: User profile with optional keys:
                        style_preferences: list[str]
                        color_preferences: list[str]
                        disliked_colors:   list[str]

    Returns:
        Score from 0.0 to 100.0.
    """
    if not user_profile:
        return 50.0

    score = 50.0
    # Only core clothing items — exclude accessories
    items = [item for slot, item in outfit.items() if slot in _PREF_CORE_SLOTS]

    if not items:
        return score

    # ── Style preference boost ──
    preferred_styles = user_profile.get("style_preferences", [])
    if preferred_styles:
        style_matches = sum(
            1 for item in items
            if item.get("style", "") in preferred_styles
        )
        score += (style_matches / len(items)) * 30

    # ── Color preference boost ──
    preferred_colors = user_profile.get("color_preferences", [])
    if preferred_colors:
        color_matches = sum(
            1 for item in items
            if any(pc.lower() in item.get("color", "").lower()
                   for pc in preferred_colors)
        )
        score += (color_matches / len(items)) * 15

    # ── Disliked colors penalty ──
    disliked_colors = user_profile.get("disliked_colors", [])
    if disliked_colors:
        disliked_matches = sum(
            1 for item in items
            if any(dc.lower() in item.get("color", "").lower()
                   for dc in disliked_colors)
        )
        score -= disliked_matches * 10

    return max(0.0, min(100.0, score))


# ──────────────────────────────────────────────────
# 2. Feedback Learning (v2 — fingerprint-based)
# ──────────────────────────────────────────────────

def _get_feedback_path(user_id: str) -> str:
    os.makedirs(FEEDBACK_DIR, exist_ok=True)
    return os.path.join(FEEDBACK_DIR, f"{user_id}_feedback.json")


def _load_feedback(user_id: str) -> dict:
    path = _get_feedback_path(user_id)
    if os.path.exists(path):
        try:
            with open(path, "r") as f:
                return json.load(f)
        except (json.JSONDecodeError, IOError):
            pass
    return {
        # v1 counters (kept for backward compat)
        "liked_styles": {},
        "disliked_styles": {},
        "liked_colors": {},
        "disliked_colors": {},
        # v2 fingerprint lists
        "liked_fingerprints": [],
        "disliked_fingerprints": [],
        "total_likes": 0,
        "total_dislikes": 0,
    }


def _save_feedback(user_id: str, data: dict):
    path = _get_feedback_path(user_id)
    with open(path, "w") as f:
        json.dump(data, f, indent=2)


# ── Fingerprint helpers ────────────────────────────────────────────────────────

def _outfit_fingerprint(outfit: dict[str, dict]) -> dict:
    """Create a compact fingerprint of an outfit for similarity matching.

    Captures:
    - Sorted list of all item colors
    - Dominant style
    - Sorted list of item categories
    - Timestamp (for recency weighting)
    """
    items = list(outfit.values())
    colors = sorted({
        item.get("color", "").strip()
        for item in items
        if item.get("color", "").strip()
    })
    styles = [item.get("style", "Casual") for item in items]
    dominant_style = Counter(styles).most_common(1)[0][0] if styles else "Casual"
    categories = sorted({
        item.get("category", slot)
        for slot, item in outfit.items()
        if slot in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets")
    })

    return {
        "colors":         colors,
        "dominant_style": dominant_style,
        "categories":     categories,
        "timestamp":      datetime.utcnow().isoformat(),
    }


def _fingerprint_similarity(fp1: dict, fp2: dict) -> float:
    """Compute similarity between two outfit fingerprints (0.0 – 1.0).

    Three dimensions:
    - Jaccard similarity on color sets      (50% weight)
    - Exact match on dominant style         (30% weight)
    - Jaccard similarity on category sets   (20% weight)

    Adding category similarity means "Blazer + Trousers + Shoes" and
    "Blazer + Jeans + Shoes" register as more similar to each other than
    either does to "T-Shirt + Shorts" — even if their colours overlap.
    """
    # Colour Jaccard
    c1, c2 = set(fp1.get("colors", [])), set(fp2.get("colors", []))
    c_union = c1 | c2
    color_sim = len(c1 & c2) / len(c_union) if c_union else 0.0

    # Dominant style match
    style_sim = 1.0 if fp1.get("dominant_style") == fp2.get("dominant_style") else 0.0

    # Category Jaccard
    cat1, cat2 = set(fp1.get("categories", [])), set(fp2.get("categories", []))
    cat_union = cat1 | cat2
    cat_sim = len(cat1 & cat2) / len(cat_union) if cat_union else 0.0

    return 0.50 * color_sim + 0.30 * style_sim + 0.20 * cat_sim


def _recency_weight(timestamp_str: str, decay_days: float = 60.0) -> float:
    """Return a 0-1 weight that decays exponentially with age.

    Recent interactions have higher weight; interactions older than
    decay_days are weighted near zero.
    """
    try:
        ts = datetime.fromisoformat(timestamp_str)
        age_days = (datetime.utcnow() - ts).total_seconds() / 86400
        import math
        return math.exp(-age_days / decay_days)
    except Exception:
        return 1.0   # Default: full weight if timestamp missing/invalid


# ── Public API ─────────────────────────────────────────────────────────────────

def record_feedback(
    user_id: str,
    outfit: dict[str, dict],
    liked: bool,
):
    """Record user feedback (like/dislike) for an outfit.

    Stores both v1 counters (backward compat) and v2 fingerprints.

    Args:
        user_id: User's unique ID.
        outfit:  The outfit that was liked/disliked.
        liked:   True = accepted, False = rejected.
    """
    data   = _load_feedback(user_id)
    items  = list(outfit.values())
    target = "liked" if liked else "disliked"

    # ── v1: style / color frequency counters ──
    for item in items:
        style = item.get("style", "Casual")
        data[f"{target}_styles"][style] = \
            data[f"{target}_styles"].get(style, 0) + 1

        color = item.get("color", "").strip()
        if color:
            data[f"{target}_colors"][color] = \
                data[f"{target}_colors"].get(color, 0) + 1

    # ── v2: outfit fingerprint ──
    fp = _outfit_fingerprint(outfit)
    key = f"{target}_fingerprints"
    data[key].append(fp)
    # Keep only the most recent MAX_FINGERPRINTS
    data[key] = data[key][-MAX_FINGERPRINTS:]

    data[f"total_{target}s"] = data.get(f"total_{target}s", 0) + 1
    _save_feedback(user_id, data)


def feedback_score(
    outfit: dict[str, dict],
    user_id: str | None = None,
) -> float:
    """Score an outfit based on learned user feedback.

    v2 algorithm:
    1. Build the outfit's fingerprint.
    2. For each liked fingerprint, compute similarity × recency_weight.
    3. For each disliked fingerprint, compute similarity × recency_weight.
    4. net = weighted_liked_sim - weighted_disliked_sim
    5. Scale to ±15.

    Returns:
        Float in [-15.0, +15.0].
        Positive → historically liked similar outfits.
        Negative → historically disliked similar outfits.
        0.0     → not enough data.
    """
    if not user_id:
        return 0.0

    data  = _load_feedback(user_id)
    total = data.get("total_likes", 0) + data.get("total_dislikes", 0)

    if total < 2:
        return 0.0

    fp = _outfit_fingerprint(outfit)

    liked_fps    = data.get("liked_fingerprints", [])
    disliked_fps = data.get("disliked_fingerprints", [])

    def _weighted_max_sim(fingerprints: list[dict]) -> float:
        """Weighted max similarity: highest recency-weighted match."""
        if not fingerprints:
            return 0.0
        best = 0.0
        for stored_fp in fingerprints:
            sim     = _fingerprint_similarity(fp, stored_fp)
            weight  = _recency_weight(stored_fp.get("timestamp", ""))
            best    = max(best, sim * weight)
        return best

    liked_sim    = _weighted_max_sim(liked_fps)
    disliked_sim = _weighted_max_sim(disliked_fps)

    # Net signal: positive if more like liked outfits, negative otherwise
    net = liked_sim - disliked_sim

    # Scale to ±15
    return max(-15.0, min(15.0, net * 15.0))


def _extract_combo(outfit: dict) -> dict | None:
    """Legacy helper — kept for backward compatibility."""
    combo = {}
    for slot, item in outfit.items():
        if slot in ("Tops", "Bottoms", "Dresses", "Shoes"):
            combo[slot] = {
                "color": item.get("color", ""),
                "style": item.get("style", ""),
            }
    return combo if combo else None
