"""StyleAI — User Profile API Routes."""

import logging

from fastapi import APIRouter, HTTPException, UploadFile, File
from pydantic import BaseModel
from typing import Optional
from app.models.user import UserProfile, UserProfileUpdate
from app.db.repository import FirestoreRepository
from app.utils.storage import upload_face_image, upload_body_image, _delete_folder
from app.db.firebase import get_storage_bucket

logger = logging.getLogger(__name__)

router = APIRouter()
_repo = FirestoreRepository("users")


@router.get("/{user_id}/profile", response_model=UserProfile)
async def get_profile(user_id: str):
    """Get user profile."""
    profile = _repo.get_from_sub(user_id, "profile", "data")
    if not profile:
        # Return default profile
        return UserProfile(user_id=user_id)
    return UserProfile(user_id=user_id, **profile)


@router.put("/{user_id}/profile")
async def update_profile(user_id: str, update: UserProfileUpdate):
    """Update user profile."""
    data = update.model_dump(exclude_none=True)
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")

    _repo.create_in_sub(user_id, "profile", "data", data)
    return {"status": "success", "updated": list(data.keys())}


@router.post("/{user_id}/face")
async def upload_face(
    user_id: str,
    image: UploadFile = File(...),
):
    """Upload user face image, extract skin color, save to profile.

    Returns:
        face_image_url: public Firebase Storage URL
        skin_color: hex color string e.g. "#E8C4A0"
        skin_rgb: [R, G, B] values
    """
    from PIL import Image
    import io

    image_bytes = await image.read()

    # ── Upload to Firebase Storage ──
    face_url = upload_face_image(user_id, image_bytes, image.filename or "face.jpg")

    # ── Extract dominant skin tone using PIL ──
    skin_hex = "#C68642"   # default medium skin tone fallback
    skin_rgb = [198, 134, 66]

    try:
        img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
        # Crop to center 50% to focus on face/skin area
        w, h = img.size
        cx, cy = w // 4, h // 4
        face_crop = img.crop((cx, cy, w - cx, h - cy))
        face_crop = face_crop.resize((50, 50))   # small for speed

        # Collect pixels, filter to skin-tone range (warm hue, mid brightness)
        pixels = list(face_crop.getdata())
        skin_pixels = [
            p for p in pixels
            if p[0] > 60 and p[1] > 40 and p[2] > 20   # not too dark
            and p[0] > p[2]                              # red > blue (warm tone)
            and p[0] < 255 and p[1] < 220               # not washed out
        ]

        if skin_pixels:
            r = int(sum(p[0] for p in skin_pixels) / len(skin_pixels))
            g = int(sum(p[1] for p in skin_pixels) / len(skin_pixels))
            b = int(sum(p[2] for p in skin_pixels) / len(skin_pixels))
            skin_hex = f"#{r:02X}{g:02X}{b:02X}"
            skin_rgb = [r, g, b]
    except Exception:
        pass   # keep defaults

    # ── Save to Firestore — both camelCase (Flutter) and snake_case keys ──
    from app.db.firebase import get_firestore
    db = get_firestore()
    db.collection("users").document(user_id).set({
        "faceImageUrl":   face_url,   # camelCase — Flutter primary key
        "face_image_url": face_url,   # snake_case — backend / legacy key
        "skinColor":      skin_hex,
        "skin_color":     skin_hex,
        "skin_rgb":       skin_rgb,
        "hasPhoto":       True,
        "has_photo":      True,
    }, merge=True)

    return {
        "status":         "success",
        "face_image_url": face_url,
        "skin_color":     skin_hex,
        "skin_rgb":       skin_rgb,
    }


