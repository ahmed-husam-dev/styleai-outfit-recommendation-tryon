"""StyleAI — Hybrid Recommendation Engine (v2).

Combines four scoring layers with body profile adjustments:

1. ML Layer (40%) — Trained compatibility model (pairwise + outfit-level)
2. Rule Layer (40%) — Color harmony, style, weather, event, texture,
   seasonal awareness, trend bonuses
3. Preference Layer (20%) — User preferences + learned feedback
4. Body Profile — Small ±5 point adjustment based on shape/skin/height

Pipeline:
1. Load user's wardrobe items
2. Generate all valid outfit combinations
3. Pre-filter bad combos (style conflicts, color clashes, pattern overload)
4. Score each outfit using hybrid 40/40/20 formula + body adjustments
5. Diversify ranking (avoid near-duplicate outfits in top results)
6. Rank and return top outfits
7. Assign outfits to events based on formality + weather
8. Detect missing wardrobe categories
9. Check wardrobe essentials and suggest missing items
"""

from __future__ import annotations
import os
import uuid
import hashlib

from app.ai.recommendation.outfit_generator import (
    generate_outfits,
    detect_missing_categories,
    attach_contextual_accessories,
    attach_discover_accessories,
    build_accessory_slots,
)
from app.ai.recommendation.scoring import (
    score_outfit, get_score_breakdown, effective_style,
    FORMALITY_TO_STYLE,
)
from app.ai.recommendation.trends import trend_score
from app.ai.recommendation.seasonal import seasonal_score, get_season
from app.ai.recommendation.compatibility_model import CompatibilityPredictor
from app.ai.recommendation.outfit_filter import filter_outfits
from app.ai.recommendation.body_profile import body_profile_adjustment
from app.ai.recommendation.user_preferences import (
    preference_score,
    feedback_score,
)
from app.ai.recommendation.essentials import check_essentials
from app.config import get_settings


# ── Hybrid scoring weights ──
# After retraining compatibility model with Fashion-CLIP embeddings,
# consider raising WEIGHT_ML to 0.45 and lowering WEIGHT_RULES to 0.35.
WEIGHT_ML = 0.40         # Trained compatibility model (pairwise + outfit-level)
WEIGHT_RULES = 0.40      # Rule-based scoring (color, style, weather, event, texture)
WEIGHT_PREFERENCES = 0.20  # User preferences + learned feedback

# Maximum outfits to return — set high to show all valid outfits
TOP_N = 500

# Global model instance (lazy loaded)
_compatibility_model: CompatibilityPredictor | None = None


def _get_compatibility_model() -> CompatibilityPredictor:
    """Lazy-load the compatibility model."""
    global _compatibility_model
    if _compatibility_model is None:
        settings = get_settings()
        model_path = os.path.join(settings.model_dir, "compatibility_model.pt")
        _compatibility_model = CompatibilityPredictor(model_path)
    return _compatibility_model


