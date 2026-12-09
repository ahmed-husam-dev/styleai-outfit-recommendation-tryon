"""StyleAI — Outfit Scoring System.

Scores outfit combinations across multiple dimensions:
1. Color Harmony     (38%) — Do the colors work together?
2. Style Consistency (33%) — Are all items the same style?
3. Event Fit         (16%) — Does the outfit match the event formality?
4. Weather Fit       (13%) — Is the outfit appropriate for the weather?

Final score: weighted average → 0-100 scale.
"""

from __future__ import annotations
from app.ai.recommendation.color_harmony import (
    outfit_color_score, outfit_color_score_rgb,
    color_harmony_score, COLOR_TO_FAMILY,
)


# ──────────────────────────────────────────────────
# Weight configuration
# ──────────────────────────────────────────────────
WEIGHTS = {
    "color":   0.35,
    "style":   0.30,
    "event":   0.15,
    "weather": 0.20,   # raised: weather now has real influence on rankings
}

# Core categories that drive color harmony (accessories are typically neutral)
_CORE_CATEGORIES = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}


# ──────────────────────────────────────────────────
# Subcategory → Style overrides
# ──────────────────────────────────────────────────
# When the AI style tag is ambiguous, subcategory gives a more reliable
# signal.  Only covers cases where the style is unambiguous regardless
# of how the rest of the outfit is styled.

SUBCATEGORY_STYLE: dict[str, str] = {
    # Formal
    "Blazer":            "Formal",
    "Trousers":          "Formal",
    "Dress Shoes":       "Formal",
    "Oxford Shoes":      "Formal",
    "Formal Dress":      "Formal",
    "Loafers":           "Formal",
    # Sporty
    "Track Jacket":      "Sporty",
    "Running Shoes":     "Sporty",
    "Training Shoes":    "Sporty",
    "Basketball Shoes":  "Sporty",
    "Football Boots":    "Sporty",
    "Tracksuit Bottoms": "Sporty",
    "Compression Pants": "Sporty",
    "Joggers":           "Sporty",
    "Sports Top":        "Sporty",
    "Sports Bra":        "Sporty",
    "Jersey":            "Sporty",
    # Streetwear
    "Bomber Jacket":     "Streetwear",
    "Cap":               "Streetwear",
    # Casual
    "T-Shirt":           "Casual",
    "Jeans":             "Casual",
    # "Shorts" intentionally omitted — can be Sporty or Casual depending on AI tag
    "Sneakers":          "Casual",
    "Hoodie":            "Casual",
    "Denim Jacket":      "Casual",
    "Sweatpants":        "Casual",
    # Bohemian
    "Sundress":          "Bohemian",
    "Maxi Dress":        "Bohemian",
    "Maxi Skirt":        "Bohemian",
}


def effective_style(item: dict) -> str:
    """Return the most accurate style for an item.

    Subcategory overrides the AI-tagged style when subcategory gives
    an unambiguous signal (e.g. Track Jacket is always Sporty, Blazer
    is always Formal).  Falls back to the tagged style, then "Casual".
    """
    subcategory = item.get("subcategory", "") or ""
    if subcategory in SUBCATEGORY_STYLE:
        return SUBCATEGORY_STYLE[subcategory]
    return item.get("style", "Casual") or "Casual"


# ──────────────────────────────────────────────────
# Style Compatibility — all 6 styles
# ──────────────────────────────────────────────────

STYLE_COMPAT: dict[tuple[str, str], float] = {
    # ── Self-matches ─────────────────────────────────────────
    ("Casual",      "Casual"):      1.0,
    ("Formal",      "Formal"):      1.0,
    ("Sporty",      "Sporty"):      1.0,
    ("Streetwear",  "Streetwear"):  1.0,
    ("Bohemian",    "Bohemian"):    1.0,
    ("Minimalist",  "Minimalist"):  1.0,

    # ── Casual crosses ───────────────────────────────────────
    ("Casual",      "Sporty"):      0.82,  # Athleisure — very common, accepted
    ("Sporty",      "Casual"):      0.82,
    ("Casual",      "Streetwear"):  0.82,  # Streetwear is elevated casual
    ("Streetwear",  "Casual"):      0.82,
    ("Casual",      "Minimalist"):  0.80,  # Clean casual — widely worn
    ("Minimalist",  "Casual"):      0.80,
    ("Casual",      "Bohemian"):    0.72,  # Boho is a relaxed casual style
    ("Bohemian",    "Casual"):      0.72,
    ("Casual",      "Formal"):      0.30,  # Bad mix
    ("Formal",      "Casual"):      0.30,

    # ── Formal crosses ───────────────────────────────────────
    ("Formal",      "Minimalist"):  0.75,  # Minimalist formal — clean, sharp
    ("Minimalist",  "Formal"):      0.75,
    ("Formal",      "Sporty"):      0.0,   # Never — hard incompatible
    ("Sporty",      "Formal"):      0.0,
    ("Formal",      "Streetwear"):  0.15,  # Very bad
    ("Streetwear",  "Formal"):      0.15,
    ("Formal",      "Bohemian"):    0.20,  # Bad
    ("Bohemian",    "Formal"):      0.20,

    # ── Sporty crosses ───────────────────────────────────────
    # Sporty only mixes with: Sporty, Casual, Streetwear, Minimalist
    ("Sporty",      "Streetwear"):  0.80,  # Athleisure/streetwear overlap — high
    ("Streetwear",  "Sporty"):      0.80,
    ("Sporty",      "Minimalist"):  0.60,  # Clean minimalist athletic — ok
    ("Minimalist",  "Sporty"):      0.60,
    ("Sporty",      "Bohemian"):    0.0,   # Never — completely different worlds
    ("Bohemian",    "Sporty"):      0.0,

    # ── Streetwear crosses ───────────────────────────────────
    ("Streetwear",  "Minimalist"):  0.68,  # Minimalist streetwear is a real aesthetic
    ("Minimalist",  "Streetwear"):  0.68,
    ("Streetwear",  "Bohemian"):    0.30,  # Different worlds
    ("Bohemian",    "Streetwear"):  0.30,

    # ── Bohemian + Minimalist ────────────────────────────────
    ("Bohemian",    "Minimalist"):  0.32,  # Opposite aesthetics
    ("Minimalist",  "Bohemian"):    0.32,
}