@router.post("/{user_id}/body")
async def upload_body(
    user_id: str,
    image: UploadFile = File(...),
):
    """Upload user full-body try-on photo, save URL to Firestore.

    The photo should show the full body (head to toe) standing upright.
    Used as the person image for IDM-VTON virtual try-on.

    Background removal pipeline
    ---------------------------
    1. rembg strips the background (returns RGBA PNG).
    2. We composite the person onto a plain white canvas and convert to JPEG.
    3. The clean white-background image is uploaded to Firebase Storage.

    A white background gives IDM-VTON a clean, unambiguous silhouette which
    significantly improves garment placement accuracy.

    Falls back to the original image if rembg fails for any reason.

    Returns:
        body_image_url: public Firebase Storage URL
    """
    import io
    import logging
    from PIL import Image

    log = logging.getLogger(__name__)
    image_bytes = await image.read()

    # ── Background removal → white canvas (done ONCE here at upload time) ─────
    #
    # Rules:
    #   1. Remove background with rembg (returns RGBA PNG).
    #   2. Composite the person onto a pure white canvas at THE EXACT SAME
    #      pixel dimensions as the original — no scaling, no cropping.
    #   3. Save as lossless PNG so IDM-VTON receives the sharpest possible image.
    #   4. If rembg fails for any reason, fall back to the original bytes so
    #      the upload always succeeds.
    #
    # The stored bodyImageUrl is therefore always the clean white-bg version.
    # The try-on service reads it directly — no further processing needed.

    processed_bytes = image_bytes          # fallback: use original if rembg fails
    try:
        from rembg import remove as rembg_remove

        # Record the exact original dimensions so we can guarantee no resize
        original_img  = Image.open(io.BytesIO(image_bytes))
        original_size = original_img.size   # (width, height) in pixels
        original_img.close()

        # rembg returns a PNG with transparency (RGBA)
        rgba_bytes = rembg_remove(image_bytes)
        person = Image.open(io.BytesIO(rgba_bytes)).convert("RGBA")

        # Safety: if rembg somehow changed the size, restore original dimensions
        if person.size != original_size:
            log.warning(
                "[Body] rembg changed size %s → %s for user %s — restoring original",
                person.size, original_size, user_id,
            )
            person = person.resize(original_size, Image.LANCZOS)

        # Paste onto a white canvas of the exact same size
        white = Image.new("RGBA", original_size, (255, 255, 255, 255))
        white.paste(person, mask=person.split()[3])   # alpha channel as mask

        buf = io.BytesIO()
        white.convert("RGB").save(buf, format="PNG", optimize=True)
        processed_bytes = buf.getvalue()

        log.info(
            "[Body] BG removed for user %s | size=%s | %d → %d bytes",
            user_id, original_size, len(image_bytes), len(processed_bytes),
        )

    except Exception as exc:
        log.warning("[Body] rembg failed for user %s — uploading original: %s",
                    user_id, exc)

    # ── Upload to Firebase Storage ─────────────────────────────────────────────
    body_url = upload_body_image(user_id, processed_bytes, image.filename or "body.jpg")

    # ── Persist URL to Firestore ───────────────────────────────────────────────
    from app.db.firebase import get_firestore
    db = get_firestore()
    db.collection("users").document(user_id).set({
        "bodyImageUrl":   body_url,   # camelCase — Flutter primary key
        "body_image_url": body_url,   # snake_case — backend key
    }, merge=True)

    return {
        "status":        "success",
        "body_image_url": body_url,
    }


@router.delete("/{user_id}/face")
async def delete_face_image(user_id: str):
    """Delete the user's face image from Firebase Storage and clear Firestore fields.

    Removes every blob under users/{user_id}/face/ then zeros-out the related
    Firestore fields so the Flutter app immediately shows no photo.
    """
    from app.db.firebase import get_firestore

    # 1. Delete every blob in the face folder (timestamp-named files)
    bucket = get_storage_bucket()
    _delete_folder(bucket, f"users/{user_id}/face/")

    # 2. Clear Firestore — both camelCase and snake_case keys
    db = get_firestore()
    db.collection("users").document(user_id).set({
        "faceImageUrl":   "",
        "face_image_url": "",
        "skinColor":      "",
        "skin_color":     "",
        "skin_rgb":       [],
        "hasPhoto":       False,
        "has_photo":      False,
    }, merge=True)

    logger.info("[Face] Deleted face image for user %s", user_id)
    return {"status": "success"}


@router.delete("/{user_id}/body")
async def delete_body_image(user_id: str):
    """Delete the user's body/try-on image from Firebase Storage and clear Firestore.

    Removes every blob under users/{user_id}/body/ then zeros-out the related
    Firestore fields.
    """
    from app.db.firebase import get_firestore

    # 1. Delete every blob in the body folder
    bucket = get_storage_bucket()
    _delete_folder(bucket, f"users/{user_id}/body/")

    # 2. Clear Firestore — both camelCase and snake_case keys
    db = get_firestore()
    db.collection("users").document(user_id).set({
        "bodyImageUrl":   "",
        "body_image_url": "",
    }, merge=True)

    logger.info("[Body] Deleted body image for user %s", user_id)
    return {"status": "success"}