def recommend(
    wardrobe_items: list[dict],
    user_profile: dict | None = None,
    event: dict | None = None,
    weather: dict | None = None,
    events: list[dict] | None = None,
    worn_outfits: list[dict] | None = None,
) -> dict:
    """Generate ranked outfit recommendations using hybrid scoring.

    Args:
        wardrobe_items: User's wardrobe items (list of dicts with
                       id, category, color, style, texture, image_url).
        user_profile: Optional user profile dict with style_preferences,
                     body_shape, skin_tone, gender, height, etc.
        event: Optional single event dict with formality, activity_level, etc.
        weather: Optional weather dict with temp, condition, humidity.
        events: Optional list of events to assign outfits to.
        worn_outfits: Optional list of recently worn outfit records
                      [{item_ids: [...], worn_date: "YYYY-MM-DD"}, ...].
                      Outfits whose item set matches a record are excluded
                      from event assignments for the next 7 days.

    Returns:
        {
            "outfits": [...],
            "event_outfits": {event_name: outfit, ...},
            "missing_items": [...],
            "missing_essentials": [...],
            "essentials": {...},
        }
    """
    gender = (user_profile or {}).get("gender", "women")
    user_id = (user_profile or {}).get("user_id")

    if not wardrobe_items:
        return {
            "outfits": [],
            "event_outfits": {},
            "missing_items": ["Tops", "Bottoms", "Shoes"],
            "missing_essentials": [],
            "essentials": check_essentials([], gender),
        }

    # 1. Generate valid combinations
    raw_outfits = generate_outfits(wardrobe_items)

    if not raw_outfits:
        return {
            "outfits": [],
            "event_outfits": {},
            "missing_items": detect_missing_categories(wardrobe_items),
            "missing_essentials": [],
            "essentials": check_essentials(wardrobe_items, gender),
        }

    # 2. Pre-filter bad combinations
    filtered_outfits = filter_outfits(raw_outfits)

    # If filtering removed everything, fall back to unfiltered
    if not filtered_outfits:
        filtered_outfits = raw_outfits

    # Load ML model
    compat_model = _get_compatibility_model()

    # 3. Score each outfit with hybrid 40/40/20 approach
    scored = _score_outfits(
        filtered_outfits, compat_model, event, weather, user_profile, user_id
    )

    # 4. Rank by score (highest first)
    scored.sort(key=lambda x: x["score"], reverse=True)

    # 5. Deduplicate similar outfits
    unique = _deduplicate(scored)

    print(f"[ENGINE] raw={len(raw_outfits)} → filtered={len(filtered_outfits)} → scored={len(scored)} → unique={len(unique)}")

    # 6. Return all unique outfits sorted by score (no cap)
    # diversify_outfits is skipped — all valid outfits are shown, highest score first
    diverse = unique

    # Strip internal refs
    for outfit in diverse:
        outfit.pop("_outfit_ref", None)

    # Attach style-based accessories for Discover
    # These are picked purely from the outfit's dominant style — no weather
    # or event dependency — so they are always relevant regardless of conditions.
    _discover_acc_slots = build_accessory_slots(wardrobe_items)
    if _discover_acc_slots:
        for outfit in diverse:
            outfit["items"] = attach_discover_accessories(
                outfit["items"], _discover_acc_slots
            )

    # 7. Assign outfits to events
    # Build worn-outfit fingerprints (clothing base only — no shoes/accessories)
    # so the engine can exclude recently-worn outfit combinations.
    # Using clothing base means shoe/accessory variants don't prevent a match.
    _BASE_CATS = {"Tops", "Bottoms", "Dresses", "Jackets"}
    _wardrobe_cat: dict[str, str] = {
        w.get("id", ""): w.get("category", "")
        for w in (wardrobe_items or [])
        if w.get("id", "")
    }
    worn_fingerprints: set[frozenset] = set()
    if worn_outfits:
        for wo in worn_outfits:
            all_ids = [i for i in (wo.get("item_ids") or []) if i]
            # Filter to clothing-base categories only when wardrobe lookup is available;
            # fall back to all IDs if none of them are found in the wardrobe dict.
            base_ids = [
                i for i in all_ids
                if _wardrobe_cat.get(i, "") in _BASE_CATS
            ]
            fp_ids = base_ids if base_ids else all_ids
            if fp_ids:
                worn_fingerprints.add(frozenset(fp_ids))

    event_outfits = {}
    if events:
        event_outfits = _assign_outfits_to_events(
            filtered_outfits, compat_model, events, weather, user_profile, user_id,
            wardrobe_items=wardrobe_items,
            worn_fingerprints=worn_fingerprints,
        )

    # 8. Check wardrobe essentials
    essentials = check_essentials(wardrobe_items, gender)

    # 9. Build missing items list
    missing_categories = detect_missing_categories(wardrobe_items)
    missing_essentials_names = [
        f"{e['name']} ({e['category']})"
        for e in essentials["missing_must_haves"]
    ]

    return {
        "outfits": diverse,
        "event_outfits": event_outfits,
        "missing_items": missing_categories,
        "missing_essentials": missing_essentials_names,
        "essentials": essentials,
    }


