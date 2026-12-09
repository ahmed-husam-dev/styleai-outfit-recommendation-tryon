"""StyleAI — Body Profile Scoring.

Applies small score adjustments based on:
  - Body shape (Hourglass, Pear, Apple, Rectangle, Inverted Triangle)
  - Skin tone (Fair, Light, Medium, Olive, Tan, Dark, Deep)
  - Height category (Short, Average, Tall)

These adjustments NEVER reject outfits — only boost or penalize slightly
(max ±5 points) to help rank outfits that flatter the user's body.

Based on fashion styling guidelines from:
  - Stacy London & Clinton Kelly's body shape rules
  - Color theory for skin tone matching
  - Proportion-based styling (vertical lines, monochrome for height)
"""

from __future__ import annotations

# ──────────────────────────────────────────────────
# Body shape → item attribute boosts
# ──────────────────────────────────────────────────

# For each body shape, define what categories + styles get boosted/penalized
BODY_SHAPE_RULES = {
    "Hourglass": {
        "boost": [
            {"category": "Tops", "style": "Formal", "reason": "Fitted tops define waist"},
            {"category": "Dresses", "reason": "Wrap and fitted dresses flatter"},
            {"category": "Bottoms", "style": "Formal", "reason": "High-waist trousers"},
        ],
        "penalize": [],
    },
    "Pear": {
        "boost": [
            {"category": "Tops", "color_family": "bright", "reason": "Draw attention up"},
            {"category": "Jackets", "reason": "Structured jackets balance shoulders"},
        ],
        "penalize": [
            {"category": "Bottoms", "color_family": "bright", "reason": "Avoid emphasizing hips"},
        ],
    },
    "Apple": {
        "boost": [
            {"category": "Tops", "style": "Casual", "reason": "Relaxed fit for comfort"},
            {"category": "Jackets", "reason": "Structured outerwear defines shape"},
            {"category": "Bottoms", "color": "dark", "reason": "Dark bottoms are slimming"},
        ],
        "penalize": [],
    },
    "Rectangle": {
        "boost": [
            {"category": "Dresses", "reason": "Belted dresses create curves"},
            {"category": "Jackets", "reason": "Layering adds dimension"},
        ],
        "penalize": [],
    },
    "Inverted Triangle": {
        "boost": [
            {"category": "Bottoms", "color_family": "bright", "reason": "Balance wide shoulders"},
            {"category": "Bottoms", "style": "Casual", "reason": "Wider-leg pants balance top"},
        ],
        "penalize": [],
    },
}

# ──────────────────────────────────────────────────
# Skin tone → color recommendations
# ──────────────────────────────────────────────────

# Colors that complement each skin tone (boost these)
SKIN_TONE_BOOST = {
    "Fair": ["Navy", "Blue", "Emerald", "Green", "Burgundy", "Red", "Purple"],
    "Light": ["Blue", "Teal", "Green", "Burgundy", "Mauve", "Pink"],
    "Medium": ["White", "Cream", "Beige", "Olive", "Rust", "Orange", "Coral"],
    "Olive": ["White", "Cream", "Orange", "Coral", "Purple", "Red", "Burgundy"],
    "Tan": ["White", "Cream", "Yellow", "Gold", "Orange", "Turquoise", "Teal"],
    "Dark": ["White", "Cream", "Yellow", "Gold", "Red", "Orange", "Bright"],
    "Deep": ["White", "Ivory", "Yellow", "Gold", "Red", "Orange", "Cobalt", "Silver"],
}

# Colors that wash out or clash with skin tone (small penalty)
SKIN_TONE_PENALIZE = {
    "Fair": ["Beige", "Yellow", "Gold", "Nude"],
    "Light": ["Beige", "Nude", "Yellow"],
    "Medium": [],
    "Olive": ["Yellow", "Gold", "Khaki"],
    "Tan": [],
    "Dark": [],
    "Deep": [],
}

# ──────────────────────────────────────────────────
# Height → style recommendations
# ──────────────────────────────────────────────────

# Height categories (user can set or we derive from measurements)
HEIGHT_RULES = {
    "Short": {
        "boost_monochrome": True,  # Same-color outfits elongate
        "boost_high_waist": True,
    },
    "Average": {
        # No strong adjustments needed
    },
    "Tall": {
        "boost_layering": True,  # Can handle more layers
    },
}


# ──────────────────────────────────────────────────
# Bright / Dark color helpers
# ──────────────────────────────────────────────────

BRIGHT_COLORS = {"White", "Yellow", "Gold", "Orange", "Red", "Pink", "Coral",
                  "Turquoise", "Lime Green", "Bright Blue", "Silver"}

DARK_COLORS = {
    "Black", "Navy", "Navy Blue", "Dark Navy", "Dark Grey", "Dark Gray",
    "Charcoal", "Dark Brown", "Burgundy", "Dark Green", "Dark Blue",
    "Maroon", "Dark Purple", "Forest Green", "Dark Red", "Midnight Blue",
    "Indigo", "Ebony", "Dark Olive", "Deep Blue", "Deep Green",
}


def _is_bright(color: str) -> bool:
    return color in BRIGHT_COLORS or any(c in color for c in ("Light", "Bright"))