def _style_score(outfit: dict[str, dict]) -> float:
    """Score style consistency across CORE outfit items using effective styles.

    Accessories are excluded — their AI-tagged style (e.g. a watch tagged as
    "Formal") should not penalise a Casual outfit or pull the score down when
    accessories are added to an otherwise well-matched outfit.
    Only Tops, Bottoms, Dresses, Shoes, and Jackets are considered.
    """
    styles = [
        effective_style(item)
        for slot, item in outfit.items()
        if slot in _CORE_CATEGORIES
    ]
    if len(styles) < 2:
        return 1.0

    total = 0.0
    pairs = 0
    for i in range(len(styles)):
        for j in range(i + 1, len(styles)):
            total += STYLE_COMPAT.get((styles[i], styles[j]), 0.5)
            pairs += 1
    return total / pairs if pairs > 0 else 1.0


# ──────────────────────────────────────────────────
# Event Formality Matching
# ──────────────────────────────────────────────────

# Map event formality to ideal outfit style.
# Formality options now match the 6 outfit styles exactly so the mapping
# is direct — no translation layer needed.
# Legacy aliases kept for backward compatibility with existing saved events.
FORMALITY_TO_STYLE: dict[str, str] = {
    # ── Current (matches outfit style names 1-to-1) ──────────────────────
    "Casual":      "Casual",
    "Formal":      "Formal",
    "Sporty":      "Sporty",
    "Streetwear":  "Streetwear",
    "Bohemian":    "Bohemian",
    "Minimalist":  "Minimalist",
    # ── Legacy aliases (backward compat for old saved events) ────────────
    "Athletic":        "Sporty",
    "Smart Casual":    "Minimalist",
    "Business Casual": "Formal",
    "Business":        "Formal",
    "Semi-Formal":     "Formal",
    "Black Tie":       "Formal",
}

# Activity level → preferred style override
# High activity (gym, sports, running) always demands Sporty regardless of formality label.
ACTIVITY_TO_STYLE: dict[str, str] = {
    "High":   "Sporty",
    "Medium": "Casual",   # Medium keeps formality as-is (no override)
}

# ── Event title keyword → ideal outfit style ─────────────────────────────────
# The event title carries the most specific semantic signal — "Football" means
# sports gear, "Wedding" means formal wear, regardless of the formality dropdown.
# Priority order in _event_score: title > activity_level > formality.
_TITLE_STYLE_KEYWORDS: dict[str, str] = {
    # ── Field / court sports ─────────────────────────────────────────────────
    "football":    "Sporty",
    "soccer":      "Sporty",
    "basketball":  "Sporty",
    "tennis":      "Sporty",
    "badminton":   "Sporty",
    "volleyball":  "Sporty",
    "cricket":     "Sporty",
    "rugby":       "Sporty",
    "baseball":    "Sporty",
    "handball":    "Sporty",
    "squash":      "Sporty",
    "ping pong":   "Sporty",
    "table tennis":"Sporty",
    # ── Gym / fitness ────────────────────────────────────────────────────────
    "gym":         "Sporty",
    "workout":     "Sporty",
    "exercise":    "Sporty",
    "training":    "Sporty",
    "crossfit":    "Sporty",
    "weightlifting":"Sporty",
    "lifting":     "Sporty",
    # ── Cardio / movement ────────────────────────────────────────────────────
    "running":     "Sporty",
    "jogging":     "Sporty",
    "cycling":     "Sporty",
    "biking":      "Sporty",
    "swimming":    "Sporty",
    "hiking":      "Sporty",
    "climbing":    "Sporty",
    "skating":     "Sporty",
    "skiing":      "Sporty",
    "snowboarding":"Sporty",
    "surfing":     "Sporty",
    # ── Mind-body / studio ───────────────────────────────────────────────────
    "yoga":        "Sporty",
    "pilates":     "Sporty",
    "zumba":       "Sporty",
    "aerobics":    "Sporty",
    "dancing":     "Sporty",
    "martial arts":"Sporty",
    "boxing":      "Sporty",
    "karate":      "Sporty",
    "judo":        "Sporty",
    "kickboxing":  "Sporty",
    # ── Formal occasions ─────────────────────────────────────────────────────
    "wedding":     "Formal",
    "gala":        "Formal",
    "ceremony":    "Formal",
    "graduation":  "Formal",
    "interview":   "Formal",
    "presentation":"Formal",
    "conference":  "Formal",
    "funeral":     "Formal",
    "prom":        "Formal",
    "award":       "Formal",
    "banquet":     "Formal",
    "black tie":   "Formal",
    "groom":       "Formal",
    "suit up":     "Formal",
    # ── Smart casual / business casual ───────────────────────────────────────
    "meeting":     "Minimalist",
    "dinner":      "Minimalist",
    "date":        "Minimalist",
    "brunch":      "Minimalist",
    "lunch":       "Minimalist",
    "networking":  "Minimalist",
    "seminar":     "Minimalist",
    "workshop":    "Minimalist",
    "client":      "Minimalist",
    # ── Casual outings ───────────────────────────────────────────────────────
    "beach":       "Casual",
    "picnic":      "Casual",
    "bbq":         "Casual",
    "barbeque":    "Casual",
    "barbecue":    "Casual",
    "camping":     "Casual",
    "hangout":     "Casual",
    "shopping":    "Casual",
    "travel":      "Casual",
    "road trip":   "Casual",
    "park":        "Casual",
    "walk":        "Casual",
    # ── Streetwear / nightlife ───────────────────────────────────────────────
    "party":       "Streetwear",
    "club":        "Streetwear",
    "concert":     "Streetwear",
    "night out":   "Streetwear",
    "rave":        "Streetwear",
    # ── Bohemian ─────────────────────────────────────────────────────────────
    "festival":    "Bohemian",
    "art fair":    "Bohemian",
}