def _score_outfits(
    raw_outfits: list[dict],
    compat_model: CompatibilityPredictor,
    event: dict | None,
    weather: dict | None,
    user_profile: dict | None,
    user_id: str | None = None,
    event_priority: bool = False,
) -> list[dict]:
    """Score a list of outfits using the hybrid 40/40/20 approach.

    Formula:
        Final Score = ML_weight * ML_Score
                    + Rules_weight * Rule_Score
                    + Pref_weight * Preference_Score
                    + body_adjustment
                    + feedback_adjustment

    When event_priority=True (used for event assignment), the rule-based
    score (which includes event formality matching) gets a higher weight
    so the right formality dominates.
    """
    # When assigning to a specific event, boost rules weight
    if event_priority and event:
        w_ml, w_rules, w_pref = 0.20, 0.60, 0.20
    else:
        w_ml, w_rules, w_pref = WEIGHT_ML, WEIGHT_RULES, WEIGHT_PREFERENCES

    # Detect current season
    season = get_season()

    # Core clothing slots only — accessories are not understood by the ML model
    # (trained on clothing images) and degrade its compatibility predictions.
    _ML_CORE_SLOTS = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}

    scored = []
    for outfit in raw_outfits:
        items_list = list(outfit.values())

        # ── Layer 1: ML Compatibility Score (0-100) ──
        # Only pass core clothing items — accessories confuse the model.
        core_items = [v for k, v in outfit.items() if k in _ML_CORE_SLOTS]
        if compat_model.is_loaded:
            ml_score = compat_model.predict_outfit(core_items) * 100
        else:
            ml_score = 50.0

        # ── Layer 2: Rule-Based Score (0-100) ──
        # Pass event_priority so the event-fit dimension gets a higher weight
        # when assigning outfits to specific events.
        rule_score = score_outfit(outfit, event, weather, event_priority=event_priority)

        # Add trend bonus (0-10 → scaled to 0-20 contribution)
        # Use core items only — accessories don't carry trend signals
        trend_bonus = trend_score(core_items, season)
        rule_score = min(100.0, rule_score + trend_bonus * 2)

        # Add seasonal adjustment (-5 to +5)
        season_adj = seasonal_score(outfit, season)
        rule_score = max(0.0, min(100.0, rule_score + season_adj))

        # ── Layer 3: Preference Score (0-100) ──
        pref_score = preference_score(outfit, user_profile)

        # ── Combine: weighted average ──
        if compat_model.is_loaded:
            combined = (
                ml_score * w_ml
                + rule_score * w_rules
                + pref_score * w_pref
            )
        else:
            # Without ML model: redistribute to rules 60% + preferences 40%
            combined = rule_score * 0.60 + pref_score * 0.40

        # ── Body profile adjustment (±5 points) ──
        body_adj = body_profile_adjustment(outfit, user_profile)
        combined += body_adj

        # ── Feedback learning adjustment (±15 points) ──
        fb_adj = feedback_score(outfit, user_id)
        combined += fb_adj

        # Clamp to 0-100
        final_score = max(0.0, min(100.0, combined))

        # Determine dominant style
        style = _dominant_style(outfit)

        # Collect item details for response
        items = []
        for category, item in outfit.items():
            items.append({
                "id": item.get("id", ""),
                "category": category,
                "name": item.get("name", ""),
                "color": item.get("color", ""),
                "style": item.get("style", ""),
                "image_url": item.get("image_url", ""),
            })

        breakdown = get_score_breakdown(outfit, event, weather, event_priority=event_priority)
        breakdown["ml_compatibility"] = round(ml_score, 1)
        breakdown["trend_bonus"] = round(trend_bonus, 1)
        breakdown["seasonal_adjustment"] = round(season_adj, 1)
        breakdown["preference_score"] = round(pref_score, 1)
        breakdown["body_adjustment"] = round(body_adj, 1)
        breakdown["feedback_adjustment"] = round(fb_adj, 1)
        breakdown["season"] = season

        # Deterministic outfit ID — stable across recommendation calls so
        # disliked outfits can be persisted and filtered client-side.
        _id_slots = {"Tops", "Bottoms", "Dresses", "Jackets", "Shoes"}
        _id_parts = sorted(
            item.get("id") or f"{cat}:{item.get('name', '')}:{item.get('color', '')}"
            for cat, item in outfit.items()
            if cat in _id_slots
        )
        outfit_id = hashlib.md5(":".join(_id_parts).encode()).hexdigest()[:20]

        scored.append({
            "id": outfit_id,
            "items": items,
            "score": round(final_score, 1),
            "style": style,
            "score_breakdown": breakdown,
            "_outfit_ref": outfit,
        })

    return scored


