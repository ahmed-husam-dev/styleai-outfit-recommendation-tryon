"""StyleAI — Wardrobe API Routes.

Core endpoint: POST /wardrobe/upload
- Receives clothing image
- Runs AI attribute extraction (category, color, texture, style)
- Saves item + image to Firebase
- Returns structured attributes
"""

from fastapi import APIRouter, UploadFile, File, Form, HTTPException, Query
from app.services import wardrobe_service
from app.models.wardrobe import WardrobeItemUpdate
from app.ai.clothing_recognition.model import ClothingRecognitionModel
from app.utils.storage import upload_image
from app.utils.description_generator import generate_description

router = APIRouter()

# Initialize AI model (loaded once)
_ai_model = ClothingRecognitionModel()


@router.post("/analyze")
async def analyze_clothing(
    gender: str = Form(""),
    image: UploadFile = File(...),
):
    """Step 1 — Analyze a clothing image with AI only.

    Does NOT upload to Storage or write to Firestore.
    Returns detected attributes + image_embedding only.
    The Flutter app displays the local image file during this step.
    """
    # 1. Read image bytes
    image_bytes = await image.read()

    # 2. AI attribute extraction only — no Storage, no Firestore
    attributes = _ai_model.predict(image_bytes)

    if attributes is None:
        raise HTTPException(
            status_code=400,
            detail="No clothing item detected. Please upload a clear photo of a clothing item."
        )

    # 3. Generate initial description (subcategory unknown at this stage)
    description = generate_description(
        category=attributes.category,
        color=attributes.color,
        style=attributes.style,
        gender=gender,
    )

    return {
        "status":      "success",
        "attributes":  attributes.model_dump(),
        "description": description,
    }


@router.post("/save")
async def save_clothing(
    user_id: str = Form(...),
    name: str = Form(...),
    category: str = Form(...),
    subcategory: str = Form(""),
    color: str = Form(""),
    color_rgb: str = Form(""),        # JSON string e.g. "[30,50,120]"
    style: str = Form(""),
    description: str = Form(""),
    image_embedding: str = Form(""),  # JSON string of float list
    image: UploadFile = File(...),    # original image — bg removal + Storage upload happens here
):
    """Step 2 — Save a clothing item to Firestore after user confirms.

    Called only when the user taps Save:
    1. Remove background from the image
    2. Upload to Firebase Storage
    3. Write item document to Firestore
    """
    import json
    from app.models.wardrobe import ClothingAttributes

    # 1. Remove background
    image_bytes = await image.read()
    try:
        from rembg import remove as remove_bg
        clean_bytes = remove_bg(image_bytes)
    except Exception:
        clean_bytes = image_bytes

    # 2. Upload to Firebase Storage
    image_url = upload_image(user_id, clean_bytes, image.filename)

    # 3. Parse color_rgb
    rgb = None
    if color_rgb:
        try:
            rgb = json.loads(color_rgb)
        except Exception:
            rgb = None

    # 4. Parse image_embedding
    embedding = None
    if image_embedding:
        try:
            embedding = json.loads(image_embedding)
        except Exception:
            embedding = None

    attributes = ClothingAttributes(
        category=category,
        subcategory=subcategory,
        color=color,
        color_rgb=rgb,
        style=style,
        image_embedding=embedding,
    )

    # 5. Save to Firestore
    item = wardrobe_service.add_item(user_id, name, attributes, image_url, description)

    return {
        "status": "success",
        "item":   item.model_dump(),
    }


@router.get("/{user_id}")
async def get_wardrobe(user_id: str):
    """Get all wardrobe items for a user."""
    items = wardrobe_service.get_items(user_id)
    return {"items": items, "count": len(items)}


@router.get("/{user_id}/{item_id}")
async def get_item(user_id: str, item_id: str):
    """Get a single wardrobe item."""
    item = wardrobe_service.get_item(user_id, item_id)
    if not item:
        raise HTTPException(status_code=404, detail="Item not found")
    return item


@router.put("/{user_id}/{item_id}")
async def update_item(user_id: str, item_id: str, update: WardrobeItemUpdate):
    """Update a wardrobe item."""
    data = update.model_dump(exclude_none=True)
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")
    result = wardrobe_service.update_item(user_id, item_id, data)
    return {"status": "success", "updated": result}


@router.delete("/{user_id}/{item_id}")
async def delete_item(
    user_id: str,
    item_id: str,
    image_url: str = Query(default=""),
):
    """Remove a wardrobe item and its Storage image.

    Pass ?image_url=... to delete the Storage file directly without a
    Firestore round-trip (avoids race condition where Flutter deletes
    the Firestore doc before this endpoint runs).
    """
    wardrobe_service.delete_item(user_id, item_id, image_url=image_url)
    return {"status": "success", "message": "Item removed"}
