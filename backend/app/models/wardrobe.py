"""StyleAI — Wardrobe Item Schemas."""

from pydantic import BaseModel
from typing import Optional
from datetime import datetime


class ClothingAttributes(BaseModel):
    """AI-extracted attributes from clothing image."""
    category: str                           # Tops, Bottoms, Dresses, Shoes, Jackets, Accessories
    subcategory: str = ""                   # e.g. T-Shirt, Jeans, Sneakers, Football Boots (AI predicted)
    color: str                              # Closest named color (e.g. "Navy Blue") — for fallback only
    color_rgb: Optional[list[int]] = None  # Detected RGB value [R, G, B] — primary color representation
    style: str = ""                         # Casual, Formal, Sporty, Streetwear, Bohemian, Minimalist
    confidence: float = 0.0
    image_embedding: Optional[list[float]] = None  # 512-dim Fashion-CLIP embedding for compatibility model


class WardrobeItem(BaseModel):
    id: str
    user_id: str
    name: str
    category: str              # Tops, Bottoms, Dresses, Shoes, Jackets, Accessories
    subcategory: str = ""      # e.g. T-Shirt, Jeans, Sneakers, Football Boots …
    color: str                              # Closest named color — for display fallback
    color_rgb: Optional[list[int]] = None  # Detected RGB [R, G, B] — used for color harmony scoring
    style: str = ""
    description: str = ""     # Auto-generated template description (e.g. "A casual plain navy blue T-shirt")
    image_url: str = ""
    image_embedding: Optional[list[float]] = None  # 512-dim Fashion-CLIP embedding for ML compatibility scoring
    created_at: datetime = datetime.now()


class WardrobeItemUpdate(BaseModel):
    name: Optional[str] = None
    category: Optional[str] = None
    subcategory: Optional[str] = None
    color: Optional[str] = None
    style: Optional[str] = None
    description: Optional[str] = None


class WardrobeUploadResponse(BaseModel):
    item: WardrobeItem
    attributes: ClothingAttributes
    message: str = "Item added to wardrobe"