def _assign_outfits_to_events(
    raw_outfits: list[dict],
    compat_model: CompatibilityPredictor,
    events: list[dict],
    weather: dict | None,
    user_profile: dict | None,
    user_id: str | None = None,
    min_score: float = 55.0,
    wardrobe_items: list[dict] | None = None,
    worn_fingerprints: set | None = None,
) -> dict:
    """Assign outfit candidates to each event.

    Each event gets its own scoring pass using event_priority=True so
    formality + activity level dominate the ranking.

    Returns EVERY outfit that genuinely fits the event — quality-gated by
    min_score rather than capped by an arbitrary count.  The caller gets as
    many candidates as the wardrobe can produce above the quality threshold,
    which is exactly what the Flutter "Change" button should cycle through.

    Threshold rationale (event_priority=True, event weight = 50 %):
      • Sporty outfit for gym   → event_score ≈ 1.0  → contributes ~50 pts
      • Streetwear for gym      → event_score ≈ 0.75 → contributes ~37 pts
      • Casual/jeans for gym    → event_score ≈ 0.30 → contributes ~15 pts
      • min_score = 55 ensures casual-only outfits must have excellent colour
        & style harmony to squeeze in, while near-misses are cleanly cut off.

    Fallback: if no outfit clears the threshold the best-scoring outfit is
    returned anyway so the user always sees something (the app can prompt
    them to expand their wardrobe).

    Each candidate includes:
      - items        : outfit items list
      - score        : outfit score with the primary (best) shoe
      - shoe_options : alternative shoes for this clothing base (flat format)
      - event        : event name

    Candidates are de-duplicated by clothing base so every "Change" shows
    visibly different clothes.
    """
    _CLOTHING_SLOTS = {"Tops", "Bottoms", "Dresses", "Jackets"}
    _BASE_CATS_SET  = {"Tops", "Bottoms", "Dresses", "Jackets"}

    # Build accessory slot map once — shared across all events in this call
    accessory_by_slot: dict[str, list[dict]] = (
        build_accessory_slots(wardrobe_items) if wardrobe_items else {}
    )

    # Build item-id → category lookup once (used to build confirmed fingerprints)
    _item_cat: dict[str, str] = {
        w.get("id", ""): w.get("category", "")
        for w in (wardrobe_items or [])
        if w.get("id", "")
    }

    assignments: dict[str, list[dict]] = {}

    # Tracks the top clothing-base already assigned to a previous event so
    # subsequent events prefer a visually different outfit when possible.
    globally_assigned_bases: set[tuple] = set()

    for evt in events:
        event_id       = (evt.get("id") or "").strip()
        event_name     = evt.get("name", evt.get("title", "Event"))
        # Key results by event ID when available so two events with the same
        # title (e.g. "Meeting" ×2) each get their own independent candidate
        # list.  Falls back to event name when no ID is present (e.g. from the
        # /test endpoint which sends inline wardrobe items without event IDs).
        event_key      = event_id if event_id else event_name

        # Build the clothing-base fingerprint for this event's ALREADY-CONFIRMED
        # outfit (if any).  We exempt this fingerprint from the 7-day worn-outfit
        # exclusion below so the confirmed outfit stays in the candidate list after
        # an app restart — the user should always be able to see the outfit they
        # chose, not have it silently disappear because it's "recently worn".
        _confirmed_ids = evt.get("confirmed_outfit_ids") or []
        if _confirmed_ids:
            _conf_base = frozenset(
                i for i in _confirmed_ids
                if _item_cat.get(i, "") in _BASE_CATS_SET
            )
            event_confirmed_fp: frozenset | None = _conf_base if _conf_base else None
        else:
            event_confirmed_fp = None

        event_weather  = evt.get("weather", weather)
        activity_level = (evt.get("activity_level", "") or "").strip()
        formality      = (evt.get("formality", "Casual") or "Casual").strip()

        # Resolve temperature + condition for hard weather filters below
        _ew = event_weather or {}
        try:
            _temp = float(_ew.get("temp", _ew.get("temperature", 20)) or 20)
        except (TypeError, ValueError):
            _temp = 20.0
        try:
            _feels = float(_ew.get("feels_like", _temp) or _temp)
        except (TypeError, ValueError):
            _feels = _temp
        _cond = (_ew.get("condition", "") or "").lower()
        _desc = (_ew.get("description", "") or "").lower()
        _is_snowy    = "snow" in _cond or "sleet" in _cond or "blizzard" in _desc
        _is_stormy   = "thunderstorm" in _cond or "storm" in _desc
        _is_rainy    = any(k in _cond or k in _desc for k in ("rain", "drizzle", "shower", "mist"))
        _is_warm     = _feels > 25   # warm: no jackets, no heavy tops; shorts allowed
        _is_very_hot = _feels > 33   # very hot: extra restrictions

        # Resolve the ideal style for this event — formality is the primary
        # signal.  Activity level is NOT used to override formality: a Casual
        # event stays Casual even at High intensity; an Athletic event is
        # always Sporty regardless of activity level.
        ideal_style = FORMALITY_TO_STYLE.get(formality, "Casual")

        # Score every outfit for this event — event_priority boosts event-fit
        # weight to 50% so the right style/activity always wins.
        scored = _score_outfits(
            raw_outfits, compat_model, evt, event_weather, user_profile,
            user_id, event_priority=True,
        )
        scored.sort(key=lambda x: x["score"], reverse=True)

        # ── 1. Quality pool for clothing candidates ──────────────────────
        # Apply the event-style gate to ALL event types, not just Sporty.
        #   Sporty  → top AND bottom must both be Sporty/Streetwear
        #   Formal  → no jeans, sneakers, T-Shirts, sporty items
        #   Streetwear → no unambiguously formal items
        #   Others  → no hard gate; rely on scoring
        # Fall back to full ranked list only if the wardrobe has no items
        # that match the style (so the user always sees something).
        style_gated = [
            o for o in scored
            if _passes_event_style_gate(o["items"], ideal_style)
        ]
        pool_source = style_gated if style_gated else scored

        # Primary window: outfits within 25 pts of the best.
        # Guarantee: always include at least 5 unique scored outfits so the
        # Change button has real alternatives to cycle through.
        _GAP_FROM_BEST   = 25
        _MIN_CANDIDATES  = 5      # never fewer than this many outfits in pool
        top_score        = pool_source[0]["score"] if pool_source else 0.0
        effective_min    = max(min_score, top_score - _GAP_FROM_BEST)
        quality_pool     = [o for o in pool_source if o["score"] >= effective_min]

        # If the pool is still too small, extend to top-N from pool_source.
        if len(quality_pool) < _MIN_CANDIDATES and len(pool_source) > len(quality_pool):
            quality_pool = pool_source[:_MIN_CANDIDATES]

        # ── 2. Shoe alternative pool ─────────────────────────────────────
        # Shoe options are based purely on how well each shoe pairs with the
        # clothing base — colour harmony, style compatibility, texture match.
        # The scoring system already encodes all of this; no hard-coded event
        # style rules are needed here.
        #
        # We simply collect every shoe whose outfit combo clears a minimum
        # score floor.  The score naturally handles the rest:
        #   • Oxfords with a formal blazer → high score  → shown
        #   • Converse with a formal blazer → low score  → filtered out
        #   • Sneakers with gym shorts      → high score → shown
        #   • Oxfords with gym shorts       → low score  → filtered out
        #
        # _SHOE_MIN = 50 keeps only shoes that pair reasonably well with the
        # clothing base, while excluding genuine mismatches.
        _SHOE_MIN   = 50
        shoe_source = [o for o in scored if o["score"] >= _SHOE_MIN]

        seen_clothing_bases: set[tuple] = set()
        candidates: list[dict] = []

        for outfit_data in quality_pool:
            # ── Hard rules for High Activity events ──────────────────────
            if activity_level == "High":
                skip = False
                for item in outfit_data["items"]:
                    cat     = item.get("category", "")
                    texture = (item.get("texture", "") or "").lower()
                    name    = (item.get("name",    "") or "").lower()
                    if cat == "Jackets":
                        skip = True; break
                    if cat == "Bottoms" and (
                        texture == "denim" or "jean" in name or "denim" in name
                    ):
                        skip = True; break
                if skip:
                    continue

            # ── Hard weather filters (apply to ALL events) ───────────────
            # The scoring system penalises wrong-weather items, but for
            # extreme temperatures we add hard gates so they never surface
            # even if colour harmony keeps the score artificially high.
            _weather_skip = False
            for item in outfit_data["items"]:
                cat     = item.get("category", "")
                name_lc = (item.get("name", "") or "").lower()
                texture = (item.get("texture", "") or "").lower()

                # Shorts rule:
                #   ✅ Always allowed when it's HOT (> 25 °C feels-like)
                #   ✅ Always allowed for Sporty events (gym / indoor sport)
                #   ❌ Blocked for everything else (cold/mild weather, non-sporty)
                #   ❌ Never allowed in a blizzard or thunderstorm (even sporty)
                if cat == "Bottoms" and (
                    "short" in name_lc
                    or (item.get("subcategory", "") or "").lower() == "shorts"
                ):
                    if _is_snowy or _is_stormy:
                        _weather_skip = True; break
                    if not _is_warm and ideal_style != "Sporty":
                        _weather_skip = True; break

                # Warm (> 25 °C feels-like): no jackets of any kind.
                # At 26 °C+ a jacket is uncomfortable — never recommend one.
                if _is_warm and cat == "Jackets":
                    _weather_skip = True; break

                # Warm (> 25 °C): no heavy knit or wool tops either
                if _is_warm and cat in ("Tops", "Dresses"):
                    heavy_name = any(k in name_lc for k in (
                        "sweatshirt", "hoodie", "sweater", "pullover",
                        "jumper", "thermal", "fleece",
                    ))
                    heavy_tex = any(k in texture for k in ("wool", "fleece", "cashmere"))
                    if heavy_name or heavy_tex:
                        _weather_skip = True; break

            if _weather_skip:
                continue

            # ── Skip outfits worn within the last 7 days ─────────────────
            # Compare only clothing-base categories (Tops/Bottoms/Dresses/
            # Jackets) so accessory and shoe variants don't prevent a match.
            # Exception: never skip this event's own confirmed outfit — it
            # must always remain in the candidate list so the app can show
            # it after an app restart (even though it was "worn" on confirmation).
            if worn_fingerprints:
                outfit_fp = frozenset(
                    item.get("id", "").strip()
                    for item in outfit_data["items"]
                    if item.get("id", "").strip()
                    and item.get("category", "") in _BASE_CATS_SET
                )
                if (outfit_fp
                        and outfit_fp in worn_fingerprints
                        and outfit_fp != event_confirmed_fp):
                    continue

            # ── Build clothing-base fingerprint ──
            clothing_key_parts: list[str] = []
            for item in outfit_data["items"]:
                cat     = item["category"]
                item_id = item.get("id", "").strip()
                fp      = item_id or (
                    f"{cat}:{item.get('name', '')}:{item.get('color', '')}"
                )
                if cat in _CLOTHING_SLOTS:
                    clothing_key_parts.append(fp)

            clothing_key = tuple(sorted(clothing_key_parts))

            # Skip duplicate clothing bases
            if clothing_key in seen_clothing_bases:
                continue
            seen_clothing_bases.add(clothing_key)

            result = {k: v for k, v in outfit_data.items() if k != "_outfit_ref"}
            result["event"]          = event_name
            result["_clothing_key"]  = clothing_key  # stripped before returning

            # ── Collect shoe alternatives ────────────────────────────────
            # Find every shoe in shoe_source that shares the same clothing
            # base.  The score already encodes colour + style compatibility,
            # so no extra filtering is needed — good pairings float to the
            # top, bad ones were already excluded by the _SHOE_MIN floor.
            shoe_options: dict[str, dict] = {}
            for other in shoe_source:
                other_parts: list[str] = []
                shoe_item: dict | None = None

                for item in other["items"]:
                    cat     = item["category"]
                    item_id = item.get("id", "").strip()
                    fp      = item_id or (
                        f"{cat}:{item.get('name', '')}:{item.get('color', '')}"
                    )
                    if cat in _CLOTHING_SLOTS:
                        other_parts.append(fp)
                    elif cat == "Shoes":
                        shoe_item = item

                if tuple(sorted(other_parts)) != clothing_key or not shoe_item:
                    continue

                shoe_fp = shoe_item.get("id", "").strip() or (
                    f"{shoe_item.get('name', '')}:{shoe_item.get('color', '')}"
                )
                if shoe_fp not in shoe_options:
                    shoe_options[shoe_fp] = {
                        "id":        shoe_item.get("id", ""),
                        "name":      shoe_item.get("name", ""),
                        "color":     shoe_item.get("color", ""),
                        "image_url": shoe_item.get("image_url", ""),
                        "score":     other["score"],
                    }

            result["shoe_options"] = sorted(
                shoe_options.values(),
                key=lambda x: x["score"],
                reverse=True,
            )

            # Attach weather- and event-driven accessories (Sunglasses, Cap/Hat,
            # Scarf, Gloves, Tie, Pocket Square, Belt, Backpack) based on context.
            if accessory_by_slot:
                result["items"] = attach_contextual_accessories(
                    result["items"], accessory_by_slot, evt, event_weather
                )

            candidates.append(result)

        # ── Fallback: always return at least the best available outfit ──
        # Two cases handled here:
        #   1. Nothing cleared the quality threshold (very limited wardrobe)
        #   2. Every candidate was excluded by the worn-outfit filter
        #      → show ALL quality_pool outfits anyway so the user always
        #        has options; they'll see slightly repeated looks but never
        #        a blank "no outfits" screen.
        if not candidates:
            fallback_pool = quality_pool if quality_pool else scored
            for outfit_data in fallback_pool:
                if activity_level == "High":
                    bad = False
                    for item in outfit_data["items"]:
                        cat     = item.get("category", "")
                        texture = (item.get("texture", "") or "").lower()
                        name    = (item.get("name",    "") or "").lower()
                        if cat == "Jackets":
                            bad = True; break
                        if cat == "Bottoms" and (
                            texture == "denim" or "jean" in name or "denim" in name
                        ):
                            bad = True; break
                    if bad:
                        continue
                result = {k: v for k, v in outfit_data.items() if k != "_outfit_ref"}
                result["event"]        = event_name
                result["shoe_options"] = []
                if accessory_by_slot:
                    result["items"] = attach_contextual_accessories(
                        result["items"], accessory_by_slot, evt, event_weather
                    )
                candidates.append(result)
            # If still nothing (e.g. entire wardrobe is jackets + denim), pick the absolute best
            if not candidates and scored:
                result = {k: v for k, v in scored[0].items() if k != "_outfit_ref"}
                result["event"]        = event_name
                result["shoe_options"] = []
                candidates.append(result)

        # ── Cross-event variety: prefer a fresh clothing base ────────────
        # If the top candidate's base was already given to a previous event,
        # promote the first candidate whose base is new — so each event in
        # the list shows visibly different clothes.
        # Falls back to the existing top if no fresh alternative exists.
        if candidates and globally_assigned_bases:
            top_key = candidates[0].get("_clothing_key")
            if top_key in globally_assigned_bases:
                fresh = next(
                    (c for c in candidates
                     if c.get("_clothing_key") not in globally_assigned_bases),
                    None,
                )
                if fresh:
                    candidates = [fresh] + [c for c in candidates if c is not fresh]

        # Record this event's top base so later events can avoid it
        if candidates:
            top_key = candidates[0].get("_clothing_key")
            if top_key:
                globally_assigned_bases.add(top_key)

        # Strip internal key before handing off to Flutter.
        # Use event_key (ID when available, name otherwise) so the Flutter
        # app can look up candidates by event ID rather than title.
        assignments[event_key] = [
            {k: v for k, v in c.items() if k != "_clothing_key"}
            for c in candidates
        ]

    return assignments


