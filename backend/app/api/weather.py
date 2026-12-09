"""StyleAI — Weather API Routes."""

from fastapi import APIRouter, HTTPException
from app.services import weather_service

router = APIRouter()


@router.get("/")
async def get_weather(lat: float, lon: float):
    """Get current weather for a location.

    Used by the recommendation engine for context-aware outfit suggestions.
    """
    try:
        data = await weather_service.get_weather(lat, lon)
        return {"status": "success", "weather": data}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Weather fetch failed: {e}")
