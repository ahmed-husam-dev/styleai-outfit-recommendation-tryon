"""StyleAI — Outfit Combination Generator.

Generates complete outfit combinations from a user's wardrobe.

A complete outfit includes:
  Required: Top + Bottom (or Dress) + Shoes
  Optional: Jacket
  Universal (non-sporty only): Watch, Ring, Bracelet, Necklace
  Contextual (future — weather/event): Bag, Backpack, Belt, Sunglasses,
      Hat, Cap, Scarf, Gloves, Tie, Pocket Square

Accessory selection is deterministic (no randomness) so rankings stay
stable across refreshes when the wardrobe hasn't changed.

Each combination is a dict of slot -> WardrobeItem.
"""

from __future__ import annotations
from itertools import product

from app.ai.recommendation.scoring import effective_style


# Maximum outfits to generate before scoring
# Set high so large wardrobes don't get cut off before all combinations are tried
MAX_COMBINATIONS = 2000

# All accessory subtypes recognised as outfit slots
ACCESSORY_SLOTS = ["Watch", "Bag", "Backpack", "Belt", "Necklace", "Ring",
                   "Sunglasses", "Hat", "Cap", "Bracelet", "Scarf",
                   "Gloves", "Tie", "Pocket Square"]

# ── Universal accessories ────────────────────────────────────────────────────
# Always added to non-sporty outfits regardless of event or weather.
UNIVERSAL_ACCESSORY_SLOTS = {"Watch", "Ring", "Bracelet", "Necklace"}

# ── Contextual accessories (future: weather / event driven) ──────────────────
# These are NOT added during generation — they will be added later when
# event and weather context is available.
#   Bag / Backpack  → depends on event formality
#   Belt            → depends on event + bottom type
#   Scarf / Gloves  → cold weather
#   Cap / Hat       → sunny weather or sport events
#   Sunglasses      → sunny weather
#   Tie / Pocket Square → formal events only
BAG_ACCESSORY_SLOTS = ("Bag", "Backpack")   # kept for future contextual use

BELT_LOOP_BOTTOM_SUBS = {                   # kept for future contextual use
    "Jeans", "Trousers", "Chinos", "Cargo Pants",
    "Shorts", "Sweatpants", "Joggers",
}


# Normalised lookup: lowercase slot name → canonical slot name
# Allows subcategories stored in any case ("watch", "WATCH") to match correctly.
_SLOT_NORMALIZER: dict[str, str] = {s.lower(): s for s in ACCESSORY_SLOTS}

# ── Accessory colour selection ───────────────────────────────────────────────
# Colours that pair with any outfit — no scoring needed, always safe.
_NEUTRAL_ACC_COLORS = {
    "Black", "White", "Silver", "Gold", "Brown", "Dark Brown",
    "Grey", "Gray", "Beige", "Cream", "Tan", "Rose Gold",
    "Charcoal", "Ivory", "Platinum", "Bronze", "Copper",
}


def _pick_best_accessory(items: list[dict], outfit: dict) -> dict:
    """Return the accessory item that best complements the outfit's colours.

    Scoring priority:
      3 — neutral colour (works with everything)
      2 — colour family matches a core outfit item (intentional echo)
      1 — unrelated colour family
      0 — no colour information

    Falls back to items[0] when all items score equally or tie.
    """
    if len(items) == 1:
        return items[0]

    from app.ai.recommendation.color_harmony import COLOR_TO_FAMILY

    # Collect non-neutral colour families present in the outfit's core items
    outfit_families: set[str] = set()
    for slot, item in outfit.items():
        if slot in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets"):
            color = (item.get("color") or "").strip()
            if color:
                family = COLOR_TO_FAMILY.get(color, "Neutral")
                if family != "Neutral":
                    outfit_families.add(family)

    best_item, best_score = items[0], -1
    for item in items:
        color = (item.get("color") or "").strip()
        if not color:
            score = 0
        elif color in _NEUTRAL_ACC_COLORS:
            score = 3                        # Neutral — always safe
        else:
            family = COLOR_TO_FAMILY.get(color, "Neutral")
            if family == "Neutral":
                score = 3                    # Mapped to neutral family
            elif family in outfit_families:
                score = 2                    # Echoes the outfit palette
            else:
                score = 1                    # Different colour family

        if score > best_score:
            best_score = score
            best_item = item

    return best_item


