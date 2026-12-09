"""StyleAI — Fashion Trend Scoring (Configurable).

Loads trend definitions from trends_config.json for easy updates.
Falls back to hardcoded trends if the JSON file is missing.

Trends can be:
  - Activated/deactivated via the "active" flag
  - Seasonally scoped (only apply in specific seasons)
  - Updated without code changes (just edit the JSON)
"""

from __future__ import annotations

import json
import os
from app.ai.recommendation.color_harmony import get_family

# Load trends from JSON config
_CONFIG_PATH = os.path.join(os.path.dirname(__file__), "trends_config.json")
_trends_config = None


def _load_config() -> dict:
    """Load trends config, with caching."""
    global _trends_config
    if _trends_config is None:
        if os.path.exists(_CONFIG_PATH):
            with open(_CONFIG_PATH, "r") as f:
                _trends_config = json.load(f)
        else:
            _trends_config = {"max_bonus": 10.0, "trends": []}
    return _trends_config


def reload_trends():
    """Force reload trends from JSON (call after editing the file)."""
    global _trends_config
    _trends_config = None
    _load_config()


# ──────────────────────────────────────────────────
# Hardcoded color sets (used by JSON-defined trends)
# ──────────────────────────────────────────────────

QUIET_LUXURY_COLORS = {
    "Cream", "Off White", "Ivory", "Beige", "Camel", "Tan",
    "Light Brown", "Khaki", "Light Grey", "Grey", "Navy Blue",
    "Charcoal", "Black", "White",
}

EARTH_TONE_COLORS = {
    "Brown", "Dark Brown", "Light Brown", "Tan", "Camel", "Beige",
    "Khaki", "Olive", "Army Green", "Sage", "Forest Green",
    "Rust", "Burnt Orange", "Dark Orange", "Mustard", "Terracotta",
}

DOPAMINE_COLORS = {
    "Red", "Bright Red", "Hot Pink", "Coral", "Orange",
    "Yellow", "Royal Blue", "Purple", "Turquoise",
    "Pink", "Lavender", "Mint", "Cherry", "Crimson",
}

NEUTRAL_FAMILIES = {"Neutral", "Brown"}


def trend_score(outfit_items: list[dict], season: str | None = None) -> float:
    """Score how well an outfit aligns with current fashion trends.

    Args:
        outfit_items: List of item dicts in the outfit.
        season: Current season (for seasonal trends). Auto-detected if None.

    Returns:
        Bonus score (0.0 - 10.0).
    """
    if not outfit_items:
        return 0.0

    config = _load_config()
    max_bonus = config.get("max_bonus", 10.0)

    colors = [item.get("color", "") for item in outfit_items]
    families = [get_family(c) for c in colors]
    styles = [item.get("style", "") for item in outfit_items]
    categories = [item.get("category", "") for item in outfit_items]

    bonus = 0.0

    for trend in config.get("trends", []):
        if not trend.get("active", True):
            continue

        # Check seasonal scope
        if "season" in trend and season and trend["season"] != season:
            continue

        earned = _evaluate_trend(
            trend, colors, families, styles, categories, outfit_items
        )
        bonus += earned

    return min(bonus, max_bonus)


def _evaluate_trend(
    trend: dict,
    colors: list[str],
    families: list[str],
    styles: list[str],
    categories: list[str],
    items: list[dict],
) -> float:
    """Evaluate a single trend definition against an outfit."""
    trend_type = trend.get("type", "")
    bonus = trend.get("bonus", 0.0)

    # ── Type: Monochrome ──
    if trend_type == "monochrome":
        if len(colors) < 2:
            return 0.0
        unique_non_neutral = {f for f in families if f != "Neutral"}
        if len(unique_non_neutral) == 0:
            # All neutrals (Black + White + Grey etc.) — tonal look, partial credit
            return bonus * 0.75
        if len(unique_non_neutral) == 1:
            # One color family + any neutrals — true monochrome (e.g. Navy + Black)
            return bonus
        return 0.0

    # ── Type: One bold color on neutral base ──
    if trend_type == "one_bold_on_neutral":
        bold_count = sum(1 for c in colors if c in DOPAMINE_COLORS)
        neutral_count = sum(1 for f in families if f in NEUTRAL_FAMILIES)
        if bold_count == 1 and neutral_count == len(colors) - 1:
            return bonus
        return 0.0

    # ── Requires jacket ──
    if trend.get("requires_jacket") and "Jackets" not in categories:
        return 0.0

    # ── Requires specific style ──
    if "style" in trend:
        if not all(s == trend["style"] for s in styles
                   if s):  # Ignore empty styles
            return 0.0

    # ── Required colors (all must be present) ──
    if "required_colors" in trend:
        req = trend["required_colors"]
        found = all(
            any(rc.lower() in c.lower() for c in colors)
            for rc in req
        )
        if not found:
            return 0.0

        # Check denim requirement — detect by subcategory or name, not colour
        if trend.get("requires_denim"):
            has_denim = any(
                "denim" in (item.get("subcategory", "") or "").lower()
                or "denim" in (item.get("name", "") or "").lower()
                or "denim" in (item.get("color", "") or "").lower()
                for item in items
            )
            if not has_denim:
                return 0.0

        return bonus

    # ── Color matching trends (with min/max) ──
    if "colors" in trend:
        trend_colors = trend["colors"]
        match_count = sum(
            1 for c in colors
            if any(tc.lower() in c.lower() for tc in trend_colors)
        )

        min_match = trend.get("min_matching", 1)
        max_match = trend.get("max_matching", len(colors))

        if min_match <= match_count <= max_match:
            # Quiet luxury: check accessory count only
            if "Quiet" in trend.get("name", ""):
                acc_count = sum(
                    1 for cat in categories
                    if cat not in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets")
                )
                if acc_count <= trend.get("max_accessories", 99):
                    return bonus
                return 0.0
            return bonus

    # ── Jacket-only trends ──
    if trend.get("requires_jacket") and "Jackets" in categories:
        return bonus

    return 0.0
