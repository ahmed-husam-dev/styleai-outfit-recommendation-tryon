"""StyleAI — Color Harmony Rules for Outfit Recommendations.

Scores color compatibility using actual RGB values converted to HSL,
applying real color wheel theory:
  - Neutral colors (low saturation / near black or white) match everything
  - Monochromatic (same hue family) always works
  - Analogous colors (neighbors on wheel) are harmonious
  - Complementary colors (opposite on wheel) create bold contrast
  - Triadic colors (120° apart) work well together
  - Clashing combos (e.g. two different loud saturated hues nearby) score low

Falls back to name-based scoring when RGB is not available.
"""

from __future__ import annotations
import colorsys


# ──────────────────────────────────────────────────
# RGB → HSL conversion
# ──────────────────────────────────────────────────

def _rgb_to_hsl(r: int, g: int, b: int) -> tuple[float, float, float]:
    """Convert RGB (0-255) to HSL (hue 0-360, sat 0-100, lightness 0-100)."""
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    return h * 360, s * 100, l * 100


def _hue_diff(h1: float, h2: float) -> float:
    """Smallest angle between two hues on the color wheel (0-180)."""
    diff = abs(h1 - h2) % 360
    return min(diff, 360 - diff)


# ──────────────────────────────────────────────────
# RGB-based harmony scoring
# ──────────────────────────────────────────────────

def color_harmony_score_rgb(
    rgb_a: list[int] | tuple[int, int, int],
    rgb_b: list[int] | tuple[int, int, int],
) -> float:
    """Score how well two colors go together using RGB values (0.0 - 1.0).

    Uses HSL color space and color wheel relationships:
        1.00 — One or both are neutral (low sat, near black/white/grey)
        0.95 — Monochromatic (same hue family, < 15°)
        0.85 — Complementary (opposite on wheel, ~180°)
        0.82 — Triadic (~120° apart)
        0.80 — Analogous (close neighbors, < 45°)
        0.76 — Split-complementary (150-165°)
        0.72 — Tetradic / square (85-100°)
        0.55 — Unrelated colors (no clear harmony)
        0.25 — Clashing (two vivid saturated colors in awkward range)
    """
    h_a, s_a, l_a = _rgb_to_hsl(*rgb_a)
    h_b, s_b, l_b = _rgb_to_hsl(*rgb_b)

    # Neutral detection — low saturation OR near black/white/grey
    def _is_neutral(s: float, l: float) -> bool:
        return s < 20 or l < 12 or l > 88

    if _is_neutral(s_a, l_a) or _is_neutral(s_b, l_b):
        return 1.0

    diff = _hue_diff(h_a, h_b)

    # Both colors are vivid — penalise clashing saturated pairs more strongly
    both_vivid = s_a > 50 and s_b > 50

    if diff < 15:
        return 0.95   # Monochromatic
    if diff < 45:
        return 0.80   # Analogous
    if 45 <= diff < 60:
        # Wider analogous — still OK but less harmonious
        return 0.70
    if 60 <= diff <= 85:
        # Near-triadic / split — decent
        return 0.74
    if 85 < diff <= 100:
        # Tetradic / square — works if toned correctly
        return 0.70 if not both_vivid else 0.45
    if 100 < diff <= 125:
        # Approaches triadic from the other side
        return 0.78
    if 125 < diff <= 140:
        # Awkward middle zone — usually clashes
        return 0.25 if both_vivid else 0.50
    if 140 < diff <= 165:
        # Split-complementary
        return 0.76
    if 165 < diff <= 195:
        # True complementary (~180°) — bold but works
        return 0.85 if not both_vivid else 0.60
    # > 195° wraps back — treat symmetrically (handled by _hue_diff clamping to 180)
    return 0.55   # Fallback — no clear relationship


# ──────────────────────────────────────────────────
# Name-based fallback (kept for backward compatibility)
# ──────────────────────────────────────────────────

