"""StyleAI — Wardrobe Service."""
from __future__ import annotations

import uuid
import logging
from datetime import datetime
from app.db.repository import FirestoreRepository
from app.models.wardrobe import WardrobeItem, ClothingAttributes
from app.utils.storage import delete_image

logger = logging.getLogger(__name__)
_repo = FirestoreRepository("users")


def add_item(
    user_id: str,
    name: str,
    attributes: ClothingAttributes,
    image_url: str = "",
    description: str = "",
) -> WardrobeItem:
    """Add a clothing item to user's wardrobe."""
    item_id = str(uuid.uuid4())
    item = WardrobeItem(
        id=item_id,
        user_id=user_id,
        name=name,
        category=attributes.category,
        subcategory=attributes.subcategory,
        color=attributes.color,
        color_rgb=attributes.color_rgb,
        style=attributes.style,
        description=description,
        image_url=image_url,
        image_embedding=attributes.image_embedding,
        created_at=datetime.now(),
    )
    _repo.create_in_sub(user_id, "wardrobe", item_id, item.model_dump())
    return item


def get_items(user_id: str) -> list[dict]:
    """Get all wardrobe items for a user."""
    return _repo.list_sub(user_id, "wardrobe")


def get_item(user_id: str, item_id: str) -> dict | None:
    """Get a single wardrobe item."""
    return _repo.get_from_sub(user_id, "wardrobe", item_id)


def update_item(user_id: str, item_id: str, data: dict) -> dict:
    """Update a wardrobe item."""
    return _repo.update_in_sub(user_id, "wardrobe", item_id, data)


def delete_item(user_id: str, item_id: str, image_url: str = "") -> bool:
    """Remove a wardrobe item and its image from Firebase Storage.

    Pass image_url directly from the client to avoid a Firestore race condition
    where the Flutter app deletes the Firestore doc before this function runs.
    """
    print(f"[Wardrobe] delete_item | user={user_id} | item={item_id}")

    if image_url:
        # URL supplied by the client — use it directly, no Firestore fetch needed
        print(f"[Wardrobe] using provided image_url: {image_url}")
        deleted = delete_image(image_url)
        print(f"[Wardrobe] {'✓ deleted' if deleted else '✗ NOT deleted'} from Storage")
    else:
        # Fallback: try to read image_url from Firestore before deleting
        item = _repo.get_from_sub(user_id, "wardrobe", item_id)
        print(f"[Wardrobe] Firestore fetch: {item}")
        if item:
            url = item.get("image_url", "")
            if url:
                deleted = delete_image(url)
                print(f"[Wardrobe] {'✓ deleted' if deleted else '✗ NOT deleted'} from Storage")
            else:
                print(f"[Wardrobe] no image_url in Firestore doc")
        else:
            print(f"[Wardrobe] item not found in Firestore (doc already deleted)")

    result = _repo.delete_from_sub(user_id, "wardrobe", item_id)
    print(f"[Wardrobe] Firestore delete result: {result}")
    return result