def _get_style_from_title(title: str) -> str | None:
    """Extract the ideal outfit style from the event title by keyword matching.

    Checks multi-word keywords first (longest match wins) then single words.
    Returns None if no keyword matches — caller falls back to formality/activity.
    """
    if not title:
        return None
    t = title.lower()
    # Sort by keyword length descending so "martial arts" beats "martial"
    for kw, style in sorted(_TITLE_STYLE_KEYWORDS.items(), key=lambda x: -len(x[0])):
        if kw in t:
            return style
    return None

# How well each outfit style fits each event's ideal style
EVENT_MATCH: dict[tuple[str, str], float] = {
    # ── Casual events ───────────────────────────────────────
    ("Casual",      "Casual"):      1.0,
    ("Streetwear",  "Casual"):      0.85,  # Street-casual is very acceptable
    ("Minimalist",  "Casual"):      0.80,
    ("Bohemian",    "Casual"):      0.75,
    ("Sporty",      "Casual"):      0.65,
    ("Formal",      "Casual"):      0.20,  # Formal at casual event — bad

    # ── Formal events ───────────────────────────────────────
    ("Formal",      "Formal"):      1.0,
    ("Minimalist",  "Formal"):      0.70,  # Clean minimalist can pass formal
    ("Casual",      "Formal"):      0.25,
    ("Streetwear",  "Formal"):      0.15,
    ("Bohemian",    "Formal"):      0.15,
    ("Sporty",      "Formal"):      0.05,  # Never at formal events

    # ── Athletic / Sporty events ─────────────────────────────
    ("Sporty",      "Sporty"):      1.0,
    ("Streetwear",  "Sporty"):      0.75,  # Streetwear at gym is fine
    ("Casual",      "Sporty"):      0.30,  # Jeans/casual at gym is bad (was 0.50)
    ("Minimalist",  "Sporty"):      0.25,
    ("Bohemian",    "Sporty"):      0.10,
    ("Formal",      "Sporty"):      0.05,  # Formal at gym — never

    # ── Smart Casual events (ideal = Minimalist) ─────────────
    ("Minimalist",  "Minimalist"):  1.0,
    ("Casual",      "Minimalist"):  0.80,
    ("Formal",      "Minimalist"):  0.70,
    ("Streetwear",  "Minimalist"):  0.60,
    ("Bohemian",    "Minimalist"):  0.40,
    ("Sporty",      "Minimalist"):  0.30,

    # ── Streetwear events (ideal = Streetwear) ───────────────
    ("Streetwear",  "Streetwear"):  1.0,
    ("Casual",      "Streetwear"):  0.85,  # Casual is close to streetwear
    ("Sporty",      "Streetwear"):  0.80,  # Athletic-streetwear overlap
    ("Minimalist",  "Streetwear"):  0.65,  # Clean minimalist can fit in
    ("Bohemian",    "Streetwear"):  0.25,  # Different aesthetic worlds
    ("Formal",      "Streetwear"):  0.10,  # Formal at streetwear event — wrong

    # ── Bohemian events (ideal = Bohemian) ───────────────────
    ("Bohemian",    "Bohemian"):    1.0,
    ("Casual",      "Bohemian"):    0.75,  # Relaxed casual fits bohemian vibe
    ("Minimalist",  "Bohemian"):    0.50,  # Clean but not boho
    ("Streetwear",  "Bohemian"):    0.35,  # Different worlds
    ("Sporty",      "Bohemian"):    0.15,  # Very wrong
    ("Formal",      "Bohemian"):    0.10,  # Never

    # ── Minimalist events (ideal = Minimalist) ────────────────
    # Same as Smart Casual — already defined above
}


