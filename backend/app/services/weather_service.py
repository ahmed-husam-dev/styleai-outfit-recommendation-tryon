"""StyleAI — Weather Service."""

import httpx
from app.config import get_settings


async def _resolve_city_name(lat: float, lon: float, owm_name: str) -> str:
    """Return a human-readable city name for the given coordinates.

    OpenWeatherMap often resolves coordinates to a sub-district (e.g. "Liuxia"
    instead of "Hangzhou").  We fix this by calling Nominatim reverse geocoding
    at zoom=6 (city level) with an English locale so we always get the proper
    city name in English (e.g. "Hangzhou" not "西湖区").

    Falls back to the OWM name if Nominatim is unreachable or returns nothing.
    """
    try:
        url = "https://nominatim.openstreetmap.org/reverse"
        params = {"lat": lat, "lon": lon, "format": "json", "zoom": 6}
        headers = {
            "User-Agent": "StyleAI/1.0 (graduation-project)",
            "Accept-Language": "en",
        }
        async with httpx.AsyncClient(timeout=httpx.Timeout(5.0)) as client:
            resp = await client.get(url, params=params, headers=headers)
        if resp.status_code == 200:
            addr = resp.json().get("address", {})
            # city > town > municipality > county — pick the first that exists
            city = (
                addr.get("city")
                or addr.get("town")
                or addr.get("municipality")
                or addr.get("county")
            )
            if city:
                # Strip trailing " City" / " Municipality" suffixes
                for suffix in (" City", " Municipality", " Prefecture"):
                    if city.endswith(suffix):
                        city = city[: -len(suffix)]
                        break
                return city
    except Exception:
        pass
    return owm_name  # graceful fallback


async def get_weather(lat: float, lon: float) -> dict:
    """Fetch current weather from OpenWeatherMap API."""
    settings = get_settings()
    url = "https://api.openweathermap.org/data/2.5/weather"
    params = {
        "lat": lat,
        "lon": lon,
        "appid": settings.weather_api_key,
        "units": "metric",
    }

    async with httpx.AsyncClient(timeout=httpx.Timeout(8.0)) as client:
        response = await client.get(url, params=params)
        response.raise_for_status()
        data = response.json()

    owm_name = data.get("name", "")
    city = await _resolve_city_name(lat, lon, owm_name)

    return {
        "temperature": data["main"]["temp"],
        "feels_like": data["main"]["feels_like"],
        "humidity": data["main"]["humidity"],
        "condition": data["weather"][0]["main"],
        "description": data["weather"][0]["description"],
        "wind_speed": data["wind"]["speed"],
        "icon": data["weather"][0]["icon"],
        "city": city,
    }