def _dominant_style(outfit: dict[str, dict]) -> str:
    """Determine the dominant style of an outfit using effective styles."""
    styles = [effective_style(item) for item in outfit.values()]
    if not styles:
        return "Casual"
    counts: dict[str, int] = {}
    for s in styles:
        counts[s] = counts.get(s, 0) + 1
    return max(counts, key=counts.get)


# ── Subcategory sets used by the event-style gate ────────────────────────────

# Tops that are unambiguously NON-sporty (casual/everyday wear).
# A graphic T-Shirt or Hoodie should never count as a sporty top for gym events.
_CASUAL_TOP_SUBCATS: frozenset = frozenset({
    "T-Shirt", "Shirt", "Polo", "Blouse", "Sweater",
    "Hoodie",  "Turtleneck", "Vest",
})

# Subcategories that are clearly inappropriate for Formal events.
_CASUAL_BLOCKED_AT_FORMAL: frozenset = frozenset({
    "T-Shirt", "Jeans", "Sneakers", "Joggers", "Tracksuit Bottoms",
    "Compression Pants", "Sports Top", "Sports Bra", "Sweatpants",
    "Hoodie", "Shorts",
})

# Styles that are incompatible with Formal events.
_ANTI_FORMAL_STYLES: frozenset = frozenset({"Sporty", "Streetwear", "Bohemian"})

