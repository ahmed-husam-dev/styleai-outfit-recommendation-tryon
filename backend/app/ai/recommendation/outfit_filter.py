"""StyleAI — Outfit Pre-Filter.

Rejects obviously bad outfit combinations BEFORE scoring to
improve speed and quality. This runs after outfit generation
but before the expensive ML + rule scoring.

Design principle: only hard-reject combinations that are ALWAYS wrong
regardless of context — things like a leather jacket with swim shorts.
Style mix and pattern density are handled by SCORING (continuous penalty),
not by filtering (binary reject). AI-assigned style/texture tags are not
reliable enough to warrant hard filtering.

Hard filters (binary reject):
1. Jacket incompatibility  — leather/formal jacket + shorts
2. Color clash             — known clashing color family pairs
3. Excess accessories      — more than 4 accessories is cluttered
"""

from __future__ import annotations
from app.ai.recommendation.color_harmony import COLOR_TO_FAMILY
from app.ai.recommendation.scoring import effective_style

# ── Known bad color family combos (family-level matching, not exact names) ──
# Only combos that are ALWAYS bad regardless of shades.
BAD_COLOR_FAMILY_COMBOS = {
    frozenset({"Red", "Pink"}),       # Too close — looks accidental
    frozenset({"Red", "Orange"}),     # Too close — looks accidental
    frozenset({"Purple", "Orange"}),  # Clashing — almost never works
}

MAX_ACCESSORIES = 4

# Jacket subcategories/keywords considered formal (blazer, suit, tuxedo…)
_FORMAL_JACKET_KEYWORDS = ("blazer", "suit", "sport coat", "sports coat", "tuxedo")

# Jacket keywords considered heavy/structured (not suitable with shorts)
_HEAVY_JACKET_KEYWORDS = ("leather", "wool", "trench", "parka", "overcoat", "coat", "bomber")

# Bottom subcategory/name keywords that indicate shorts
_SHORTS_KEYWORDS = ("short", "swim", "board short", "athletic short", "cargo short", "denim short")

# ── Sporty shorts + warm top compatibility ─────────────────────────────────────
# Tops that are warm / long-sleeve — always wrong with sporty (athletic) shorts
_WARM_LONG_SLEEVE_TOPS = {"Sweater", "Hoodie", "Turtleneck"}


def filter_outfits(outfits: list[dict]) -> list[dict]:
    """Filter out obviously bad outfit combinations.

    Only rejects combinations that are always wrong regardless of context.
    Style mix and pattern density are handled by scoring, not filtering.
    """
    filtered = []
    reasons: dict[str, int] = {}
    for outfit in outfits:
        result = _passes_all_checks(outfit)
        if result is True:
            filtered.append(outfit)
        else:
            reasons[result] = reasons.get(result, 0) + 1

    if reasons:
        print(f"[FILTER] rejected {sum(reasons.values())}/{len(outfits)} outfits: {reasons}")
    return filtered


def _passes_all_checks(outfit: dict):
    """Run all filter checks. Returns True or the name of the failing check."""
    if not _check_jacket_bottom_compatibility(outfit):
        return "jacket_bottom"
    if not _check_blazer_compatibility(outfit):
        return "blazer_style"
    if not _check_sporty_formal_clash(outfit):
        return "sporty_formal"
    if not _check_shoe_formality_match(outfit):
        return "shoe_formality"
    if not _check_sporty_shorts_top(outfit):
        return "sporty_shorts_top"
    if not _check_sporty_bottom_top_match(outfit):
        return "sporty_bottom_top"
    if not _check_color_clash(list(outfit.values())):
        return "color_clash"
    if not _check_accessory_count(outfit):
        return "accessory_count"
    return True


