"""StyleAI — Recommendation API Routes."""

from fastapi import APIRouter
from pydantic import BaseModel
from typing import Optional

from app.models.outfit import RecommendRequest
from app.services import recommendation_service
from app.ai.recommendation.engine import recommend, _get_compatibility_model
from app.ai.recommendation.essentials import check_essentials
from app.ai.recommendation.scoring import score_outfit, effective_style, STYLE_COMPAT
from app.ai.recommendation.trends import trend_score
from app.ai.recommendation.seasonal import seasonal_score, get_season
from app.ai.recommendation.body_profile import body_profile_adjustment
from app.ai.recommendation.user_preferences import preference_score, feedback_score

router = APIRouter()


@router.post("/outfit")
async def recommend_outfit(request: RecommendRequest):
    """Generate outfit recommendations.

    Inputs: user_id, optional event_id, optional weather data.
    Returns: ranked outfits with scores, missing items, essentials.
    """
    from app.services import wardrobe_service, event_service
    from app.db.repository import FirestoreRepository

    wardrobe_items = wardrobe_service.get_items(request.user_id)
    print(f"[RECOMMEND] user={request.user_id} | wardrobe={len(wardrobe_items)} items")
    if wardrobe_items:
        categories = {}
        for item in wardrobe_items:
            cat = item.get("category", "unknown")
            categories[cat] = categories.get(cat, 0) + 1
            has_id = bool(item.get("id", "").strip())
        print(f"[RECOMMEND] categories={categories} | ids_present={has_id}")

    # Load user profile (gender, style preferences, body shape, skin tone)
    # Flutter stores profile fields in the root users/{uid} document using camelCase.
    user_profile = None
    try:
        _user_repo = FirestoreRepository("users")
        profile_data = _user_repo.get(request.user_id)
        if profile_data:
            user_profile = {
                "user_id":           request.user_id,
                "gender":            profile_data.get("gender", ""),
                "body_shape":        profile_data.get("bodyShape", ""),
                "skin_tone":         profile_data.get("skinColor", ""),
                "style_preferences": profile_data.get("stylePreferences", []),
                "height":            profile_data.get("height", 0),
            }
    except Exception:
        pass  # Non-fatal — engine falls back to defaults

    # Load event(s) — single event_id takes priority; list from Flutter comes via request.events
    event = None
    events_list = None

    if request.events:
        events_list = request.events
    elif request.event_id:
        event = event_service.get_event(request.user_id, request.event_id)
        if event:
            events_list = [event]

    result = await recommendation_service.generate_recommendations(
        request=request,
        wardrobe_items=wardrobe_items,
        user_profile=user_profile,
        event=event,
        events=events_list,
    )
    return {"status": "success", **result}


# ──────────────────────────────────────────────────
# Rate custom outfit endpoint
# ──────────────────────────────────────────────────

class RateOutfitRequest(BaseModel):
    """Rate a user-assembled custom outfit."""
    user_id: str
    items: list[dict]   # Each item: {id, name, category, subcategory, color, style, ...}
    weather: Optional[dict] = None
    event:   Optional[dict] = None