def _event_score(outfit: dict[str, dict], event: dict | None) -> float:
    """Score how well the outfit matches the event context.

    Scoring approach — per-item averaging:
      Each core clothing item is scored individually against the event's ideal
      style via EVENT_MATCH, then the scores are averaged.  This means a
      single off-style item (e.g. a Sporty jersey at a Casual meeting) pulls
      the score down proportionally rather than being hidden behind the
      majority.  Example:
        Sporty jersey + Casual jeans + Casual sneakers at Casual event:
          (0.65 + 1.0 + 1.0) / 3 = 0.88  ← lower than all-Casual (1.0)
        All-Casual outfit at same event:
          (1.0 + 1.0 + 1.0) / 3 = 1.0

    Ideal style priority (highest → lowest):
      1. Event title keyword  — "Football" → Sporty,  "Wedding" → Formal
      2. Activity level=High  — always forces Sporty regardless of formality
      3. Formality dropdown   — general fallback

    Only core clothing items are considered — accessories do not
    affect the formality/activity match of the outfit.
    """
    if not event:
        return 0.7  # No event context — neutral score

    formality      = event.get("formality", "Casual")
    activity_level = (event.get("activity_level", "") or "").strip()
    title          = (event.get("title", "") or event.get("name", "") or "").strip()

    # 1. Title keyword — most specific signal, wins over formality/activity
    title_style = _get_style_from_title(title)
    if title_style:
        ideal_style = title_style
    # 2. High activity always means Sporty
    elif activity_level == "High":
        ideal_style = "Sporty"
    # 3. Formality dropdown as general guide
    else:
        ideal_style = FORMALITY_TO_STYLE.get(formality, "Casual")

    core_items = [
        item for slot, item in outfit.items()
        if slot in _CORE_CATEGORIES
    ]
    if not core_items:
        return 0.5

    # Per-item event fit — average across all core clothing pieces
    total = sum(
        EVENT_MATCH.get((effective_style(item), ideal_style), 0.5)
        for item in core_items
    )
    base = total / len(core_items)

    # Hard penalties for High Activity events ──────────────────────────
    if activity_level == "High":
        # Jackets: nobody works out in a leather/formal jacket
        if "Jackets" in outfit:
            base *= 0.15

        # Denim/jeans bottoms: restrictive and completely gym-inappropriate
        bottom = outfit.get("Bottoms")
        if bottom is not None:
            texture = (bottom.get("texture", "") or "").lower()
            name    = (bottom.get("name",    "") or "").lower()
            if texture == "denim" or "jean" in name or "denim" in name:
                base *= 0.15

    return base


# ──────────────────────────────────────────────────
# Weather Appropriateness
# ──────────────────────────────────────────────────

# Keywords that identify item coverage/weight from item names
_SHORT_BOTTOM_KEYWORDS  = ("short",)
_LIGHT_TOP_KEYWORDS     = ("t-shirt", "tee", "tank", "tank top", "polo",
                           "athletic", "jersey", "crop", "sleeveless")
_HEAVY_TOP_KEYWORDS     = ("sweatshirt", "hoodie", "sweater", "pullover",
                           "jumper", "knit top", "thermal", "fleece top")
_HEAVY_TEXTURE_KEYWORDS = ("wool", "fleece", "knit", "cashmere", "tweed")
_LIGHT_TEXTURE_KEYWORDS = ("cotton", "linen", "mesh", "jersey", "bamboo",
                           "modal", "rayon", "chiffon")


def _classify_item(item: dict) -> dict:
    """Return a dict of weather-relevant item properties."""
    name    = (item.get("name",    "") or "").lower()
    texture = (item.get("texture", "") or "").lower()
    cat     = item.get("category", "")

    is_shorts      = cat == "Bottoms" and any(k in name for k in _SHORT_BOTTOM_KEYWORDS)
    is_light_top   = cat in ("Tops", "Dresses") and any(k in name for k in _LIGHT_TOP_KEYWORDS)
    is_heavy_top   = cat in ("Tops", "Dresses") and (
        any(k in name for k in _HEAVY_TOP_KEYWORDS)
        or any(k in texture for k in _HEAVY_TEXTURE_KEYWORDS)
    )
    is_heavy_fabric = any(k in texture for k in _HEAVY_TEXTURE_KEYWORDS)
    is_light_fabric = any(k in texture for k in _LIGHT_TEXTURE_KEYWORDS)

    return {
        "is_shorts":       is_shorts,
        "is_light_top":    is_light_top,
        "is_heavy_top":    is_heavy_top,
        "is_heavy_fabric": is_heavy_fabric,
        "is_light_fabric": is_light_fabric,
    }