def _get_subcategory(item: dict) -> str:
    """Get the effective subcategory/slot for an item.

    For Accessories, normalises the subcategory to the canonical casing used
    in ACCESSORY_SLOTS (e.g. "watch" → "Watch") so items are found regardless
    of how they were stored in Firestore.
    """
    cat = item.get("category", "")
    if cat == "Accessories":
        sub = item.get("subcategory", "") or ""
        # Normalise casing: "watch" → "Watch", "RING" → "Ring", etc.
        canonical = _SLOT_NORMALIZER.get(sub.lower())
        return canonical if canonical else (sub if sub else "Accessories")
    return cat


_ACCESSORY_SLOT_SET = set(ACCESSORY_SLOTS)


def _is_sporty_outfit(outfit: dict) -> bool:
    """Return True if the dominant style of the outfit is Sporty.

    Only core clothing slots (Tops, Bottoms, Dresses, Shoes, Jackets) are
    considered — accessories are excluded from the style check.
    A majority of core items must be Sporty for the outfit to be flagged.
    """
    styles = [
        effective_style(item)
        for slot, item in outfit.items()
        if slot not in _ACCESSORY_SLOT_SET
    ]
    if not styles:
        return False
    return styles.count("Sporty") > len(styles) / 2


def _build_universal_accessories(base: dict, accessory_slots: dict[str, list[dict]]) -> dict:
    """Deterministically attach universal accessories to a base outfit.

    Rules:
    - Watch, Ring, Bracelet, Necklace → added to ALL non-sporty outfits.
    - Sporty outfits skip jewelry entirely (not appropriate for athletic wear).
    - Bag, Belt, Scarf, Cap, Sunglasses, etc. → contextual; added later
      once weather / event context is available.

    Deterministic: always picks index [0] from each slot so rankings stay
    stable across refreshes when the wardrobe hasn't changed.

    Args:
        base: The base outfit dict (Tops/Bottoms/Shoes/Dresses already set).
        accessory_slots: Dict mapping slot name → list of available items.

    Returns:
        A new outfit dict with universal accessories merged in (or base copy
        unchanged for sporty outfits).
    """
    combo = dict(base)

    # Sporty outfits: skip all jewelry
    if _is_sporty_outfit(base):
        return combo

    # Non-sporty: add Watch, Ring, Bracelet, Necklace when available.
    # Pick the accessory whose colour best complements the outfit rather
    # than always defaulting to the first item in the wardrobe list.
    for slot in UNIVERSAL_ACCESSORY_SLOTS:
        if slot in accessory_slots:
            combo[slot] = _pick_best_accessory(accessory_slots[slot], combo)

    return combo