@router.post("/rate-outfit")
async def rate_custom_outfit(request: RateOutfitRequest):
    """Score a custom outfit assembled by the user from their wardrobe.

    Loads full item details from Firestore so the score uses the same
    rich data as the Discover recommendation engine, ensuring consistency.

    Example request body:
    {
        "user_id": "abc123",
        "items": [
            {"id": "item1", "category": "Tops"},
            {"id": "item2", "category": "Bottoms"},
            {"id": "item3", "category": "Shoes"}
        ]
    }
    """
    if not request.items:
        return {"status": "error", "message": "No items provided"}

    # Load full wardrobe from Firestore and index by ID
    from app.services import wardrobe_service
    try:
        full_wardrobe = wardrobe_service.get_items(request.user_id)
        wardrobe_by_id = {item["id"]: item for item in full_wardrobe if item.get("id")}
    except Exception:
        wardrobe_by_id = {}

    # Build category → full item dict
    # Fall back to the Flutter-provided data if Firestore lookup misses
    outfit: dict[str, dict] = {}
    for item in request.items:
        item_id  = item.get("id", "")
        category = item.get("category", "").strip()
        if not category:
            continue
        full_item = wardrobe_by_id.get(item_id, item)  # prefer Firestore data
        outfit[category] = full_item

    if not outfit:
        return {"status": "error", "message": "No valid items with categories"}

    # ── Load user profile for preference + body scoring ──
    user_profile = None
    try:
        from app.db.repository import FirestoreRepository
        _user_repo = FirestoreRepository("users")
        profile_data = _user_repo.get(request.user_id)
        if profile_data:
            user_profile = {
                "user_id":           request.user_id,
                "gender":            profile_data.get("gender", ""),
                "body_shape":        profile_data.get("bodyShape", ""),
                "skin_tone":         profile_data.get("skinColor", ""),
                "style_preferences": profile_data.get("stylePreferences", []),
                "height":            profile_data.get("height", 0),
            }
    except Exception:
        pass

    season = get_season()
    _ML_CORE_SLOTS = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}

    # ── Layer 1: ML compatibility ──
    try:
        compat_model = _get_compatibility_model()
        core_items = [v for k, v in outfit.items() if k in _ML_CORE_SLOTS]
        ml_score = compat_model.predict_outfit(core_items) * 100 if compat_model.is_loaded else 50.0
    except Exception:
        ml_score = 50.0

    # ── Layer 2: Rule-based score + trend + seasonal ──
    rule_score = score_outfit(outfit, event=request.event, weather=request.weather)
    try:
        core_items = [v for k, v in outfit.items() if k in _ML_CORE_SLOTS]
        rule_score = min(100.0, rule_score + trend_score(core_items, season) * 2)
        rule_score = max(0.0, min(100.0, rule_score + seasonal_score(outfit, season)))
    except Exception:
        pass

    # ── Layer 3: Preference score ──
    try:
        pref_score = preference_score(outfit, user_profile) if user_profile else 50.0
    except Exception:
        pref_score = 50.0

    # ── Combine (same weights as Discover engine) ──
    WEIGHT_ML, WEIGHT_RULES, WEIGHT_PREF = 0.40, 0.40, 0.20
    try:
        compat_model = _get_compatibility_model()
        if compat_model.is_loaded:
            combined = ml_score * WEIGHT_ML + rule_score * WEIGHT_RULES + pref_score * WEIGHT_PREF
        else:
            combined = rule_score * 0.60 + pref_score * 0.40
    except Exception:
        combined = rule_score * 0.60 + pref_score * 0.40

    # ── Body profile adjustment (±5) ──
    try:
        combined += body_profile_adjustment(outfit, user_profile)
    except Exception:
        pass

    # ── Feedback learning adjustment (±15) ──
    try:
        combined += feedback_score(outfit, request.user_id)
    except Exception:
        pass

    # ── Style clash detection ──
    # Check core clothing items only (accessories don't define style clashes)
    _CLASH_CORE = {"Tops", "Bottoms", "Dresses", "Shoes", "Jackets"}
    core_styles = [
        (slot, effective_style(item))
        for slot, item in outfit.items()
        if slot in _CLASH_CORE
    ]

    worst_compat = 1.0
    worst_pair = None
    for i in range(len(core_styles)):
        for j in range(i + 1, len(core_styles)):
            sa = core_styles[i][1]
            sb = core_styles[j][1]
            compat = STYLE_COMPAT.get((sa, sb), STYLE_COMPAT.get((sb, sa), 0.5))
            if compat < worst_compat:
                worst_compat = compat
                worst_pair = (sa, sb)

    # Apply explicit penalty on top of the rule-based style penalty
    # so the final score clearly reflects the clash even when color/ML are good.
    style_clash_feedback = None
    if worst_pair is not None:
        if worst_compat == 0.0:
            combined -= 20.0
            style_clash_feedback = (
                f"{worst_pair[0]} and {worst_pair[1]} styles are incompatible — "
                f"this is a fashion mismatch. Keep all items in the same style "
                f"for a cohesive look."
            )
        elif worst_compat <= 0.20:
            combined -= 12.0
            style_clash_feedback = (
                f"{worst_pair[0]} and {worst_pair[1]} styles clash — "
                f"they rarely work together. Try replacing one item "
                f"to achieve a more consistent look."
            )
        elif worst_compat <= 0.35:
            combined -= 6.0
            style_clash_feedback = (
                f"{worst_pair[0]} and {worst_pair[1]} styles are a tricky mix — "
                f"this can work but usually looks better when all items share "
                f"the same style."
            )

    score_int = max(0, min(100, int(round(combined))))

    # ── Dominant style ──
    styles = [effective_style(item) for item in outfit.values()]
    style_counts: dict[str, int] = {}
    for s in styles:
        style_counts[s] = style_counts.get(s, 0) + 1
    style = max(style_counts, key=style_counts.get) if style_counts else "Casual"

    # ── Feedback text ──
    if style_clash_feedback:
        feedback = style_clash_feedback
    elif score_int >= 85:
        feedback = "Excellent combination — colors and styles work beautifully together."
    elif score_int >= 70:
        feedback = "Solid outfit choice with good style consistency."
    elif score_int >= 55:
        feedback = "Decent look — consider swapping one item for a better match."
    else:
        feedback = "The pieces clash a bit — try matching styles or colors more closely."

    return {
        "status":   "success",
        "score":    score_int,
        "style":    style,
        "feedback": feedback,
    }