def _check_jacket_bottom_compatibility(outfit: dict) -> bool:
    """Reject mismatched jacket + bottom combinations.

    Rules:
    1. Formal jacket (blazer/suit) + any shorts → reject
    2. Heavy/leather jacket + detected shorts   → reject
    """
    jacket = outfit.get("Jackets")
    bottom = outfit.get("Bottoms")

    if not jacket or not bottom:
        return True  # No jacket or no bottom — nothing to check

    bottom_sub   = (bottom.get("subcategory", "") or "").lower()
    bottom_name  = (bottom.get("name", "")        or "").lower()

    is_shorts = any(kw in bottom_sub or kw in bottom_name for kw in _SHORTS_KEYWORDS)

    if not is_shorts:
        return True  # Full-length bottom — no restriction needed

    jacket_sub   = (jacket.get("subcategory", "") or "").lower()
    jacket_name  = (jacket.get("name", "")        or "").lower()
    jacket_style = (jacket.get("style", "Casual") or "Casual")

    is_formal_jacket = (
        jacket_style == "Formal"
        or any(kw in jacket_sub  for kw in _FORMAL_JACKET_KEYWORDS)
        or any(kw in jacket_name for kw in _FORMAL_JACKET_KEYWORDS)
    )

    is_heavy_jacket = (
        is_formal_jacket
        or any(kw in jacket_sub  for kw in _HEAVY_JACKET_KEYWORDS)
        or any(kw in jacket_name for kw in _HEAVY_JACKET_KEYWORDS)
    )

    # Formal or heavy jacket + shorts → always reject
    if is_formal_jacket or is_heavy_jacket:
        return False

    return True


def _check_blazer_compatibility(outfit: dict) -> bool:
    """Reject outfits where a formal blazer is paired with any non-formal item.

    A formal blazer (Blazer, Suit Jacket, Tuxedo, Sport Coat) belongs
    exclusively in fully-formal outfits — every core item (Tops, Bottoms,
    Dresses, Shoes) must also be Formal.

    Allowed:  Blazer + Dress Shirt (Formal) + Trousers (Formal) + Oxfords (Formal)  ✓
    Rejected: Blazer + T-Shirt    (Casual)  + Jeans (Casual)    + Sneakers (Casual) ✗
    Rejected: Blazer + Dress Shirt (Formal) + Jeans (Casual)    + Oxfords (Formal)  ✗
    Rejected: Blazer + T-Shirt    (Casual)  + Trousers (Formal) + Oxfords (Formal)  ✗

    Smart-casual outfits (intentional mix of Formal + Casual items) are valid
    looks but must never include a blazer — the blazer makes the non-formal
    items look like a mistake rather than a deliberate contrast.
    """
    jacket = outfit.get("Jackets")
    if not jacket:
        return True

    jacket_sub  = (jacket.get("subcategory", "") or "").lower()
    jacket_name = (jacket.get("name", "")        or "").lower()

    is_formal_blazer = (
        effective_style(jacket) == "Formal"
        or any(kw in jacket_sub or kw in jacket_name for kw in _FORMAL_JACKET_KEYWORDS)
    )
    if not is_formal_blazer:
        return True  # Not a formal blazer — rule does not apply

    # Every core item must be Formal; a single non-formal item → reject
    for slot, item in outfit.items():
        if slot not in ("Tops", "Bottoms", "Dresses", "Shoes"):
            continue
        if effective_style(item) != "Formal":
            return False

    return True


def _check_sporty_shorts_top(outfit: dict) -> bool:
    """Reject any shorts paired with warm/long-sleeve tops.

    Shorts (of any style) are warm-weather items. Pairing them with
    sweaters, hoodies, or turtlenecks is always a weather/style mismatch —
    warm top + bare legs never works as a coherent outfit.

    Light tops (T-Shirt, Sports Top, Tank Top, Shirt, Polo) are fine with
    shorts and are NOT blocked here.
    """
    bottom = outfit.get("Bottoms")
    top    = outfit.get("Tops")

    if not bottom or not top:
        return True

    # Only applies when the bottom is shorts (by subcategory or name)
    bottom_sub  = (bottom.get("subcategory", "") or "").lower()
    bottom_name = (bottom.get("name", "")        or "").lower()
    is_shorts   = "short" in bottom_sub or "short" in bottom_name
    if not is_shorts:
        return True

    # Any shorts + warm long-sleeve top → always wrong
    top_sub = top.get("subcategory", "") or ""
    if top_sub in _WARM_LONG_SLEEVE_TOPS:
        return False

    return True


def _check_sporty_formal_clash(outfit: dict) -> bool:
    """Reject outfits that mix Sporty and Formal items.

    Sporty items are only compatible with: Sporty, Casual, Streetwear, Minimalist.
    A single Formal item (Blazer, Dress Shoes, Trousers, Formal Dress…) paired
    with any Sporty item is always wrong — regardless of color or context.
    Accessories are excluded from this check.
    """
    styles = [
        effective_style(item)
        for slot, item in outfit.items()
        if slot != "Accessories"
    ]

    has_sporty = "Sporty" in styles
    has_formal = "Formal" in styles

    if has_sporty and has_formal:
        return False

    return True