def generate_outfits(wardrobe_items: list[dict]) -> list[dict[str, dict]]:
    """Generate valid outfit combinations from wardrobe items.

    Builds complete outfits: base (Top+Bottom or Dress) + Shoes + Jacket + Accessories.

    Three-pass generation ensures every base combination appears at least
    once before jacket variants are added:
      Pass 1 — base + accessories          (all bases first)
      Pass 2 — base + jacket + accessories (all bases × all jackets, jacket-first)
      Pass 3 — bare base fallback          (diversity when accessories exist)

    For each accessory slot the item that best complements the outfit's
    colour palette is chosen — not simply the first item in the wardrobe.

    Args:
        wardrobe_items: List of wardrobe item dicts.

    Returns:
        List of outfit dicts: { "Tops": item, "Bottoms": item, "Shoes": item, ... }
    """
    # Group items by their outfit slot
    by_slot: dict[str, list[dict]] = {}
    for item in wardrobe_items:
        slot = _get_subcategory(item)
        if slot not in by_slot:
            by_slot[slot] = []
        by_slot[slot].append(item)

    # ── Build base outfits (required core) ──
    tops = by_slot.get("Tops", [])
    bottoms = by_slot.get("Bottoms", [])
    dresses = by_slot.get("Dresses", [])
    shoes = by_slot.get("Shoes", [])

    base_combos = []

    # Pattern 1: Top + Bottom + Shoes
    if tops and bottoms:
        shoe_list = shoes if shoes else [None]
        for top, bottom in product(tops, bottoms):
            for shoe in shoe_list:
                base = {"Tops": top, "Bottoms": bottom}
                if shoe:
                    base["Shoes"] = shoe
                base_combos.append(base)

    # Pattern 2: Dress + Shoes
    if dresses:
        shoe_list = shoes if shoes else [None]
        for dress in dresses:
            for shoe in shoe_list:
                base = {"Dresses": dress}
                if shoe:
                    base["Shoes"] = shoe
                base_combos.append(base)

    if not base_combos:
        return []

    # ── Collect available accessories grouped by slot ──
    jackets = by_slot.get("Jackets", [])

    accessory_slots: dict[str, list[dict]] = {}
    for slot_name in ACCESSORY_SLOTS:
        items = by_slot.get(slot_name, [])
        if items:
            accessory_slots[slot_name] = items

    has_accessories = bool(accessory_slots)

    # ── Expand: generate variants in three separate passes ──────────────────
    #
    # OLD approach (sequential per base) generated ALL jacket variants for base₁
    # before touching base₂. A wardrobe with 10 jackets and 200 bases would
    # exhaust the 2000-combo budget after only ~167 bases, leaving the rest
    # with zero representation.
    #
    # NEW approach uses three passes so every base combo is guaranteed a V1
    # slot before any jacket variants are generated:
    #
    #   Pass 1 — V1: base + accessories   (all bases, highest priority)
    #   Pass 2 — V2: base + jacket + accessories
    #             Iterates jackets in the outer loop so ALL bases get jacket[0]
    #             before any base gets jacket[1], preventing a single base from
    #             monopolising the remaining budget with all its jacket combos.
    #   Pass 3 — V3: bare base            (diversity fallback, lowest priority)
    #
    expanded: list[dict] = []

    # ── Pass 1: base + accessories (or bare base when no accessories) ──
    for base in base_combos:
        if len(expanded) >= MAX_COMBINATIONS:
            break
        expanded.append(_build_universal_accessories(base, accessory_slots))

    # ── Pass 2: base + jacket + accessories ──
    # Outer loop = jackets so distribution stays even across all bases.
    for jacket in jackets:
        if len(expanded) >= MAX_COMBINATIONS:
            break
        for base in base_combos:
            if len(expanded) >= MAX_COMBINATIONS:
                break
            combo = _build_universal_accessories(base, accessory_slots)
            combo["Jackets"] = jacket
            expanded.append(combo)

    # ── Pass 3: bare base fallback (only meaningful when accessories exist) ──
    if has_accessories:
        for base in base_combos:
            if len(expanded) >= MAX_COMBINATIONS:
                break
            expanded.append(dict(base))

    return expanded[:MAX_COMBINATIONS]


def detect_missing_categories(wardrobe_items: list[dict]) -> list[str]:
    """Detect which essential categories are missing from the wardrobe."""
    categories = set()
    subcategories = set()
    for item in wardrobe_items:
        categories.add(item.get("category", ""))
        sub = item.get("subcategory", "")
        if sub:
            subcategories.add(sub)

    missing = []

    has_tops = "Tops" in categories
    has_bottoms = "Bottoms" in categories
    has_dresses = "Dresses" in categories

    # Need at least Top+Bottom or Dress
    if not has_dresses:
        if not has_tops:
            missing.append("Tops")
        if not has_bottoms:
            missing.append("Bottoms")

    if "Shoes" not in categories:
        missing.append("Shoes")

    # Suggest common accessories if none exist
    if "Accessories" not in categories:
        missing.append("Accessories (Watch, Bag, Belt)")

    return missing


# ── Contextual accessory helpers ──────────────────────────────────────────────

def _is_outdoor_event(event: dict) -> bool:
    """Return True if the event takes place outdoors.

    Checks the explicit 'environment' field first, then falls back to
    scanning the event name/title for common outdoor keywords.
    """
    env = (event.get("environment", "") or "").lower()
    if env in ("outdoor", "outside", "outdoors"):
        return True
    name_or_title = (
        event.get("name", "") or event.get("title", "") or ""
    ).lower()
    outdoor_keywords = (
        "beach", "park", "hiking", "cycling", "running", "outdoor",
        "picnic", "festival", "market", "camp", "garden", "bbq",
        "barbecue", "sports day", "race", "marathon", "walk",
    )
    return any(k in name_or_title for k in outdoor_keywords)


def build_accessory_slots(wardrobe_items: list[dict]) -> dict[str, list[dict]]:
    """Return a mapping of accessory slot → wardrobe items for that slot.

    Only items whose category is 'Accessories' are included.
    Subcategory casing is normalised to the canonical names in ACCESSORY_SLOTS
    (e.g. "sunglasses" → "Sunglasses").
    """
    slots: dict[str, list[dict]] = {}
    for item in wardrobe_items:
        if item.get("category") == "Accessories":
            slot = _get_subcategory(item)
            slots.setdefault(slot, []).append(item)
    return slots