# ──────────────────────────────────────────────────
# Test endpoint — works without Firebase
# ──────────────────────────────────────────────────

class TestRecommendRequest(BaseModel):
    """Test request with inline wardrobe items (no Firebase needed)."""
    wardrobe_items: list[dict]
    event: Optional[dict] = None
    events: Optional[list[dict]] = None
    weather: Optional[dict] = None
    style_preferences: list[str] = []
    gender: str = "women"


@router.post("/test")
async def test_recommend(request: TestRecommendRequest):
    """Test the recommendation engine with inline wardrobe data.

    Send wardrobe items directly — no user account or Firebase needed.

    Example request body:
    {
        "wardrobe_items": [
            {"id": "1", "category": "Tops", "color": "White", "style": "Casual", "texture": "Plain"},
            {"id": "2", "category": "Bottoms", "color": "Blue", "style": "Casual", "texture": "Plain"},
            {"id": "3", "category": "Shoes", "color": "White", "style": "Casual", "texture": "Plain"}
        ],
        "event": {"formality": "Casual"},
        "events": [
            {"name": "Job Interview", "formality": "Formal"},
            {"name": "Weekend Brunch", "formality": "Casual"}
        ],
        "weather": {"temp": 22, "condition": "Clear"},
        "gender": "women"
    }
    """
    profile = {"gender": request.gender}
    if request.style_preferences:
        profile["style_preferences"] = request.style_preferences

    result = recommend(
        wardrobe_items=request.wardrobe_items,
        user_profile=profile,
        event=request.event,
        weather=request.weather,
        events=request.events,
    )

    return {
        "status": "success",
        "total_outfits": len(result["outfits"]),
        **result,
    }


# ──────────────────────────────────────────────────
# Essentials check endpoint
# ──────────────────────────────────────────────────

class EssentialsRequest(BaseModel):
    """Check wardrobe essentials."""
    wardrobe_items:    list[dict]
    gender:            str       = "women"
    style_preferences: list[str] = []


@router.post("/essentials")
async def wardrobe_essentials(request: EssentialsRequest):
    """Check which wardrobe essentials the user is missing.

    Returns must-have and recommended items based on:
      • The user's gender (men / women base list)
      • The user's style preferences (Casual | Formal | Sporty |
        Streetwear | Bohemian | Minimalist) — each matching tag appends
        targeted style-specific essentials on top of the base list.

    Example request body:
    {
        "wardrobe_items": [
            {"id": "1", "category": "Tops", "color": "White", "style": "Casual"},
            {"id": "2", "category": "Bottoms", "color": "Blue", "style": "Casual"}
        ],
        "gender": "men",
        "style_preferences": ["Streetwear", "Sporty"]
    }
    """
    result = check_essentials(
        request.wardrobe_items,
        request.gender,
        request.style_preferences,
    )
    return {
        "status": "success",
        **result,
    }