def _weather_score(outfit: dict[str, dict], weather: dict | None, event: dict | None = None) -> float:
    """Score weather appropriateness of the outfit (0.0 – 1.0).

    Checks temperature, weather condition, humidity and wind speed.
    Adjusts based on event environment (Indoor / Outdoor / Both):
      - Indoor:  condition penalties (rain, wind, storm) are removed because
                 the user is sheltered. Temperature penalties are softened by
                 50% since indoor climate control moderates extremes.
      - Both:    condition penalties reduced by 50%; temperature softened 25%.
      - Outdoor: full penalties applied (default behaviour).

    Temperature zones
    ─────────────────
      > 30 °C  Very hot  — light top + shorts essential; jackets forbidden
      25–30 °C Hot       — light fabrics; shorts preferred
      18–25 °C Warm/mild — neutral; slight bias toward lighter items
      12–18 °C Cool      — long bottoms preferred; jacket helpful
       5–12 °C Cold      — long bottoms + heavy top required; jacket needed
       < 5 °C  Very cold — full layers required; shorts catastrophic

    Weather conditions (on top of temperature)
    ───────────────────────────────────────────
      Clear / Sunny     — rewards breathable/light fabrics at warm temps
      Clouds            — neutral; slight jacket bonus at cool temps
      Rain / Drizzle    — jacket required; shorts penalised
      Thunderstorm      — jacket strongly required; shorts penalised heavily
      Snow              — full layers + jacket required; shorts catastrophic
      Mist / Fog / Haze — light layer recommended at cool temps
      High wind (>10m/s)— jacket/windbreaker strongly recommended
      High humidity(>75%)— heavy fabrics penalised at warm temps
    """
    if not weather:
        return 0.70  # no data — neutral

    # ── Environment modifiers ────────────────────────────────────────────────
    environment = ((event or {}).get("environment", "") or "").strip()
    is_indoor   = environment == "Indoor"
    is_both     = environment == "Both"

    # condition_w: how much rain/wind/storm penalties apply (0 = sheltered, 1 = exposed)
    # temp_w:      how much temperature extremes matter (indoor AC/heating softens them)
    condition_w = 0.0 if is_indoor else (0.5 if is_both else 1.0)
    temp_w      = 0.5 if is_indoor else (0.75 if is_both else 1.0)

    try:
        temp = float(weather.get("temp", weather.get("temperature", 20)) or 20)
    except (TypeError, ValueError):
        temp = 20.0

    # feels_like is more relevant for comfort decisions
    try:
        feels = float(weather.get("feels_like", temp) or temp)
    except (TypeError, ValueError):
        feels = temp

    try:
        humidity   = float(weather.get("humidity",   50) or 50)
    except (TypeError, ValueError):
        humidity = 50.0

    try:
        wind_speed = float(weather.get("wind_speed",  0) or 0)
    except (TypeError, ValueError):
        wind_speed = 0.0

    condition = (weather.get("condition", "") or "").lower()
    desc      = (weather.get("description", "") or "").lower()

    has_jacket = "Jackets" in outfit

    # Classify every item in the outfit
    props = [_classify_item(item) for item in outfit.values()]

    has_shorts       = any(p["is_shorts"]        for p in props)
    has_light_top    = any(p["is_light_top"]     for p in props)
    has_heavy_top    = any(p["is_heavy_top"]     for p in props)
    has_heavy_fabric = any(p["is_heavy_fabric"]  for p in props)
    has_light_fabric = any(p["is_light_fabric"]  for p in props)

    score = 1.0

    # ── Temperature zones (use feels_like for comfort) ───────────────────
    # All penalties scaled by temp_w:
    #   Outdoor (1.0) → full penalty   |   Both (0.75) → 75%   |   Indoor (0.5) → 50%
    # Indoor climate control means extreme outside temperatures matter less.

    if feels > 30:          # Very hot
        if has_jacket:          score -= 0.50 * temp_w
        if has_heavy_top:       score -= 0.40 * temp_w
        elif has_heavy_fabric:  score -= 0.25 * temp_w
        if not has_shorts:      score -= 0.20 * temp_w
        if has_light_top:       score += 0.05
        if has_light_fabric:    score += 0.05

    elif feels > 25:        # Hot
        if has_jacket:          score -= 0.25 * temp_w
        if has_heavy_top:       score -= 0.30 * temp_w
        elif has_heavy_fabric:  score -= 0.15 * temp_w
        if not has_shorts:      score -= 0.10 * temp_w
        if has_light_top or has_light_fabric:
                                score += 0.05

    elif feels > 18:        # Warm / mild
        if has_jacket:          score -= 0.08 * temp_w
        if has_heavy_top:       score -= 0.10 * temp_w

    elif feels > 12:        # Cool
        if has_shorts:                              score -= 0.30 * temp_w
        if not has_jacket:                          score -= 0.10 * temp_w
        if has_light_top and not has_jacket:        score -= 0.10 * temp_w
        if has_heavy_top or has_heavy_fabric:       score += 0.05

    elif feels > 5:         # Cold
        if has_shorts:                              score -= 0.55 * temp_w
        if not has_jacket:                          score -= 0.30 * temp_w
        if not has_heavy_top and not has_jacket:    score -= 0.15 * temp_w
        if has_heavy_top or has_heavy_fabric:       score += 0.05

    else:                   # Very cold (≤ 5 °C)
        if has_shorts:                              score -= 0.70 * temp_w
        if not has_jacket:                          score -= 0.45 * temp_w
        if not has_heavy_top and not has_jacket:    score -= 0.25 * temp_w
        if has_heavy_top or has_heavy_fabric:       score += 0.08

    # ── Weather condition layer ───────────────────────────────────────────
    # All penalties scaled by condition_w:
    #   Outdoor (1.0) → full penalty   |   Both (0.5) → 50%   |   Indoor (0.0) → no penalty
    # Rain, wind, and storms are irrelevant when the user is sheltered indoors.

    is_rainy    = any(k in condition for k in ("rain", "drizzle"))
    is_stormy   = "thunderstorm" in condition or "storm" in desc
    is_snowy    = "snow" in condition or "sleet" in condition or "blizzard" in desc
    is_misty    = any(k in condition for k in ("mist", "fog", "haze", "smoke"))
    is_clear    = condition == "clear" or "clear" in desc or "sunny" in desc
    is_cloudy   = "cloud" in condition
    is_windy    = wind_speed > 10   # m/s ≈ 36 km/h
    is_humid    = humidity > 75

    # Rain / drizzle
    if is_rainy:
        if not has_jacket:  score -= 0.25 * condition_w   # jacket keeps you dry
        if has_shorts:      score -= 0.15 * condition_w   # wet legs are uncomfortable

    # Thunderstorm — more severe than rain
    if is_stormy:
        if not has_jacket:  score -= 0.40 * condition_w
        if has_shorts:      score -= 0.25 * condition_w
        if has_light_top and not has_jacket:
                            score -= 0.15 * condition_w

    # Snow — full winter gear required
    if is_snowy:
        if has_shorts:                              score -= 0.65 * condition_w
        if not has_jacket:                          score -= 0.45 * condition_w
        if not has_heavy_top and not has_jacket:    score -= 0.20 * condition_w
        if has_heavy_fabric:                        score += 0.08  # warm fabrics ✓

    # Mist / fog — light layer helps at cool temps
    if is_misty and feels < 18:
        if not has_jacket:  score -= 0.10 * condition_w

    # Clear / sunny — reward breathable fabrics when it's warm
    if is_clear and feels > 22:
        if has_light_fabric:   score += 0.05
        if has_light_top:      score += 0.03

    # High wind — jacket/windbreaker strongly recommended
    if is_windy:
        if not has_jacket:  score -= 0.25 * condition_w
        if has_shorts and feels < 20:
                            score -= 0.15 * condition_w   # windy + cool + shorts = bad

    # High humidity — heavy fabrics are miserable in the heat outdoors
    if is_humid and feels > 20:
        if has_heavy_fabric:    score -= 0.20 * condition_w
        if has_light_fabric:    score += 0.05

    return max(0.0, min(1.0, score))


