"""StyleAI — Seasonal Awareness Scoring.

Adjusts outfit scores based on:
1. Current season (Spring, Summer, Autumn, Winter)
2. Seasonal color palettes
3. Layering recommendations

Season is derived from the date or can be passed explicitly.
"""

from __future__ import annotations

from datetime import date, datetime

# ──────────────────────────────────────────────────
# Season definitions (Northern Hemisphere)
# ──────────────────────────────────────────────────

def get_season(d: date | None = None) -> str:
    """Determine season from date. Defaults to today."""
    if d is None:
        d = date.today()
    month = d.month
    if month in (3, 4, 5):
        return "Spring"
    elif month in (6, 7, 8):
        return "Summer"
    elif month in (9, 10, 11):
        return "Autumn"
    else:
        return "Winter"


# ──────────────────────────────────────────────────
# Seasonal color palettes (boost these)
# ──────────────────────────────────────────────────

SEASON_COLORS = {
    "Spring": {
        "boost": ["White", "Cream", "Pastel", "Light Blue", "Light Pink",
                   "Lavender", "Mint", "Peach", "Coral", "Yellow"],
        "penalize": ["Dark Brown", "Charcoal", "Burgundy"],
    },
    "Summer": {
        "boost": ["White", "Cream", "Light Blue", "Turquoise", "Coral",
                   "Yellow", "Orange", "Lime", "Beige", "Khaki"],
        "penalize": ["Black", "Dark Grey", "Dark Brown", "Burgundy", "Maroon"],
    },
    "Autumn": {
        "boost": ["Brown", "Rust", "Olive", "Burgundy", "Mustard", "Orange",
                   "Camel", "Beige", "Forest Green", "Maroon", "Gold"],
        "penalize": ["Pastel", "Light Pink", "Lime", "Turquoise"],
    },
    "Winter": {
        "boost": ["Black", "Navy", "Charcoal", "Dark Grey", "Burgundy",
                   "White", "Cream", "Red", "Emerald", "Dark Green"],
        "penalize": ["Yellow", "Orange", "Lime", "Coral", "Turquoise"],
    },
}

# ──────────────────────────────────────────────────
# Seasonal layering rules
# ──────────────────────────────────────────────────

SEASON_LAYERING = {
    "Spring": {"jacket_boost": 0.5,  "no_jacket_penalty": 0.0},
    # Summer jacket penalties are jacket-type-aware (see _summer_jacket_penalty)
    "Summer": {"jacket_boost": None, "no_jacket_penalty": 0.0},
    "Autumn": {"jacket_boost": 1.5,  "no_jacket_penalty": -0.5},
    "Winter": {"jacket_boost": 2.0,  "no_jacket_penalty": -1.0},
}

# Heavy/structured jacket keywords — wrong for summer
_HEAVY_JACKET_KEYWORDS = (
    "leather", "wool", "trench", "parka", "overcoat", "peacoat",
    "coat", "quilted", "down jacket", "puffer",
)
# Light/unstructured jacket keywords — acceptable in summer evenings
_LIGHT_JACKET_KEYWORDS = (
    "linen", "blazer", "light", "cotton", "cardigan", "kimono",
    "denim jacket", "shirt jacket", "overshirt",
)
# Sporty/technical jackets — minor penalty in summer (may be worn to gym etc.)
_SPORTY_JACKET_KEYWORDS = (
    "windbreaker", "track", "bomber", "zip", "hoodie", "athletic",
)


def _summer_jacket_penalty(jacket: dict) -> float:
    """Return the summer score adjustment for a specific jacket item.

    Heavy/structured jackets  → -1.5  (always wrong in summer heat)
    Light/linen jackets       → -0.3  (unusual but acceptable)
    Sporty/technical jackets  → -0.5  (gym context is fine, street less so)
    Unknown type              → -0.8  (default penalty)
    """
    sub  = (jacket.get("subcategory", "") or "").lower()
    name = (jacket.get("name",        "") or "").lower()
    text = sub + " " + name

    if any(kw in text for kw in _HEAVY_JACKET_KEYWORDS):
        return -1.5
    if any(kw in text for kw in _LIGHT_JACKET_KEYWORDS):
        return -0.3
    if any(kw in text for kw in _SPORTY_JACKET_KEYWORDS):
        return -0.5
    return -0.8  # Unknown jacket type — moderate penalty


def seasonal_score(
    outfit: dict[str, dict],
    season: str | None = None,
    current_date: date | None = None,
) -> float:
    """Score outfit based on seasonal appropriateness.

    Args:
        outfit: Dict of slot -> item dict.
        season: Explicit season override ("Spring", "Summer", "Autumn", "Winter").
        current_date: Date to derive season from. Defaults to today.

    Returns:
        Score adjustment (-5.0 to +5.0).
    """
    if season is None:
        season = get_season(current_date)

    if season not in SEASON_COLORS:
        return 0.0

    score = 0.0

    # 1. Color appropriateness
    color_rules = SEASON_COLORS[season]
    for item in outfit.values():
        color = item.get("color", "")
        if any(bc.lower() in color.lower() for bc in color_rules["boost"]):
            score += 0.4
        if any(pc.lower() in color.lower() for pc in color_rules["penalize"]):
            score -= 0.3

    # 2. Layering appropriateness
    layer_rules = SEASON_LAYERING.get(season, {})
    has_jacket = "Jackets" in outfit
    if has_jacket:
        jacket_boost = layer_rules.get("jacket_boost")
        if jacket_boost is None:
            # Summer: penalty depends on jacket type, not a flat value
            score += _summer_jacket_penalty(outfit["Jackets"])
        else:
            score += jacket_boost
    else:
        score += layer_rules.get("no_jacket_penalty", 0.0)

    return max(-5.0, min(5.0, score))