def _is_dark(color: str) -> bool:
    if color in DARK_COLORS:
        return True
    cl = color.lower()
    return any(kw in cl for kw in (
        "dark", "navy", "charcoal", "burgundy", "maroon",
        "midnight", "forest", "deep", "indigo", "ebony",
    ))


def _is_monochrome(outfit: dict) -> bool:
    """Check if outfit is monochromatic (all items share one color family or are neutral).

    Uses color-family mapping so "Dark Navy" and "Navy Blue" both register as
    the same Blue family instead of splitting on the first word of the color name.
    """
    from app.ai.recommendation.color_harmony import COLOR_TO_FAMILY
    non_neutral_families: set[str] = set()
    for item in outfit.values():
        color = (item.get("color", "") or "").strip()
        if not color:
            continue
        family = COLOR_TO_FAMILY.get(color, "Neutral")
        if family != "Neutral":
            non_neutral_families.add(family)
    # 0 families = all neutral; 1 family = true monochrome — both qualify
    return len(non_neutral_families) <= 1


# ──────────────────────────────────────────────────
# Main scoring function
# ──────────────────────────────────────────────────

def body_profile_adjustment(
    outfit: dict[str, dict],
    user_profile: dict | None = None,
) -> float:
    """Calculate body profile score adjustment for an outfit.

    Args:
        outfit: Dict of slot -> item dict.
        user_profile: User profile with optional keys:
            body_shape, skin_tone, height, weight, gender.

    Returns:
        Score adjustment (-5.0 to +5.0). Added to final score.
    """
    if not user_profile:
        return 0.0

    adjustment = 0.0

    # 1. Body shape adjustment (max ±2.0)
    body_shape = user_profile.get("body_shape", "")
    if body_shape and body_shape in BODY_SHAPE_RULES:
        adjustment += _body_shape_score(outfit, body_shape)

    # 2. Skin tone adjustment (max ±1.5)
    skin_tone = user_profile.get("skin_tone", "")
    if skin_tone:
        adjustment += _skin_tone_score(outfit, skin_tone)

    # 3. Height adjustment (max ±1.5)
    height_cat = _get_height_category(user_profile)
    if height_cat:
        adjustment += _height_score(outfit, height_cat)

    # Clamp to ±5.0
    return max(-5.0, min(5.0, adjustment))


def _body_shape_score(outfit: dict, body_shape: str) -> float:
    """Score based on body shape rules."""
    rules = BODY_SHAPE_RULES.get(body_shape, {})
    score = 0.0

    for rule in rules.get("boost", []):
        for slot, item in outfit.items():
            if _item_matches_rule(item, slot, rule):
                score += 0.5

    for rule in rules.get("penalize", []):
        for slot, item in outfit.items():
            if _item_matches_rule(item, slot, rule):
                score -= 0.5

    return max(-2.0, min(2.0, score))


def _item_matches_rule(item: dict, slot: str, rule: dict) -> bool:
    """Check if an item matches a body shape rule."""
    # Category must match
    if "category" in rule:
        cat = item.get("category", slot)
        if cat != rule["category"]:
            return False

    # Style match (optional)
    if "style" in rule and item.get("style") != rule["style"]:
        return False

    # Color family match (optional)
    if "color_family" in rule:
        color = item.get("color", "")
        if rule["color_family"] == "bright" and not _is_bright(color):
            return False
        if rule["color_family"] == "dark" and not _is_dark(color):
            return False

    if "color" in rule:
        color = item.get("color", "")
        if rule["color"] == "dark" and not _is_dark(color):
            return False

    return True


def _skin_tone_score(outfit: dict, skin_tone: str) -> float:
    """Score based on skin tone color compatibility."""
    boost_colors = SKIN_TONE_BOOST.get(skin_tone, [])
    penalize_colors = SKIN_TONE_PENALIZE.get(skin_tone, [])

    score = 0.0
    for item in outfit.values():
        color = item.get("color", "")
        if any(bc.lower() in color.lower() for bc in boost_colors):
            score += 0.3
        if any(pc.lower() in color.lower() for pc in penalize_colors):
            score -= 0.3

    return max(-1.5, min(1.5, score))


def _height_score(outfit: dict, height_cat: str) -> float:
    """Score based on height category."""
    rules = HEIGHT_RULES.get(height_cat, {})
    score = 0.0

    if rules.get("boost_monochrome") and _is_monochrome(outfit):
        score += 1.0

    if rules.get("boost_layering") and "Jackets" in outfit:
        score += 0.5

    return max(-1.5, min(1.5, score))


def _get_height_category(profile: dict) -> str:
    """Determine height category from profile."""
    # If explicitly set
    if profile.get("height_category"):
        return profile["height_category"]

    height = profile.get("height")
    if not height:
        return ""

    gender = profile.get("gender", "women").lower()

    if gender in ("men", "male", "m"):
        if height < 170:
            return "Short"
        elif height > 183:
            return "Tall"
        else:
            return "Average"
    else:
        if height < 160:
            return "Short"
        elif height > 173:
            return "Tall"
        else:
            return "Average"