# ──────────────────────────────────────────────────
# Event-based outfit assignment endpoint
# ──────────────────────────────────────────────────

class EventOutfitRequest(BaseModel):
    """Assign outfits to multiple events."""
    user_id: Optional[str] = None   # used to load full profile from Firestore
    wardrobe_items: list[dict]
    events: list[dict]
    weather: Optional[dict] = None
    style_preferences: list[str] = []
    gender: str = "women"


@router.post("/event-outfits")
async def event_outfits(request: EventOutfitRequest):
    """Assign the best outfit to each event using the same full scoring
    pipeline as Discover — loads user profile from Firestore when user_id
    is provided so scores are consistent across both screens.
    """
    # ── Load full user profile (same logic as /outfit endpoint) ──
    user_profile: dict = {"gender": request.gender}
    if request.style_preferences:
        user_profile["style_preferences"] = request.style_preferences

    if request.user_id:
        try:
            from app.db.repository import FirestoreRepository
            _user_repo = FirestoreRepository("users")
            profile_data = _user_repo.get(request.user_id)
            if profile_data:
                user_profile = {
                    "user_id":           request.user_id,
                    "gender":            profile_data.get("gender", request.gender),
                    "body_shape":        profile_data.get("bodyShape", ""),
                    "skin_tone":         profile_data.get("skinColor", ""),
                    "style_preferences": profile_data.get("stylePreferences", []),
                    "height":            profile_data.get("height", 0),
                }
        except Exception:
            user_profile["user_id"] = request.user_id

    # Load recent worn outfits so engine can exclude already-worn combos
    worn_outfits: list[dict] = []
    if request.user_id:
        try:
            from datetime import datetime, timezone, timedelta
            _users_repo = FirestoreRepository("users")
            # Exclude outfits worn within the last 7 days (strictly).
            # Using days=6 with >= means: worn on Day 0 → excluded Days 0–6
            # → available again on Day 7 (exactly one week later).
            since = (datetime.now(timezone.utc) - timedelta(days=6)).date().isoformat()
            all_worn = _users_repo.list_sub(request.user_id, "worn_outfits")
            worn_outfits = [w for w in all_worn if (w.get("worn_date") or "") >= since]
        except Exception:
            pass  # Non-fatal — degrade gracefully

    result = recommend(
        wardrobe_items=request.wardrobe_items,
        user_profile=user_profile,
        weather=request.weather,
        events=request.events,
        worn_outfits=worn_outfits,
    )

    event_outfits = result["event_outfits"]
    # event_outfits is now {event_name: [candidate1, candidate2, ...]}
    # Count only events that have at least one candidate.
    assigned = sum(1 for v in event_outfits.values() if v)
    return {
        "status":          "success",
        "event_outfits":   event_outfits,
        "total_events":    len(request.events),
        "assigned_events": assigned,
    }


# ── SerpAPI key — get yours free at https://serpapi.com (100 searches/month) ──
# Uses engine=amazon → results are 100% Amazon products with direct amazon.com links
from app.config import get_settings
SERPAPI_KEY = get_settings().serpapi_key


