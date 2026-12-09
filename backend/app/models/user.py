"""StyleAI — User & Profile Schemas."""
from __future__ import annotations

from pydantic import BaseModel
from typing import Optional


class UserCreate(BaseModel):
    email: str
    password: str


class UserLogin(BaseModel):
    email: str
    password: str


class UserProfile(BaseModel):
    user_id: str
    name: str = ""
    gender: str = ""
    height: float = 0.0
    weight: float = 0.0
    body_shape: str = ""
    skin_tone: str = ""
    style_preferences: list[str] = []
    measurement_unit: str = "metric"  # metric | imperial
    photo_url: str = ""


class UserProfileUpdate(BaseModel):
    name: Optional[str] = None
    gender: Optional[str] = None
    height: Optional[float] = None
    weight: Optional[float] = None
    body_shape: Optional[str] = None
    skin_tone: Optional[str] = None
    style_preferences: Optional[list[str]] = None
    measurement_unit: Optional[str] = None
    photo_url: Optional[str] = None
