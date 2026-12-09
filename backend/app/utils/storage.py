"""StyleAI — Firebase Storage Utilities."""

import uuid
import logging
from typing import Optional
from urllib.parse import urlparse, unquote
from app.db.firebase import get_storage_bucket

logger = logging.getLogger(__name__)


def upload_image(user_id: str, image_bytes: bytes, filename: str = "") -> str:
    """Upload an image to Firebase Storage and return public URL.

    Path: users/{user_id}/wardrobe/{unique_id}.jpg
    """
    ext = filename.rsplit(".", 1)[-1] if "." in filename else "jpg"
    storage_path = f"users/{user_id}/wardrobe/{uuid.uuid4()}.{ext}"

    bucket = get_storage_bucket()
    blob = bucket.blob(storage_path)
    blob.upload_from_string(image_bytes, content_type=f"image/{ext}")
    blob.make_public()

    return blob.public_url


def _delete_folder(bucket, prefix: str) -> None:
    """Delete every blob whose name starts with *prefix* (silently ignores errors)."""
    try:
        for blob in bucket.list_blobs(prefix=prefix):
            try:
                blob.delete()
            except Exception:
                pass
    except Exception:
        pass


def upload_face_image(user_id: str, image_bytes: bytes, filename: str = "") -> str:
    """Upload a face/profile image and return its unique public URL.

    Strategy
    --------
    1. Delete all existing blobs under ``users/{user_id}/face/`` so the old
       file is removed from Storage (not just overwritten at the same path).
    2. Upload the new image with a timestamp-based filename so the URL is
       completely new — bypassing both Flutter's image cache AND the CDN cache.

    Because the path itself changes on every upload, no ``?v=`` trick is needed.
    """
    import time
    bucket = get_storage_bucket()

    # 1. Remove old face images
    _delete_folder(bucket, f"users/{user_id}/face/")

    # 2. Upload with a fresh unique path
    storage_path = f"users/{user_id}/face/profile_{int(time.time())}.jpg"
    blob = bucket.blob(storage_path)
    blob.upload_from_string(image_bytes, content_type="image/jpeg")
    blob.make_public()

    return blob.public_url


def upload_body_image(user_id: str, image_bytes: bytes, filename: str = "") -> str:
    """Upload a full-body try-on photo and return its unique public URL.

    Strategy
    --------
    1. Delete all existing blobs under ``users/{user_id}/body/`` so the old
       file is removed from Storage.
    2. Upload the new image with a timestamp-based filename so the URL is
       completely new — bypassing both Flutter's image cache AND the CDN cache.
    """
    import time
    bucket = get_storage_bucket()

    # 1. Remove old body images
    _delete_folder(bucket, f"users/{user_id}/body/")

    # 2. Upload with a fresh unique path (PNG for lossless quality after bg removal)
    storage_path = f"users/{user_id}/body/tryon_{int(time.time())}.png"
    blob = bucket.blob(storage_path)
    blob.upload_from_string(image_bytes, content_type="image/png")
    blob.make_public()

    return blob.public_url


def upload_tryon_result(user_id: str, image_bytes: bytes) -> str:
    """Upload a try-on result image to Firebase Storage and return its public URL."""
    import time
    bucket = get_storage_bucket()
    storage_path = f"users/{user_id}/tryon_results/result_{int(time.time())}.jpg"
    blob = bucket.blob(storage_path)
    blob.upload_from_string(image_bytes, content_type="image/jpeg")
    blob.make_public()
    return blob.public_url


def _extract_storage_path(image_url: str, bucket_name: str) -> Optional[str]:
    """Extract the GCS storage path from a Firebase Storage URL.

    Handles two formats:
    1. Public URL (returned by blob.make_public()):
       https://storage.googleapis.com/{bucket}/{path}
    2. Firebase download URL (returned by getDownloadURL() in client SDKs):
       https://firebasestorage.googleapis.com/v0/b/{bucket}/o/{url-encoded-path}?alt=media&token=...
    """
    if not image_url:
        return None

    # ── Format 2: Firebase download URL ──────────────────────────────────────
    if "firebasestorage.googleapis.com" in image_url:
        parsed = urlparse(image_url)
        # Path is like /v0/b/{bucket}/o/{encoded_storage_path}
        parts = parsed.path.split("/o/", 1)
        if len(parts) == 2:
            return unquote(parts[1])   # decode %2F → / etc.
        return None

    # ── Format 1: Public URL ──────────────────────────────────────────────────
    if "storage.googleapis.com" in image_url:
        marker = f"{bucket_name}/"
        if marker in image_url:
            # Everything after "{bucket}/" up to any "?" query string
            return image_url.split(marker, 1)[1].split("?")[0]
        return None

    return None


def delete_image(image_url: str) -> bool:
    """Delete an image from Firebase Storage by its public or download URL.

    Returns True on success, False if the file couldn't be deleted.
    Errors are printed and logged rather than silently swallowed.
    """
    if not image_url:
        print("[Storage] delete_image: called with empty URL — skipping")
        return False

    try:
        bucket = get_storage_bucket()
        storage_path = _extract_storage_path(image_url, bucket.name)

        print(f"[Storage] delete_image | bucket={bucket.name} | url={image_url}")
        print(f"[Storage] delete_image | extracted path={storage_path}")

        if not storage_path:
            msg = f"[Storage] delete_image: could not extract path from URL: {image_url}"
            print(msg)
            logger.warning(msg)
            return False

        blob = bucket.blob(storage_path)
        blob.delete()
        print(f"[Storage] ✓ Deleted: {storage_path}")
        logger.info("[Storage] Deleted: %s", storage_path)
        return True

    except Exception as exc:
        msg = f"[Storage] delete_image FAILED | url={image_url} | error={exc}"
        print(msg)
        logger.error(msg)
        return False