def attach_contextual_accessories(
    outfit_items: list[dict],
    accessory_by_slot: dict[str, list[dict]],
    event: dict | None,
    weather: dict | None,
) -> list[dict]:
    """Attach weather- and event-driven accessories to a selected outfit.

    Called AFTER outfit selection when both event context and weather are
    known.  Universal accessories (Watch, Ring, Bracelet, Necklace) are
    already set by the generator; this adds the situational ones.

    Rules
    ─────
    Sunny + Outdoor   → Sunglasses; Cap (sporty outfit) or Hat (non-sporty)
    feels_like < 15°C → Scarf
    feels_like < 8°C  → Gloves
    Formal / Business → Tie, Pocket Square
    Formal + belt-loop bottom → Belt
    High Activity     → Backpack

    Already-present slots are never duplicated.
    Returns a NEW list (does not mutate outfit_items).
    """
    if not accessory_by_slot:
        return list(outfit_items)

    # ── Resolve context ───────────────────────────────────────────────────────
    evt = event or {}
    wth = weather or {}

    formality      = (evt.get("formality", "") or "").strip()
    activity_level = (evt.get("activity_level", "") or "").strip()
    is_outdoor     = _is_outdoor_event(evt)

    # ── Sporty event: strip jewelry added during generation ───────────────────
    # Universal accessories (Watch, Ring, Bracelet, Necklace) are attached
    # during outfit generation before event context is known.  For sporty /
    # athletic events they are inappropriate, so we remove them here.
    _JEWELRY_SLOTS = {"Watch", "Ring", "Bracelet", "Necklace"}
    is_sporty_event = formality in ("Sporty", "Athletic")
    if is_sporty_event:
        outfit_items = [
            i for i in outfit_items
            if i.get("category") not in _JEWELRY_SLOTS
        ]

    try:
        temp  = float(wth.get("temp", wth.get("temperature", 20)) or 20)
    except (TypeError, ValueError):
        temp = 20.0
    try:
        feels = float(wth.get("feels_like", temp) or temp)
    except (TypeError, ValueError):
        feels = temp

    cond     = (wth.get("condition",   "") or "").lower()
    desc     = (wth.get("description", "") or "").lower()

    is_sunny  = cond == "clear" or "clear" in desc or "sun" in desc
    is_rainy  = any(k in cond or k in desc for k in ("rain", "drizzle", "shower", "mist"))
    is_snowy  = any(k in cond or k in desc for k in ("snow", "sleet", "blizzard"))
    is_cloudy = any(k in cond or k in desc for k in ("cloud", "overcast", "fog"))
    is_warm   = feels > 25    # too warm for jackets / scarves / gloves
    is_cold   = feels < 15
    is_very_cold = feels < 8

    # ── Already-present slots (never duplicate) ───────────────────────────────
    existing_slots: set[str] = {item.get("category", "") for item in outfit_items}

    # Mini {slot: item} dict used by _pick_best_accessory for colour scoring
    outfit_ref: dict[str, dict] = {item["category"]: item for item in outfit_items}

    # ── Outfit characteristics ────────────────────────────────────────────────
    # Sporty majority → Cap; otherwise → Hat
    styles = [item.get("style", "") for item in outfit_items if item.get("style")]
    is_sporty = (
        sum(1 for s in styles if (s or "").lower() == "sporty") > len(styles) / 2
        if styles else False
    )

    # Belt eligibility: bottom must have belt loops
    bottom = next(
        (it for it in outfit_items if it.get("category") == "Bottoms"), None
    )
    has_belt_loop = bool(bottom) and any(
        k.lower() in (bottom.get("name", "") or "").lower()
        for k in BELT_LOOP_BOTTOM_SUBS
    )

    # ── Decide which contextual slots to add ─────────────────────────────────
    slots_to_add: list[str] = []

    # Sunglasses — sunny and NOT rainy/cloudy
    if is_sunny and not is_rainy:
        slots_to_add.append("Sunglasses")

    # Cap / Hat — sunny + outdoor (and not rainy/overcast)
    if is_sunny and is_outdoor and not is_rainy:
        slots_to_add.append("Cap" if is_sporty else "Hat")

    # Scarf — cold AND not warm (never on warm/hot days)
    if is_cold and not is_warm:
        slots_to_add.append("Scarf")

    # Gloves — very cold AND not warm
    if is_very_cold and not is_warm:
        slots_to_add.append("Gloves")

    # Formal accessories — tie, pocket square, belt
    if formality in ("Formal", "Business", "Business Formal", "Business Casual",
                     "Semi-Formal", "Black Tie"):
        slots_to_add.append("Tie")
        slots_to_add.append("Pocket Square")
        if has_belt_loop:
            slots_to_add.append("Belt")

    # Backpack — high activity (gym / sport)
    if activity_level == "High":
        slots_to_add.append("Backpack")

    # ── Attach available accessories ──────────────────────────────────────────
    result = list(outfit_items)
    for slot in slots_to_add:
        if slot in existing_slots:
            continue
        available = accessory_by_slot.get(slot, [])
        if not available:
            continue
        best = _pick_best_accessory(available, outfit_ref)
        acc_item = {
            "id":        best.get("id", ""),
            "category":  slot,           # use slot name (e.g. "Sunglasses"), not "Accessories"
            "name":      best.get("name", ""),
            "color":     best.get("color", ""),
            "style":     best.get("style", ""),
            "image_url": best.get("image_url", ""),
        }
        result.append(acc_item)
        existing_slots.add(slot)
        outfit_ref[slot] = acc_item

    return result