COLOR_TO_FAMILY = {
    "Black": "Neutral", "Charcoal": "Neutral", "Dark Grey": "Neutral",
    "Grey": "Neutral", "Light Grey": "Neutral", "White": "Neutral",
    "Off White": "Neutral", "Ivory": "Neutral", "Cream": "Neutral",
    "Silver": "Neutral",
    "Dark Brown": "Brown", "Brown": "Brown", "Light Brown": "Brown",
    "Tan": "Brown", "Camel": "Brown", "Beige": "Brown",
    "Khaki": "Brown", "Bronze": "Brown", "Copper": "Brown",
    "Navy Blue": "Blue", "Dark Navy": "Blue", "Dark Blue": "Blue", "Blue": "Blue",
    "Royal Blue": "Blue", "Sky Blue": "Blue", "Light Blue": "Blue",
    "Baby Blue": "Blue", "Denim Blue": "Blue", "Dark Denim": "Blue", "Slate Blue": "Blue",
    "Teal": "Blue", "Turquoise": "Blue",
    "Dark Red": "Red", "Red": "Red", "Bright Red": "Red",
    "Burgundy": "Red", "Maroon": "Red", "Wine": "Red",
    "Coral": "Red", "Rust": "Red",
    "Pink": "Pink", "Light Pink": "Pink", "Hot Pink": "Pink",
    "Rose": "Pink", "Blush": "Pink", "Peach": "Pink",
    "Salmon": "Pink", "Rose Gold": "Pink",
    "Orange": "Orange", "Dark Orange": "Orange",
    "Light Orange": "Orange", "Burnt Orange": "Orange",
    "Yellow": "Yellow", "Gold": "Yellow",
    "Mustard": "Yellow", "Light Yellow": "Yellow",
    "Dark Green": "Green", "Green": "Green", "Light Green": "Green",
    "Olive": "Green", "Army Green": "Green", "Sage": "Green",
    "Mint": "Green", "Forest Green": "Green",
    "Purple": "Purple", "Dark Purple": "Purple", "Lavender": "Purple",
    "Lilac": "Purple", "Mauve": "Purple", "Plum": "Purple",
}

COMPLEMENTARY = {
    frozenset({"Blue", "Orange"}),
    frozenset({"Red", "Green"}),
    frozenset({"Yellow", "Purple"}),
    frozenset({"Pink", "Green"}),
    frozenset({"Navy Blue", "Orange"}),
    frozenset({"Teal", "Coral"}),
    frozenset({"Blue", "Rust"}),
}
ANALOGOUS = {
    frozenset({"Orange", "Yellow"}),
    frozenset({"Yellow", "Green"}),
    frozenset({"Green", "Blue"}),
    frozenset({"Blue", "Purple"}),
    frozenset({"Purple", "Red"}),
    frozenset({"Purple", "Pink"}),
    frozenset({"Brown", "Orange"}),
    frozenset({"Brown", "Red"}),
    frozenset({"Brown", "Yellow"}),
    frozenset({"Brown", "Green"}),
    frozenset({"Green", "Teal"}),
    frozenset({"Blue", "Teal"}),
    frozenset({"Red", "Burgundy"}),
    frozenset({"Pink", "Red"}),
    frozenset({"Orange", "Rust"}),
}
CLASHING = {
    frozenset({"Red", "Orange"}),       # Too close — looks accidental
    frozenset({"Red", "Pink"}),         # Too close — looks accidental
    frozenset({"Orange", "Pink"}),      # Jarring combination
    frozenset({"Yellow", "Orange"}),    # Too similar, no contrast
    frozenset({"Purple", "Green"}),     # Unpleasant contrast
    frozenset({"Red", "Purple"}),       # Clash unless very muted
}


def get_family(color_name: str) -> str:
    """Return the color family for a named color (e.g. 'Navy Blue' → 'Blue')."""
    return COLOR_TO_FAMILY.get(color_name, "Neutral")


def color_harmony_score(color_a: str, color_b: str) -> float:
    """Fallback: score two colors by name (used when RGB is unavailable)."""
    family_a = COLOR_TO_FAMILY.get(color_a, "Neutral")
    family_b = COLOR_TO_FAMILY.get(color_b, "Neutral")

    if family_a == "Neutral" or family_b == "Neutral":
        return 1.0
    if family_a == family_b:
        return 0.95

    pair = frozenset({family_a, family_b})

    # Check clashing FIRST (some pairs are in both analogous and clashing)
    if pair in CLASHING:
        return 0.25

    if family_a == "Brown" or family_b == "Brown":
        return 0.88 if pair in ANALOGOUS else 0.70

    if pair in COMPLEMENTARY:
        return 0.85
    if pair in ANALOGOUS:
        return 0.78

    return 0.50


# ──────────────────────────────────────────────────
# Outfit-level scoring
# ──────────────────────────────────────────────────

def outfit_color_score_rgb(rgb_list: list[list[int] | tuple[int, int, int]]) -> float:
    """Score overall color harmony for an outfit using RGB values."""
    if len(rgb_list) < 2:
        return 1.0
    total, pairs = 0.0, 0
    for i in range(len(rgb_list)):
        for j in range(i + 1, len(rgb_list)):
            total += color_harmony_score_rgb(rgb_list[i], rgb_list[j])
            pairs += 1
    return total / pairs if pairs > 0 else 1.0


def outfit_color_score(colors: list[str]) -> float:
    """Fallback: score outfit color harmony using color names."""
    if len(colors) < 2:
        return 1.0
    total, pairs = 0.0, 0
    for i in range(len(colors)):
        for j in range(i + 1, len(colors)):
            total += color_harmony_score(colors[i], colors[j])
            pairs += 1
    return total / pairs if pairs > 0 else 1.0