@router.get("/external")
async def suggest_external(item_name: str, gender: str = "men", limit: int = 5):
    """Search Amazon for a missing wardrobe item and return real products.

    Uses SerpAPI's Amazon engine — all results are Amazon products with
    direct amazon.com/dp/... links, real images, prices, ratings & Prime badge.

    Example:
        GET /recommendations/external?item_name=Navy+Blazer&gender=men&limit=5
    """
    import httpx

    query = f"{item_name} {gender}"

    # ── Guard: key not configured ──
    if not SERPAPI_KEY or SERPAPI_KEY == "YOUR_SERPAPI_KEY_HERE":
        return {
            "status":   "error",
            "message":  "SerpAPI key not configured. Get a free key at https://serpapi.com",
            "products": [],
        }

    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                "https://serpapi.com/search",
                params={
                    "engine":  "amazon",        # ← Amazon-only results
                    "k":       query,            # Amazon uses "k" not "q"
                    "api_key": SERPAPI_KEY,
                    "amazon_domain": "amazon.com",
                },
            )
            response.raise_for_status()
            data = response.json()

        import re

        def _clean_amazon_url(raw_url: str, asin: str) -> str:
            """Return a clean amazon.com/dp/ASIN URL.

            SerpAPI sometimes returns sponsored sspa/click URLs.
            We extract the ASIN and build a clean direct link instead.
            """
            # Prefer ASIN field (cleanest)
            if asin:
                return f"https://www.amazon.com/dp/{asin}"
            # Extract ASIN from any URL that contains /dp/XXXXXXXXXX
            m = re.search(r"/dp/([A-Z0-9]{10})", raw_url)
            if m:
                return f"https://www.amazon.com/dp/{m.group(1)}"
            # Fallback: use the raw URL (sspa links still redirect correctly)
            return raw_url

        products = []
        for p in data.get("organic_results", []):
            if len(products) >= limit:
                break

            title     = p.get("title", "")
            # Amazon price can be nested: {"raw": "$19.99", "value": 19.99}
            price_obj = p.get("price") or {}
            price     = price_obj.get("raw") if isinstance(price_obj, dict) else str(price_obj)
            price     = price or "N/A"
            image_url = p.get("thumbnail", "")
            asin      = p.get("asin", "")
            raw_url   = p.get("link", "")
            url       = _clean_amazon_url(raw_url, asin)
            rating    = str(p.get("rating", "0"))
            reviews   = str(p.get("reviews", "0"))
            is_prime  = p.get("is_prime", False)

            # Skip if missing critical fields
            if not image_url or not url:
                continue

            products.append({
                "title":       title,
                "price":       price,
                "image_url":   image_url,
                "url":         url,
                "rating":      rating,
                "num_ratings": reviews,
                "is_prime":    is_prime,
                "source":      "Amazon",
            })

        return {
            "status":    "success",
            "item_name": item_name,
            "query":     query,
            "products":  products,
        }

    except httpx.HTTPStatusError as e:
        return {
            "status":   "error",
            "message":  f"Amazon search failed: {e.response.status_code}",
            "products": [],
        }
    except Exception as e:
        return {
            "status":   "error",
            "message":  str(e),
            "products": [],
        }


# ──────────────────────────────────────────────────
# Feedback endpoint
# ──────────────────────────────────────────────────

class FeedbackRequest(BaseModel):
    """Record a like or dislike for an outfit."""
    user_id:      str
    outfit_items: list[dict]   # Each item: {id, category, name, color, style, ...}
    liked:        bool         # True = saved/liked, False = disliked


@router.post("/feedback")
async def record_outfit_feedback(request: FeedbackRequest):
    """Record user feedback (like / dislike) for an outfit.

    Called when:
      - User taps 'Save'        → liked=True
      - User taps 'Not for me'  → liked=False

    Feedback is persisted to disk and used by the recommendation engine
    to personalise future rankings via fingerprint-based similarity matching.
    """
    from app.ai.recommendation.user_preferences import record_feedback

    # Reconstruct the outfit dict expected by record_feedback:
    # { slot/category: item_dict, ... }
    outfit: dict[str, dict] = {}
    for item in request.outfit_items:
        slot = item.get("category", "")
        if slot:
            outfit[slot] = item

    if not outfit:
        return {"status": "error", "message": "No valid outfit items provided"}

    try:
        record_feedback(request.user_id, outfit, request.liked)
        action = "liked" if request.liked else "disliked"
        return {"status": "success", "action": action}
    except Exception as e:
        return {"status": "error", "message": str(e)}


@router.get("/taobao-search-url")
async def taobao_search_url(item_name: str, gender: str = "men"):
    """Return a direct Taobao search URL for an item.

    Since Taobao's API requires Chinese business registration,
    this returns a ready-to-open search URL.

    Example:
        GET /recommendations/taobao-search-url?item_name=White+T-Shirt&gender=men
    """
    from urllib.parse import quote
    query = f"{item_name} {gender}"
    url = f"https://s.taobao.com/search?q={quote(query)}"
    return {"url": url, "query": query}