def _check_shoe_formality_match(outfit: dict) -> bool:
    """Reject formal shoes paired with a predominantly casual or sporty outfit.

    A shoe tagged as Formal (Oxford, Derby, Dress Shoes, etc.) only belongs in
    an outfit where the clothing itself is at least half Formal.

    Examples:
      T-Shirt (Casual) + Jeans (Casual) + Oxford shoes   → REJECTED  (0/2 formal)
      Dress Shirt (Formal) + Jeans (Casual) + Oxford shoes→ ALLOWED   (1/2 formal, smart-casual)
      Blazer (Formal) + Trousers (Formal) + Oxford shoes  → ALLOWED   (2/2 formal)

    The reverse (casual shoes with a suit) is penalised by scoring, not filtered,
    because smart-casual sneakers-with-suit is a recognised contemporary look.
    """
    shoes = outfit.get("Shoes")
    if not shoes:
        return True  # No shoes — nothing to check

    # Only applies to shoes the AI tagged as Formal
    if effective_style(shoes) != "Formal":
        return True

    # Count Formal items among core clothing (exclude shoes themselves)
    clothing_styles = [
        effective_style(item)
        for slot, item in outfit.items()
        if slot in ("Tops", "Bottoms", "Dresses", "Jackets")
    ]

    if not clothing_styles:
        return True  # No clothing info — allow by default

    formal_count = sum(1 for s in clothing_styles if s == "Formal")

    # Reject if fewer than half the clothing items are Formal
    if formal_count < len(clothing_styles) / 2:
        return False

    return True


def _check_sporty_bottom_top_match(outfit: dict) -> bool:
    """Reject outfits where a Sporty bottom is paired with an incompatible top.

    Allowed top styles with a Sporty bottom:
      Sporty      — perfect match (full score)
      Casual      — athleisure crossover, allowed but scored lower
      Streetwear  — close overlap, allowed but scored lower
      Minimalist  — clean athletic look, allowed but scored lower

    Rejected top styles (always wrong — hard filter):
      Formal      — already caught by _check_sporty_formal_clash, belt-and-braces
      Bohemian    — completely different aesthetic, never works

    Examples:
      Joggers (Sporty)  + Sports Top (Sporty)    → ALLOWED   (perfect)
      Joggers (Sporty)  + Plain T-Shirt (Casual) → ALLOWED   (scored lower)
      Joggers (Sporty)  + Hoodie (Casual)        → ALLOWED   (scored lower)
      Joggers (Sporty)  + Dress Shirt (Formal)   → REJECTED
      Joggers (Sporty)  + Sundress (Bohemian)    → REJECTED
      Chinos  (Casual)  + Plain T-Shirt (Casual) → ALLOWED   (bottom not Sporty)
    """
    bottom = outfit.get("Bottoms")
    top    = outfit.get("Tops")

    if not bottom or not top:
        return True  # Nothing to check

    if effective_style(bottom) != "Sporty":
        return True  # Bottom is not Sporty — rule does not apply

    # Bottom IS Sporty: only reject truly incompatible top styles
    _REJECTED_WITH_SPORTY_BOTTOM = {"Formal", "Bohemian"}
    return effective_style(top) not in _REJECTED_WITH_SPORTY_BOTTOM


def _check_color_clash(items: list[dict]) -> bool:
    """Reject known bad color combinations in core items.

    Uses color family mapping so "Navy Blue" → "Blue" and "Dark Brown" → "Brown"
    are matched correctly. Neutral colors are excluded — they pair with anything.
    """
    core_families = []
    for item in items:
        cat = item.get("category", "")
        if cat in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets"):
            color = item.get("color", "").strip()
            if not color:
                continue
            family = COLOR_TO_FAMILY.get(color, "Neutral")
            if family != "Neutral":
                core_families.append(family)

    for i in range(len(core_families)):
        for j in range(i + 1, len(core_families)):
            pair = frozenset({core_families[i], core_families[j]})
            if pair in BAD_COLOR_FAMILY_COMBOS:
                return False

    return True


def _check_accessory_count(outfit: dict) -> bool:
    """Reject outfits with too many accessories (cluttered look)."""
    accessory_slots = {"Watch", "Bag", "Belt", "Necklace", "Ring",
                       "Sunglasses", "Hat", "Bracelet", "Scarf", "Earrings"}
    count = sum(1 for slot in outfit if slot in accessory_slots)
    return count <= MAX_ACCESSORIES
