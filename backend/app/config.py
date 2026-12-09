"""StyleAI Backend — Configuration."""

from pydantic_settings import BaseSettings
from functools import lru_cache


class Settings(BaseSettings):
    """Application settings loaded from .env file."""

    # Firebase
    firebase_credentials_path: str = "firebase-credentials.json"
    firebase_storage_bucket: str = ""

    # Replicate — used for IDM-VTON (primary try-on engine)
    replicate_api_key: str = ""

    # FASHN.ai (virtual try-on — fallback when HF Space is unreachable)
    fashn_api_key: str = ""

    # HuggingFace token — authenticated ZeroGPU quota for IDM-VTON Space
    # Free token from https://huggingface.co/settings/tokens (Read access)
    hf_token: str = ""

    # IDM-VTON HuggingFace Space URL (your duplicate with fixed torch version)
    # Default: https://husam2003-idm-vton.hf.space
    hf_space_url: str = ""

    # Weather
    weather_api_key: str = ""

    # SerpAPI (shopping suggestions for wardrobe gaps)
    serpapi_key: str = ""

    # Server
    host: str = "0.0.0.0"
    port: int = 8000
    debug: bool = True

    # ML
    model_dir: str = "models"

    class Config:
        env_file = ".env"
        env_file_encoding = "utf-8"
        extra = "ignore"


@lru_cache()
def get_settings() -> Settings:
    return Settings()
