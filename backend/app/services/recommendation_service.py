from __future__ import annotations
"""StyleAI — Outfit Recommendation Service.

Bridges the API layer with the recommendation engine.
Loads wardrobe items, user profile, and event context,
then delegates to the engine for scoring and ranking.
"""

from typing import Optional
from app.models.outfit import RecommendRequest
from app.ai.recommendation.engine import recommend


async def generate_recommendations(
    request: RecommendRequest,
    wardrobe_items: Optional[list] = None,
    user_profile: Optional[dict] = None,
    event: Optional[dict] = None,
    events: Optional[list] = None,
) -> dict:
    """Generate outfit recommendations for a user.

    Args:
        request: RecommendRequest with user_id, event_id, weather.
        wardrobe_items: Pre-loaded wardrobe items (if None, returns empty).
        user_profile: Pre-loaded user profile dict (gender, styles, body shape…).
        event: Pre-loaded event dict.

    Returns:
        Dict with 'outfits', 'missing_items', 'external_suggestions'.
    """
    items = wardrobe_items or []
    weather = request.weather

    # Ensure user_id is available inside the engine for session tracking
    if user_profile is None:
        user_profile = {"user_id": request.user_id}
    elif "user_id" not in user_profile:
        user_profile = {**user_profile, "user_id": request.user_id}

    result = recommend(
        wardrobe_items=items,
        user_profile=user_profile,
        event=event,
        events=events,
        weather=weather,
    )

    return {
        "outfits": result["outfits"],
        "missing_items": result["missing_items"],
        "external_suggestions": [],
    }
