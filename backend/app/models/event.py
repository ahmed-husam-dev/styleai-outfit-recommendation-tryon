"""StyleAI — Event Schemas."""

from pydantic import BaseModel
from typing import Optional
from datetime import datetime


class EventCreate(BaseModel):
    title: str
    date: datetime
    start_time: str        # "09:00"
    end_time: str          # "10:00"
    formality: str = "Casual"
    activity_level: str = "Low"
    environment: str = "Indoor"
    dress_code: str = ""


class EventModel(BaseModel):
    id: str
    user_id: str
    title: str
    date: datetime
    start_time: str
    end_time: str
    formality: str = "Casual"
    activity_level: str = "Low"
    environment: str = "Indoor"
    dress_code: str = ""
    recommended_outfit_id: Optional[str] = None


class EventUpdate(BaseModel):
    title: Optional[str] = None
    date: Optional[datetime] = None
    start_time: Optional[str] = None
    end_time: Optional[str] = None
    formality: Optional[str] = None
    activity_level: Optional[str] = None
    environment: Optional[str] = None
    dress_code: Optional[str] = None
    confirmed_outfit_ids: Optional[list[str]] = None


class ConfirmOutfitRequest(BaseModel):
    """Store the outfit the user confirmed wearing to this event."""
    item_ids: list[str]        # all wardrobe item IDs in the confirmed outfit (sorted)
    score:    Optional[float] = None  # AI score (0-100) — persisted so edit screen shows it
