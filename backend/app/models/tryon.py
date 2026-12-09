"""StyleAI — 2D Virtual Try-On Models (IDM-VTON via Replicate)."""

from pydantic import BaseModel
from typing import List, Optional


class TryOnApplyRequest(BaseModel):
    user_id:          str
    garment_image_url: str
    category:         str = ""
    item_description: str = ""


class TryOnApplyResponse(BaseModel):
    status:     str            # "success" | "error" | "timeout"
    result_url: Optional[str] = None
    message:    str = ""


class OutfitItem(BaseModel):
    image_url:   str
    category:    str = ""
    description: str = ""


class OutfitTryOnRequest(BaseModel):
    user_id: str
    items:   List[OutfitItem]


class OutfitTryOnResponse(BaseModel):
    status:          str
    result_url:      Optional[str] = None
    card_items:      List[dict] = []
    steps_completed: int = 0
    message:         str = ""