# ──────────────────────────────────────────────────
# Color Score (delegates to color_harmony module)
# ──────────────────────────────────────────────────

def _color_score(outfit: dict[str, dict]) -> float:
    """Score color harmony across CORE outfit items only.

    Accessories are excluded — they are typically neutral and should not
    dilute or boost the core color score.
    Uses RGB values when available (more accurate), falls back to color names.
    """
    core_items = {
        slot: item for slot, item in outfit.items()
        if slot in _CORE_CATEGORIES
    }
    if not core_items:
        return 0.8

    rgb_values = []
    for item in core_items.values():
        rgb = item.get("color_rgb")
        if rgb and len(rgb) == 3:
            rgb_values.append(rgb)

    if len(rgb_values) == len(core_items):
        return outfit_color_score_rgb(rgb_values)

    colors = [item.get("color", "Black") for item in core_items.values()]
    return outfit_color_score(colors)


_UNIVERSAL_ACCESSORY_SLOTS = {"Watch", "Ring", "Bracelet", "Necklace"}


def _completeness_bonus(outfit: dict[str, dict]) -> float:
    """Return a small score bonus (0.0–0.10) for more complete outfits.

    Bonuses:
      +0.025  Shoes present
      +0.025  Jacket present
      +0.010  4+ items total
      +0.010  per universal accessory (Watch/Ring/Bracelet/Necklace), max +0.04

    The accessory bonus ensures the 'Base + Jacket + Accessories' variant
    always scores higher than the 'Base + Jacket only' variant, so the
    more complete outfit wins deduplication.
    """
    slots = set(outfit.keys())
    bonus = 0.0
    if "Shoes" in slots:
        bonus += 0.025
    if "Jackets" in slots:
        bonus += 0.025
    if len(slots) >= 4:
        bonus += 0.01
    # Reward each universal accessory present (max +0.04 for all four)
    for acc_slot in _UNIVERSAL_ACCESSORY_SLOTS:
        if acc_slot in slots:
            bonus += 0.01
    return bonus


def _color_variety_score(outfit: dict[str, dict]) -> float:
    """Reward outfits with intentional color stories over all-neutral looks."""
    core_items = {
        slot: item for slot, item in outfit.items()
        if slot in _CORE_CATEGORIES
    }
    if not core_items:
        return 1.0

    families = []
    for item in core_items.values():
        color = item.get("color", "")
        if color:
            families.append(COLOR_TO_FAMILY.get(color, "Neutral"))

    non_neutral = [f for f in families if f != "Neutral"]
    total = len(families)

    if total < 2:
        return 1.0

    if len(non_neutral) == 0:
        return 0.94   # All neutral — safe but low variety
    elif len(non_neutral) == 1:
        return 1.03   # One accent color against neutrals — ideal
    elif len(non_neutral) == 2:
        return 1.01   # Two colors — OK if harmonious
    else:
        return 0.97   # 3+ non-neutral colors — usually busy


# ──────────────────────────────────────────────────
# Subcategory sets for coherence checking
# ──────────────────────────────────────────────────

# Formal footwear — looks wrong with shorts or tracksuit bottoms
_FORMAL_SHOES = {"Dress Shoes", "Oxford Shoes", "Heels", "Loafers"}

# Athletic / performance footwear — looks wrong with formal trousers
_SPORTY_SHOES = {"Running Shoes", "Training Shoes", "Basketball Shoes", "Football Boots"}

# Short / casual bottoms
_SHORT_BOTTOMS = {"Shorts", "Mini Skirt", "Sweatpants", "Tracksuit Bottoms"}

# Clearly collared / structured tops (not T-shirts)
_COLLARED_TOPS = {"Shirt", "Polo", "Vest"}

# Heavy / structured jackets (bad with shorts)
_HEAVY_JACKETS = {"Blazer", "Coat", "Trench Coat", "Leather Jacket"}

# Sporty / light jackets (fine with shorts)
_SPORTY_JACKETS = {"Track Jacket", "Windbreaker", "Puffer", "Bomber Jacket", "Gilet"}


