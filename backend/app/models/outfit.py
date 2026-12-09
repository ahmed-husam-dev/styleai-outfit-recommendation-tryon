"""StyleAI — Outfit & Recommendation Schemas."""
from __future__ import annotations

from pydantic import BaseModel
from typing import Optional


class OutfitRecommendation(BaseModel):
    id: str
    user_id: str
    item_ids: list[str]         # wardrobe item IDs in this outfit
    style: str = ""             # Overall style label
    score: float = 0.0          # Compatibility score 0-100
    is_saved: bool = False
    is_favorite: bool = False


class RecommendRequest(BaseModel):
    user_id: str
    event_id: Optional[str] = None         # Single event ID (legacy)
    events:   Optional[list[dict]] = None  # Upcoming events for multi-assignment
    weather:  Optional[dict] = None        # { temp, condition, humidity }


class RecommendResponse(BaseModel):
    outfits: list[OutfitRecommendation]
    missing_items: list[dict] = []       # Categories user is missing
    external_suggestions: list[dict] = []  # Products to buy


class ExternalItem(BaseModel):
    id: str
    product_name: str
    category: str
    color: str
    brand: str = ""
    price: float = 0.0
    image_url: str = ""
    purchase_url: str = ""
    reason: str = ""           # "Why we recommend this"
