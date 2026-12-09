"""StyleAI Backend — FastAPI Entry Point.

Hybrid mobile-server architecture backend.
Handles: clothing recognition, outfit recommendation,
3D virtual try-on, and Firebase database management.
"""

import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import get_settings
from app.api import auth, users, wardrobe, events, recommendations, weather, tryon

# ── Show INFO+ logs from our own app modules in the uvicorn terminal ──
logging.basicConfig(
    level=logging.INFO,
    format="%(levelname)s  [%(name)s]  %(message)s",
)

settings = get_settings()

app = FastAPI(
    title="StyleAI Backend",
    description="AI-Based Smart Outfit Recommendation & 3D Virtual Try-On",
    version="1.0.0",
)

# CORS — allow Flutter app to connect
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Register API routers ──
app.include_router(auth.router, prefix="/auth", tags=["Authentication"])
app.include_router(users.router, prefix="/users", tags=["Users"])
app.include_router(wardrobe.router, prefix="/wardrobe", tags=["Wardrobe"])
app.include_router(events.router, prefix="/events", tags=["Events"])
app.include_router(recommendations.router, prefix="/recommendations", tags=["Recommendations"])
app.include_router(weather.router, prefix="/weather", tags=["Weather"])
app.include_router(tryon.router, prefix="/tryon", tags=["Virtual Try-On"])


@app.on_event("startup")
async def _warmup_firestore():
    """Warm up the Firestore gRPC connection at startup.

    Fires a cheap no-op query so the persistent gRPC channel is established
    before the first real request arrives, preventing the cold-start 503.
    """
    import asyncio
    try:
        from app.db.firebase import get_firestore
        db = get_firestore()
        # Lightweight ping: list at most 1 document from a known collection
        await asyncio.get_event_loop().run_in_executor(
            None,
            lambda: list(db.collection("users").limit(1).stream()),
        )
        logging.getLogger(__name__).info("Firestore gRPC connection warmed up ✓")
    except Exception as exc:
        logging.getLogger(__name__).warning(f"Firestore warmup skipped: {exc}")


@app.get("/health", tags=["Health"])
@app.get("/", tags=["Health"])
async def health_check():
    return {"status": "ok", "service": "StyleAI Backend", "version": "1.0.0"}


# ── Test-only endpoint (no Firebase needed) ──
from fastapi import UploadFile, File

_test_model = None

@app.post("/test/recognize", tags=["Test"])
async def test_recognize(image: UploadFile = File(...)):
    """Test AI recognition only — no Firebase, no auth.

    Upload any clothing image and get back all detected attributes.
    """
    global _test_model
    if _test_model is None:
        from app.ai.clothing_recognition.model import ClothingRecognitionModel
        _test_model = ClothingRecognitionModel()

    image_bytes = await image.read()
    attributes = _test_model.predict(image_bytes)

    if attributes is None:
        return {"status": "rejected", "message": "Not recognized as a clothing item"}

    return {
        "status": "success",
        "attributes": {
            "category":    attributes.category,
            "subcategory": attributes.subcategory,
            "color":       attributes.color,
            "style":       attributes.style,
            "confidence":  f"{attributes.confidence * 100:.1f}%",
        }
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "main:app",
        host=settings.host,
        port=settings.port,
        reload=settings.debug,
    )