# Styles that are incompatible with Streetwear events (too stiff/formal).
_ANTI_STREETWEAR_STYLES: frozenset = frozenset({"Formal"})


def _passes_event_style_gate(items: list[dict], ideal_style: str) -> bool:
    """Hard style gate — enforces that outfit items suit the event formality.

    Called once per outfit BEFORE the quality-pool window so that off-style
    outfits never appear regardless of how high their colour-harmony score is.

    Rules by ideal_style
    ────────────────────
    Sporty  — TOP must be Sporty/Streetwear AND BOTTOM must be Sporty/
              Streetwear.  A generic T-Shirt top makes the outfit fail even
              when paired with sporty joggers.  A sporty jacket (Track Jacket)
              counts as the top signal.

    Formal  — Hard-blocks casual/sporty subcategories (Jeans, Sneakers, T-Shirt,
              Joggers, Hoodie, Shorts …) and any item whose effective_style is
              Sporty, Streetwear, or Bohemian.

    Streetwear — Blocks outfits where a core item is unambiguously Formal
                 (e.g. Oxford suit trousers + dress shoes).

    Casual / Minimalist / Bohemian — No hard gate; rely on the scoring system
              which already penalises off-style items through event_fit weight.

    Fallback — If the outfit has NO tops and NO bottoms (accessories-only edge
               case) it is allowed through so there is always something to show.
    """
    _SPORTY = {"Sporty", "Streetwear"}

    tops    = [i for i in items if i.get("category") == "Tops"]
    bottoms = [i for i in items if i.get("category") == "Bottoms"]
    dresses = [i for i in items if i.get("category") == "Dresses"]
    jackets = [i for i in items if i.get("category") == "Jackets"]

    # ── Sporty gate ───────────────────────────────────────────────────────────
    if ideal_style == "Sporty":
        # A sporty dress covers both top and bottom
        if dresses:
            return any(effective_style(i) in _SPORTY for i in dresses)

        # Top must be Sporty/Streetwear.
        # A T-Shirt, Shirt, Hoodie etc. is NEVER considered sporty here even
        # if CLIP mis-tagged it as "Sporty" — the subcategory wins.
        top_is_sporty = False
        for item in tops:
            subcat = (item.get("subcategory", "") or "")
            if subcat in _CASUAL_TOP_SUBCATS:
                continue          # this top cannot contribute a sporty vote
            if effective_style(item) in _SPORTY:
                top_is_sporty = True
                break
        # A sporty jacket (Track Jacket → "Sporty") can substitute as top signal
        if not top_is_sporty:
            for item in jackets:
                if effective_style(item) in _SPORTY:
                    top_is_sporty = True
                    break

        # Bottom must be Sporty/Streetwear
        bottom_is_sporty = any(effective_style(i) in _SPORTY for i in bottoms)

        return top_is_sporty and bottom_is_sporty

    # ── Formal gate ───────────────────────────────────────────────────────────
    elif ideal_style == "Formal":
        for item in items:
            cat    = (item.get("category",    "") or "")
            subcat = (item.get("subcategory", "") or "")
            style  = effective_style(item)
            if cat not in ("Tops", "Bottoms", "Dresses", "Shoes", "Jackets"):
                continue
            # Hard-block casual/sporty subcategories at formal events
            if subcat in _CASUAL_BLOCKED_AT_FORMAL:
                return False
            # Hard-block sporty/streetwear/bohemian styles at formal events
            if style in _ANTI_FORMAL_STYLES:
                return False
        return True

    # ── Streetwear gate ───────────────────────────────────────────────────────
    elif ideal_style == "Streetwear":
        for item in items:
            cat   = (item.get("category", "") or "")
            style = effective_style(item)
            # Block outfits where core clothing is unambiguously formal
            if cat in ("Tops", "Bottoms", "Shoes") and style in _ANTI_STREETWEAR_STYLES:
                return False
        return True

    # ── Casual / Minimalist / Bohemian ────────────────────────────────────────
    # No hard gate — the scoring system (event_priority=True) already
    # penalises off-style items heavily enough for these relaxed formalities.
    return True