def attach_discover_accessories(
    outfit_items: list[dict],
    accessory_by_slot: dict[str, list[dict]],
) -> list[dict]:
    """Attach style-appropriate accessories for the Discover screen.

    Unlike attach_contextual_accessories (weather + event driven), this
    function uses only the outfit's dominant style — so the accessories shown
    are relevant to the outfit regardless of current conditions.

    Rules
    ─────
    Sporty                          → Cap, Backpack
    Formal / Business               → Tie, Pocket Square, Belt (belt-loop bottom)
    Smart Casual                    → Belt (belt-loop bottom), Bag
    Bohemian / Vintage              → Hat, Bag
    Casual / Streetwear / Minimalist → Bag

    Universal accessories (Watch, Ring, Bracelet, Necklace) are already
    attached during outfit generation — this function adds the rest.

    Already-present slots are never duplicated.
    Returns a NEW list (does not mutate outfit_items).
    """
    if not accessory_by_slot:
        return list(outfit_items)

    # ── Existing slots ────────────────────────────────────────────────────────
    existing_slots: set[str] = {item.get("category", "") for item in outfit_items}
    outfit_ref: dict[str, dict] = {item["category"]: item for item in outfit_items}

    # ── Dominant style across core clothing items only ────────────────────────
    _CORE = {"Tops", "Bottoms", "Dresses", "Jackets", "Shoes"}
    styles = [
        (item.get("style", "") or "").strip()
        for item in outfit_items
        if item.get("category", "") in _CORE and item.get("style", "")
    ]
    style_counts: dict[str, int] = {}
    for s in styles:
        style_counts[s] = style_counts.get(s, 0) + 1
    dominant = max(style_counts, key=style_counts.get) if style_counts else "Casual"

    # ── Belt eligibility: bottom must have belt loops ─────────────────────────
    bottom = next(
        (it for it in outfit_items if it.get("category") == "Bottoms"), None
    )
    has_belt_loop = bool(bottom) and any(
        k.lower() in (bottom.get("name", "") or "").lower()
        for k in BELT_LOOP_BOTTOM_SUBS
    )

    # ── Style → accessory slots ───────────────────────────────────────────────
    slots_to_add: list[str] = []

    if dominant == "Sporty":
        slots_to_add += ["Cap", "Backpack"]

    elif dominant in ("Formal", "Business"):
        slots_to_add += ["Tie", "Pocket Square"]
        if has_belt_loop:
            slots_to_add.append("Belt")

    elif dominant == "Smart Casual":
        if has_belt_loop:
            slots_to_add.append("Belt")
        slots_to_add.append("Bag")

    elif dominant in ("Bohemian", "Vintage"):
        slots_to_add += ["Hat", "Bag"]

    else:  # Casual, Streetwear, Minimalist, anything else
        slots_to_add.append("Bag")

    # ── Attach ────────────────────────────────────────────────────────────────
    result = list(outfit_items)
    for slot in slots_to_add:
        if slot in existing_slots:
            continue
        available = accessory_by_slot.get(slot, [])
        if not available:
            continue
        best = _pick_best_accessory(available, outfit_ref)
        acc_item = {
            "id":        best.get("id", ""),
            "category":  slot,
            "name":      best.get("name", ""),
            "color":     best.get("color", ""),
            "style":     best.get("style", ""),
            "image_url": best.get("image_url", ""),
        }
        result.append(acc_item)
        existing_slots.add(slot)
        outfit_ref[slot] = acc_item

    return result