# ──────────────────────────────────────────────────
# Worn Outfit Tracking
# ──────────────────────────────────────────────────

class WornOutfitRequest(BaseModel):
    """Record an outfit the user actually wore to an event."""
    item_ids:    list[str]        # sorted list of wardrobe item IDs worn
    event_title: str = ""
    event_id:    str = ""         # Firestore event document ID (preferred key)
    worn_date:   Optional[str] = None   # ISO date "2026-04-29"; defaults to today


@router.post("/{user_id}/worn-outfits")
async def log_worn_outfit(user_id: str, request: WornOutfitRequest):
    """Persist a worn-outfit record so the engine avoids repeating it for 7 days.

    Stored under: users/{uid}/worn_outfits/{uuid}
    Fields: item_ids (sorted), worn_date, event_title, event_id, created_at.
    """
    import uuid
    from datetime import datetime, timezone

    worn_date = (request.worn_date or "").strip() or \
        datetime.now(timezone.utc).date().isoformat()

    doc_id = str(uuid.uuid4())
    data = {
        "item_ids":    sorted(request.item_ids),
        "worn_date":   worn_date,
        "event_title": request.event_title,
        "event_id":    request.event_id,
        "created_at":  datetime.now(timezone.utc).isoformat(),
    }
    _repo.create_in_sub(user_id, "worn_outfits", doc_id, data)
    logger.info("[WornOutfit] user=%s event_id=%s date=%s items=%d",
                user_id, request.event_id or "?", worn_date, len(request.item_ids))
    return {"status": "success", "id": doc_id}


@router.get("/{user_id}/worn-outfits")
async def get_worn_outfits(user_id: str, days: int = 7):
    """Return worn-outfit records from the last `days` days (default: 7).

    Used by the engine to exclude recently-worn combinations from suggestions.
    """
    from datetime import datetime, timezone, timedelta

    since = (datetime.now(timezone.utc) - timedelta(days=days)).date().isoformat()
    all_worn = _repo.list_sub(user_id, "worn_outfits")
    recent   = [w for w in all_worn if (w.get("worn_date") or "") > since]
    return {"status": "success", "worn_outfits": recent}


@router.delete("/{user_id}/worn-outfits/{worn_outfit_id}")
async def delete_worn_outfit(user_id: str, worn_outfit_id: str):
    """Delete a specific worn-outfit record by its document ID.

    Useful for undoing an accidentally confirmed outfit.
    """
    try:
        _repo.delete_from_sub(user_id, "worn_outfits", worn_outfit_id)
        logger.info("[WornOutfit] Deleted record=%s for user=%s", worn_outfit_id, user_id)
        return {"status": "success", "deleted": worn_outfit_id}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.delete("/{user_id}/worn-outfits")
async def delete_worn_outfits_by_event(
    user_id:     str,
    event_id:    Optional[str] = None,
    event_title: Optional[str] = None,
):
    """Delete worn-outfit records for a user.

    Priority:
      - event_id provided    → delete only records whose event_id matches
      - event_title provided → delete only records whose event_title matches
      - neither provided     → delete ALL worn-outfit records for the user

    Prefer event_id over event_title — it's the stable Firestore document ID
    and remains correct even if the user renames the event.
    """
    try:
        all_worn_docs = _repo.subcollection(user_id, "worn_outfits").stream()
        deleted = 0
        for doc in all_worn_docs:
            data = doc.to_dict()
            if event_id is not None:
                if data.get("event_id", "") == event_id:
                    doc.reference.delete()
                    deleted += 1
            elif event_title is not None:
                if data.get("event_title", "") == event_title:
                    doc.reference.delete()
                    deleted += 1
            else:
                doc.reference.delete()
                deleted += 1
        logger.info(
            "[WornOutfit] Deleted %d records for user=%s event_id=%s event_title=%s",
            deleted, user_id, event_id or "*", event_title or "*",
        )
        return {"status": "success", "deleted": deleted}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