def _combo_coherence_penalty(outfit: dict[str, dict]) -> float:
    """Return a 0-1 multiplier penalising logically incoherent item pairings."""
    jacket = outfit.get("Jackets")
    bottom = outfit.get("Bottoms")
    top    = outfit.get("Tops")
    shoes  = outfit.get("Shoes")

    # ── Shoes + Bottom coherence ─────────────────────────────────────────────
    if shoes and bottom:
        shoe_sub    = shoes.get("subcategory", "") or ""
        bottom_sub  = bottom.get("subcategory", "") or ""
        bottom_name = (bottom.get("name", "") or "").lower()

        is_short_bottom = (
            bottom_sub in _SHORT_BOTTOMS
            or any(kw in bottom_sub.lower() or kw in bottom_name
                   for kw in ("short", "mini", "swim"))
        )
        is_formal_trousers = bottom_sub in ("Trousers", "Chinos")

        # Formal shoes + shorts — visually clashing
        if shoe_sub in _FORMAL_SHOES and is_short_bottom:
            return 0.65

        # Athletic shoes + formal trousers — sporty sneakers with dress pants
        if shoe_sub in _SPORTY_SHOES and is_formal_trousers:
            return 0.72

    # ── Top + Bottom style coherence (bidirectional) ─────────────────────────
    if top and bottom:
        top_sub       = top.get("subcategory", "") or ""
        top_name      = (top.get("name", "")     or "").lower()
        bottom_sub_t  = bottom.get("subcategory", "") or ""
        bottom_name_t = (bottom.get("name", "")  or "").lower()
        bottom_style_t = effective_style(bottom)
        top_style_t    = effective_style(top)

        is_collared_shirt = (
            top_sub in _COLLARED_TOPS
            or (
                any(kw in top_sub.lower() or kw in top_name
                    for kw in ("shirt", "oxford", "button", "polo", "dress shirt", "linen shirt"))
                and not any(kw in top_sub.lower() or kw in top_name
                            for kw in ("t-shirt", "tshirt"))
            )
        )

        is_sporty_bottom = (
            bottom_style_t == "Sporty"
            or bottom_sub_t in _SHORT_BOTTOMS
            or any(kw in bottom_sub_t.lower() or kw in bottom_name_t
                   for kw in ("short", "swim", "athletic", "sport", "gym"))
        )

        # Case A — non-sporty top + sporty bottom
        if is_sporty_bottom and top_style_t != "Sporty":
            # Graded penalty: the further from Sporty, the bigger the hit.
            if is_collared_shirt:
                return 0.70   # Collared/structured shirt + sporty bottom
            elif top_style_t == "Minimalist":
                return 0.75   # Clean minimalist + sporty bottom
            elif top_style_t == "Casual":
                return 0.80   # Plain casual top + sporty bottom
            elif top_style_t == "Streetwear":
                return 0.85   # Streetwear/athletic overlap — smallest penalty

        # Case B — sporty top + non-sporty bottom (symmetric)
        # A sports jersey over jeans is athleisure-acceptable but imperfect.
        if top_style_t == "Sporty" and not is_sporty_bottom:
            if bottom_style_t == "Formal":
                return 0.65   # Sports jersey + dress trousers — very wrong
            elif bottom_style_t == "Minimalist":
                return 0.80   # Sporty + clean-cut — unusual
            elif bottom_style_t == "Casual":
                return 0.88   # Sports jersey + jeans — common athleisure, mild penalty
            elif bottom_style_t == "Streetwear":
                return 0.92   # Sporty/streetwear overlap — smallest penalty

    if not jacket or not bottom:
        # ── General style-diversity penalty ───────────────────────────────
        # When no specific pairwise rule fired, still apply a mild penalty
        # for outfits whose core items span multiple styles.  This ensures
        # a uniform-style outfit always scores higher than a mixed one in
        # the Discover feed — even when the mix is technically acceptable.
        _CORE = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}
        distinct_styles = len({
            effective_style(item)
            for slot, item in outfit.items()
            if slot in _CORE
        })
        if distinct_styles >= 3:
            return 0.93   # 3+ different styles — noticeable mix
        elif distinct_styles == 2:
            return 0.97   # 2 styles — gentle nudge
        return 1.0

    # ── Jacket + Bottom coherence ─────────────────────────────────────────────
    jacket_sub   = jacket.get("subcategory", "") or ""
    jacket_name  = (jacket.get("name", "") or "").lower()
    jacket_style = effective_style(jacket)

    bottom_sub   = bottom.get("subcategory", "") or ""
    bottom_name  = (bottom.get("name", "")   or "").lower()
    bottom_style = effective_style(bottom)

    is_shorts = (
        bottom_sub in _SHORT_BOTTOMS
        or any(kw in bottom_sub.lower() or kw in bottom_name
               for kw in ("short", "swim", "board", "athletic short"))
    )
    is_sporty = bottom_style == "Sporty"

    is_heavy = (
        jacket_sub in _HEAVY_JACKETS
        or any(kw in jacket_sub.lower() or kw in jacket_name
               for kw in ("leather", "wool", "trench", "parka", "coat"))
    )
    is_sporty_jacket = (
        jacket_sub in _SPORTY_JACKETS
        or jacket_style == "Sporty"
        or any(kw in jacket_sub.lower() or kw in jacket_name
               for kw in ("track", "windbreaker", "hoodie", "zip-up", "bomber lite"))
    )

    if is_shorts and is_heavy:
        return 0.45   # Leather/heavy jacket + shorts — always bad
    if is_sporty and is_heavy:
        return 0.55   # Sporty bottom + heavy jacket — bad
    if is_shorts and is_sporty_jacket:
        return 1.0    # Track jacket + shorts — valid sporty look, no penalty
    if is_shorts:
        return 0.85   # Light casual jacket + shorts — slightly unusual but ok

    # ── General style-diversity penalty ──────────────────────────────────
    _CORE = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}
    distinct_styles = len({
        effective_style(item)
        for slot, item in outfit.items()
        if slot in _CORE
    })
    if distinct_styles >= 3:
        return 0.93   # 3+ different styles — noticeable mix
    elif distinct_styles == 2:
        return 0.97   # 2 styles — gentle nudge
    return 1.0