def _deduplicate(scored_outfits: list[dict]) -> list[dict]:
    """Group outfits by clothing items only; collect compatible shoes as alternatives.

    What makes two outfit cards "the same"?
    ─────────────────────────────────────
    The clothing: Tops + Bottoms + Dresses + Jackets.
    Accessories are deterministic (same wardrobe → same accessories for the same
    clothing base), so they carry no extra identity information.
    Shoes are the selectable dimension — collected as ``shoe_options``.

    Effect on outfit count
    ──────────────────────
    The generator produces three variants per clothing base:
      V1  clothing + accessories          (higher score)
      V2  clothing + jacket + accessories (higher score)
      V3  clothing only                   (lower score — variety fallback)

    Under this key all three variants land in the same group; only the
    highest-scoring one (always V1/V2 because accessories boost the score)
    is kept.  Result: one card per distinct clothing combination, each
    carrying all compatible shoes as a selector row.

    Uses item ID when available; falls back to (category:name:color) fingerprint
    so items with empty IDs don't all collapse to the same key.
    """
    # Only these slots define "which outfit is this?" — accessories & shoes are excluded
    _CLOTHING_SLOTS = {"Tops", "Bottoms", "Dresses", "Jackets"}

    groups: dict[tuple, dict] = {}        # group_key → best scored outfit
    group_shoes: dict[tuple, dict] = {}   # group_key → {shoe_id: shoe_option}

    for outfit in scored_outfits:
        group_keys: list[str] = []
        shoe_item: dict | None = None

        for item in outfit["items"]:
            cat = item["category"]
            if cat == "Shoes":
                shoe_item = item
            elif cat in _CLOTHING_SLOTS:
                item_id = item.get("id", "").strip()
                if item_id:
                    group_keys.append(item_id)
                else:
                    group_keys.append(
                        f"{cat}:{item.get('name', '')}:{item.get('color', '')}"
                    )
            # Accessories are intentionally excluded from the group key

        group_key = tuple(sorted(group_keys))

        # Collect shoe option for this group (deduplicated by shoe ID/fingerprint)
        # Flat format: {id, name, color, image_url, score, …}
        # Both Discover and HomeScreen read shoe options with this flat structure.
        if shoe_item:
            if group_key not in group_shoes:
                group_shoes[group_key] = {}
            shoe_id = shoe_item.get("id", "").strip() or \
                      f"{shoe_item.get('name', '')}:{shoe_item.get('color', '')}"
            if shoe_id not in group_shoes[group_key]:
                group_shoes[group_key][shoe_id] = {
                    "id":        shoe_item.get("id", ""),
                    "name":      shoe_item.get("name", ""),
                    "color":     shoe_item.get("color", ""),
                    "image_url": shoe_item.get("image_url", ""),
                    "score":     outfit["score"],
                }

        # Keep the highest-scoring outfit per group (accessories variant wins over bare base)
        if group_key not in groups or outfit["score"] > groups[group_key]["score"]:
            groups[group_key] = outfit

    result = []
    for group_key, outfit in groups.items():
        # Attach shoe options sorted best-first (index 0 = primary shoe)
        shoes = sorted(
            group_shoes.get(group_key, {}).values(),
            key=lambda x: x["score"],
            reverse=True,
        )
        outfit["shoe_options"] = shoes
        result.append(outfit)

    # Re-sort because dict insertion order ≠ score order
    result.sort(key=lambda x: x["score"], reverse=True)
    return result