# ──────────────────────────────────────────────────
# Accessory Color Harmony
# ──────────────────────────────────────────────────

# All recognised accessory slots (local copy — avoids circular import)
_ACCESSORY_SLOTS_SET = {
    "Watch", "Bag", "Backpack", "Belt", "Necklace", "Ring",
    "Sunglasses", "Hat", "Cap", "Bracelet", "Scarf",
    "Gloves", "Tie", "Pocket Square",
}

# Accessory colors that are universally neutral — work with any outfit
_NEUTRAL_ACCESSORY_COLORS = {
    "Black", "White", "Silver", "Gold", "Gray", "Grey",
    "Beige", "Cream", "Brown", "Dark Brown", "Light Brown",
    "Tan", "Rose Gold", "Platinum", "Bronze", "Copper",
    "Off White", "Charcoal", "Ivory",
}

# Color family pairs that always clash (local — avoids circular import)
_BAD_ACC_COLOR_PAIRS = {
    frozenset({"Red",    "Pink"}),
    frozenset({"Red",    "Orange"}),
    frozenset({"Purple", "Orange"}),
    frozenset({"Yellow", "Purple"}),
    frozenset({"Green",  "Red"}),
}


def _accessory_color_score(outfit: dict[str, dict]) -> float:
    """Return a flat score adjustment (−8 to +6) for accessory color harmony.

    Accessories are NOT included in ratio-based scoring (color/style scores)
    because that would dilute scores when more items are present.
    Instead, each accessory gets an independent flat adjustment:

      Neutral color (Black, Silver, Gold, etc.) → 0   always appropriate
      Matches a core item's color family         → +2  intentional, looks good
      Clashes with a core item's color family    → −5  visually jarring

    Total is capped to [−8, +6].
    """
    # Build the set of non-neutral color families from core clothing
    core_families: set[str] = set()
    for slot, item in outfit.items():
        if slot in _CORE_CATEGORIES:
            color = (item.get("color") or "").strip()
            if color:
                family = COLOR_TO_FAMILY.get(color, "Neutral")
                if family != "Neutral":
                    core_families.add(family)

    adjustment = 0.0
    for slot, item in outfit.items():
        if slot not in _ACCESSORY_SLOTS_SET:
            continue

        acc_color = (item.get("color") or "").strip()
        if not acc_color:
            continue

        # Neutral accessory — always fine, no adjustment
        if acc_color in _NEUTRAL_ACCESSORY_COLORS:
            continue

        acc_family = COLOR_TO_FAMILY.get(acc_color, "Neutral")
        if acc_family == "Neutral":
            continue

        # Check for clashes against each core color family
        clashes = any(
            frozenset({acc_family, cf}) in _BAD_ACC_COLOR_PAIRS
            for cf in core_families
        )

        if clashes:
            adjustment -= 5.0          # Clashing color — penalise
        elif acc_family in core_families:
            adjustment += 2.0          # Matches outfit color — reward

    return max(-8.0, min(6.0, adjustment))


# ──────────────────────────────────────────────────
# Final Combined Score
# ──────────────────────────────────────────────────

def score_outfit(
    outfit: dict[str, dict],
    event: dict | None = None,
    weather: dict | None = None,
    event_priority: bool = False,
) -> float:
    """Compute the final outfit score (0-100).

    Args:
        outfit:         Dict of category -> wardrobe item dict.
        event:          Optional event dict with 'formality', 'activity_level', etc.
        weather:        Optional weather dict with 'temp', 'condition', etc.
        event_priority: When True (used for event outfit assignment), the event-fit
                        dimension receives a much higher weight so the correct
                        formality/activity always dominates over pure aesthetics.

    Normal weights:        color=35%, style=30%, event=15%, weather=20%
    Event-priority weights: color=20%, style=15%, event=50%, weather=15%

    Returns:
        Score from 0 to 100.
    """
    color     = _color_score(outfit)
    style     = _style_score(outfit)
    event_s   = _event_score(outfit, event)
    weather_s = _weather_score(outfit, weather, event)

    coherence = _combo_coherence_penalty(outfit)
    variety   = _color_variety_score(outfit)
    bonus     = _completeness_bonus(outfit)
    acc_color = _accessory_color_score(outfit)

    if event_priority and event:
        # Event-priority mode: event fit dominates so the right formality always wins
        w_color, w_style, w_event, w_weather = 0.20, 0.15, 0.50, 0.15
    else:
        w_color  = WEIGHTS["color"]
        w_style  = WEIGHTS["style"]
        w_event  = WEIGHTS["event"]
        w_weather = WEIGHTS["weather"]

    weighted = (
        color * variety * w_color
        + style * w_style
        + event_s * w_event
        + weather_s * w_weather
        + bonus
    )

    return round(weighted * coherence * 100 + acc_color, 1)


def get_score_breakdown(
    outfit: dict[str, dict],
    event: dict | None = None,
    weather: dict | None = None,
    event_priority: bool = False,
) -> dict:
    """Get detailed score breakdown for an outfit."""
    return {
        "color_harmony":           round(_color_score(outfit) * 100, 1),
        "style_consistency":       round(_style_score(outfit) * 100, 1),
        "event_fit":               round(_event_score(outfit, event) * 100, 1),
        "weather_fit":             round(_weather_score(outfit, weather, event) * 100, 1),
        "accessory_color_harmony": round(_accessory_color_score(outfit), 1),
        "total":                   score_outfit(outfit, event, weather, event_priority),
    }
