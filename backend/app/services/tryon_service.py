"""StyleAI — 2D Virtual Try-On Service.

Engine priority:
  1. IDM-VTON via Replicate      (primary — cuuupid/idm-vton)
     • Async prediction: POST → poll until succeeded/failed.
     • Falls back to HF Space only on network/access failure.
     • Process errors (model failure, bad input) are surfaced to the user.
  2. IDM-VTON via HuggingFace Space  (fallback — husam2003/IDM-VTON)
     • Used when Replicate is unreachable or returns a server error.
     • Gradio 4.x HTTP+SSE API, fn_index=2.

Reference paper:
  Choi et al., "Improving Diffusion Models for Authentic Virtual Try-on
  in the Wild", arXiv:2403.05139 (2024).
  GitHub: https://github.com/yisol/IDM-VTON
"""

import asyncio
import logging
from concurrent.futures import ThreadPoolExecutor

import httpx

from app.config import get_settings
from app.db.firebase import get_firestore
from app.utils.storage import upload_tryon_result

logger = logging.getLogger(__name__)

_executor = ThreadPoolExecutor(max_workers=2)


# ══════════════════════════════════════════════════════════════════
# ── Exception hierarchy ────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════

class _ReplicateAccessError(Exception):
    """Replicate unreachable / server error — HF Space fallback is allowed."""

class _ReplicateProcessError(Exception):
    """Replicate ran but the model rejected the job.
    Do NOT fall back; surface this to the user instead."""

class _IDMAccessError(Exception):
    """HF Space unreachable / timed out — no further fallback."""

class _IDMProcessError(Exception):
    """HF Space responded but rejected the job — no further fallback."""


# ── Replicate endpoints ─────────────────────────────────────────
_REPLICATE_MODEL          = "cuuupid/idm-vton"
_REPLICATE_MODEL_URL      = f"https://api.replicate.com/v1/models/{_REPLICATE_MODEL}"
_REPLICATE_PREDICTIONS_URL = "https://api.replicate.com/v1/predictions"

# Cached latest version ID (populated on first call)
_replicate_version_cache: str = ""
_POLL_INTERVAL = 5
_TIMEOUT       = 300   # 5 min

# ── IDM-VTON HF Space (fallback) ───────────────────────────────
_HF_SPACE_DEFAULT = "https://husam2003-idm-vton.hf.space"

# IDM-VTON input resolution (for mask generation)
_IDM_W, _IDM_H = 768, 1024

# ── Category mappings ───────────────────────────────────────────
_UPPER_BODY_CATEGORIES = {
    "tops", "top", "shirts", "shirt", "tshirts", "t-shirts", "tshirt",
    "blouses", "blouse", "sweaters", "sweater", "hoodies", "hoodie",
    "outerwear", "jackets", "jacket", "coats", "coat", "blazers", "blazer",
}
_LOWER_BODY_CATEGORIES = {
    "bottoms", "bottom", "pants", "pant", "jeans", "jean",
    "shorts", "short", "skirts", "skirt", "trousers", "trouser",
    "leggings", "legging",
}
_DRESS_CATEGORIES = {
    "dresses", "dress", "jumpsuits", "jumpsuit", "rompers", "romper",
}
_SKIP_CATEGORIES = {
    "shoes", "shoe", "footwear", "sneakers", "sneaker",
    "boots", "boot", "sandals", "sandal", "heels", "heel",
    "accessories", "accessory", "acc",
    "watches", "watch", "bags", "bag", "hats", "hat",
    "belts", "belt", "socks", "sock", "jewellery", "jewelry",
}


def _idm_category(cat: str) -> str:
    key = cat.lower().strip()
    if key in _LOWER_BODY_CATEGORIES: return "lower_body"
    if key in _DRESS_CATEGORIES:      return "dresses"
    return "upper_body"


def _should_skip(cat: str) -> bool:
    return cat.lower().strip() in _SKIP_CATEGORIES


_LAYER_ORDER = {"upper_body": 0, "lower_body": 1, "dresses": 2}


# ══════════════════════════════════════════════════════════════════
# ── Image helpers ─────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════

async def _fetch_image_bytes(url: str) -> bytes:
    """Download image bytes — uses Firebase Admin SDK for GCS URLs."""
    from app.db.firebase import get_storage_bucket
    from app.utils.storage import _extract_storage_path
    from app.config import get_settings

    bucket_name = get_settings().firebase_storage_bucket

    is_storage_url = bool(
        url and bucket_name and
        (f"/{bucket_name}/" in url or ".appspot.com" in url or
         bucket_name.replace("/", "%2F") in url)
    )

    if is_storage_url:
        def _sdk_download() -> bytes:
            bucket = get_storage_bucket()
            path   = _extract_storage_path(url, bucket.name)
            if not path:
                raise RuntimeError(f"Could not extract storage path from: {url}")
            return bucket.blob(path).download_as_bytes()

        return await asyncio.get_event_loop().run_in_executor(_executor, _sdk_download)

    async with httpx.AsyncClient(timeout=60, follow_redirects=True) as c:
        resp = await c.get(url)
        resp.raise_for_status()
        return resp.content


def _make_body_mask(idm_cat: str) -> bytes:
    """Generate a white-on-black region mask for IDM-VTON (used by HF fallback)."""
    from PIL import Image, ImageDraw
    import io

    mask = Image.new("RGB", (_IDM_W, _IDM_H), "black")
    draw = ImageDraw.Draw(mask)

    if idm_cat == "upper_body":
        draw.rectangle([0, int(_IDM_H * 0.15), _IDM_W, int(_IDM_H * 0.57)], fill="white")
    elif idm_cat == "lower_body":
        draw.rectangle([0, int(_IDM_H * 0.50), _IDM_W, int(_IDM_H * 0.93)], fill="white")
    else:
        draw.rectangle([0, int(_IDM_H * 0.15), _IDM_W, int(_IDM_H * 0.93)], fill="white")

    buf = io.BytesIO()
    mask.save(buf, format="PNG")
    return buf.getvalue()


# ══════════════════════════════════════════════════════════════════
# ── Firestore helper ──────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════

def _get_body_url(user_id: str):
    db       = get_firestore()
    user_doc = db.collection("users").document(user_id).get()
    if not user_doc.exists:
        return "", {"status": "error", "result_url": None, "message": "User not found"}
    data = user_doc.to_dict() or {}
    url  = data.get("bodyImageUrl") or data.get("body_image_url") or ""
    if not url:
        return "", {"status": "error", "result_url": None,
                    "message": "No body photo found. Please upload a body photo first."}
    return url, None


# ══════════════════════════════════════════════════════════════════
# ── Engine 1: IDM-VTON via Replicate (primary) ────────────────
# ══════════════════════════════════════════════════════════════════

async def _get_replicate_version(api_key: str) -> str:
    """Fetch and cache the latest IDM-VTON version ID from Replicate."""
    global _replicate_version_cache
    if _replicate_version_cache:
        return _replicate_version_cache

    headers = {"Authorization": f"Token {api_key}"}
    try:
        async with httpx.AsyncClient(timeout=30) as client:
            resp = await client.get(_REPLICATE_MODEL_URL, headers=headers)
    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _ReplicateAccessError(f"Model metadata unreachable: {exc}") from exc

    if resp.status_code in (404, 429) or resp.status_code >= 500:
        raise _ReplicateAccessError(
            f"Model metadata returned {resp.status_code}: {resp.text[:200]}"
        )
    if resp.status_code != 200:
        raise _ReplicateAccessError(
            f"Unexpected status fetching model metadata: {resp.status_code}"
        )

    data    = resp.json()
    version = (data.get("latest_version") or {}).get("id", "")
    if not version:
        raise _ReplicateAccessError("Replicate model metadata missing latest_version.id")

    _replicate_version_cache = version
    logger.info("[Replicate] cached version id=%s", version)
    return version


async def _replicate_tryon(
    api_key: str,
    user_id: str,
    human_img_url: str,
    garm_img_url: str,
    garment_des: str,
    category: str = "upper_body",
) -> str:
    """Submit an IDM-VTON prediction to Replicate and poll until done."""
    idm_cat       = _idm_category(category)
    use_auto_mask = (idm_cat == "upper_body")

    logger.info("[Replicate] category=%s idm_cat=%s auto_mask=%s",
                category, idm_cat, use_auto_mask)

    # ── 0. Resolve model version ──────────────────────────────────
    version_id = await _get_replicate_version(api_key)

    headers = {
        "Authorization": f"Token {api_key}",
        "Content-Type":  "application/json",
    }

    payload = {
        "version": version_id,
        "input": {
            "human_img":   human_img_url,
            "garm_img":    garm_img_url,
            "garment_des": garment_des,
            "category":    idm_cat,
            "crop":        False,
            "steps":       30,
            "seed":        42,
        }
    }

    # ── 1. Create prediction ────────────────────────────────────
    try:
        async with httpx.AsyncClient(timeout=30) as client:
            resp = await client.post(
                _REPLICATE_PREDICTIONS_URL,
                headers=headers,
                json=payload,
            )
    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _ReplicateAccessError(f"Replicate unreachable: {exc}") from exc

    if resp.status_code in (404, 429) or resp.status_code >= 500:
        raise _ReplicateAccessError(
            f"Replicate returned {resp.status_code}: {resp.text[:200]}"
        )
    if resp.status_code not in (200, 201):
        raise _ReplicateProcessError(
            f"Replicate rejected request ({resp.status_code}): {resp.text[:300]}"
        )

    prediction   = resp.json()
    prediction_id = prediction.get("id", "")
    poll_url     = (prediction.get("urls") or {}).get("get", "")

    if not prediction_id or not poll_url:
        raise _ReplicateAccessError("Replicate returned no prediction id / poll URL")

    logger.info("[Replicate] prediction_id=%s", prediction_id)

    # ── 2. Poll until succeeded / failed / timeout ──────────────
    poll_headers  = {"Authorization": f"Token {api_key}"}
    deadline      = asyncio.get_event_loop().time() + _TIMEOUT
    _STARTING_TIMEOUT = 60   # fall back to HF if still "starting" after 60s
    starting_deadline = asyncio.get_event_loop().time() + _STARTING_TIMEOUT

    try:
        async with httpx.AsyncClient(timeout=30) as client:
            while asyncio.get_event_loop().time() < deadline:
                await asyncio.sleep(_POLL_INTERVAL)

                poll_resp = await client.get(poll_url, headers=poll_headers)
                poll_resp.raise_for_status()
                data   = poll_resp.json()
                status = data.get("status", "")

                logger.debug("[Replicate] status=%s", status)

                # GPU queue timeout — fall back to HF Space immediately
                if status == "starting" and asyncio.get_event_loop().time() > starting_deadline:
                    logger.warning("[Replicate] stuck in 'starting' for >60s — falling back to HF Space")
                    raise _ReplicateAccessError("Replicate GPU queue timeout (stuck starting >60s)")

                # Reset starting deadline once GPU is assigned
                if status == "processing":
                    starting_deadline = float("inf")

                if status == "succeeded":
                    output = data.get("output") or []
                    if isinstance(output, str):
                        result_url = output
                    elif isinstance(output, list) and output:
                        result_url = output[0]
                    else:
                        result_url = ""
                    if not result_url:
                        raise _ReplicateProcessError(
                            "Replicate succeeded but returned no output URL"
                        )
                    logger.info("[Replicate] result URL: %s", result_url)

                    async with httpx.AsyncClient(timeout=60) as dl:
                        img_resp = await dl.get(result_url)
                        img_resp.raise_for_status()

                    return upload_tryon_result(user_id, img_resp.content)

                elif status == "failed":
                    error = data.get("error") or "unknown error"
                    raise _ReplicateProcessError(f"Replicate IDM-VTON failed: {error}")

                # status in ("starting", "processing") → keep polling

    except (_ReplicateAccessError, _ReplicateProcessError):
        raise
    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _ReplicateAccessError(f"Replicate connection lost during polling: {exc}") from exc

    raise _ReplicateAccessError("Replicate IDM-VTON timed out after 5 minutes")


# ══════════════════════════════════════════════════════════════════
# ── Engine 2: IDM-VTON via HuggingFace Space (fallback) ───────
# ══════════════════════════════════════════════════════════════════

async def _hf_space_tryon(
    user_id: str,
    human_img_url: str,
    garm_img_url: str,
    garment_des: str,
    category: str = "upper_body",
    hf_token: str = "",
    hf_space: str = _HF_SPACE_DEFAULT,
) -> str:
    """Call IDM-VTON via Gradio 4.x HTTP+SSE API on the HF Space."""
    import uuid, json as _json

    session_hash  = uuid.uuid4().hex
    idm_cat       = _idm_category(category)
    use_auto_mask = (idm_cat == "upper_body")

    logger.info("[HF-IDM] space=%s category=%s idm_cat=%s auto_mask=%s",
                hf_space, category, idm_cat, use_auto_mask)

    hf_headers = {"Authorization": f"Bearer {hf_token}"} if hf_token else {}

    # ── 1. Download images & upload to the Space ─────────────────
    try:
        human_bytes = await _fetch_image_bytes(human_img_url)
        logger.info("[HF-IDM] fetched human image (%d bytes)", len(human_bytes))

        garm_bytes = await _fetch_image_bytes(garm_img_url)
        logger.info("[HF-IDM] fetched garment image (%d bytes)", len(garm_bytes))

        async with httpx.AsyncClient(timeout=60, headers=hf_headers) as client:
            up1 = await client.post(
                f"{hf_space}/upload",
                files={"files": ("human.jpg", human_bytes, "image/jpeg")},
            )
            up1.raise_for_status()
            human_path = up1.json()[0]

            up2 = await client.post(
                f"{hf_space}/upload",
                files={"files": ("garment.jpg", garm_bytes, "image/jpeg")},
            )
            up2.raise_for_status()
            garm_path = up2.json()[0]

            mask_path = None
            if not use_auto_mask:
                mask_bytes = _make_body_mask(idm_cat)
                up3 = await client.post(
                    f"{hf_space}/upload",
                    files={"files": ("mask.png", mask_bytes, "image/png")},
                )
                up3.raise_for_status()
                mask_path = up3.json()[0]

    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _IDMAccessError(f"HF Space unreachable during upload: {exc}") from exc
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code >= 500:
            raise _IDMAccessError(
                f"HF Space returned {exc.response.status_code} during upload"
            ) from exc
        raise

    # ── 2. Build ImageEditor payload ─────────────────────────────
    layers = []
    if mask_path:
        layers = [{"path": mask_path}]

    image_editor_dict = {
        "background": {"path": human_path},
        "layers":     layers,
        "composite":  None,
    }

    queue_payload = {
        "data": [
            image_editor_dict,
            {"path": garm_path},
            garment_des,
            use_auto_mask,
            False,
            30,
            42,
        ],
        "event_data":   None,
        "fn_index":     2,
        "session_hash": session_hash,
    }

    # ── 3. Enqueue ───────────────────────────────────────────────
    try:
        async with httpx.AsyncClient(timeout=30, headers=hf_headers) as client:
            join = await client.post(f"{hf_space}/queue/join", json=queue_payload)
            join.raise_for_status()
            event_id = join.json().get("event_id", "")
    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _IDMAccessError(f"HF Space unreachable during queue join: {exc}") from exc
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code >= 500:
            raise _IDMAccessError(
                f"HF Space returned {exc.response.status_code} during queue join"
            ) from exc
        raise

    if not event_id:
        raise _IDMAccessError("HF IDM-VTON: queue/join returned no event_id")
    logger.info("[HF-IDM] queued event_id=%s", event_id)

    # ── 4. Stream SSE ────────────────────────────────────────────
    _IDM_TIMEOUT_S = 300
    deadline = asyncio.get_event_loop().time() + _IDM_TIMEOUT_S

    try:
        async with httpx.AsyncClient(
            timeout=httpx.Timeout(10, read=_IDM_TIMEOUT_S), headers=hf_headers
        ) as client:
            async with client.stream(
                "GET",
                f"{hf_space}/queue/data",
                params={"session_hash": session_hash},
            ) as stream:
                async for raw_line in stream.aiter_lines():
                    if asyncio.get_event_loop().time() > deadline:
                        raise _IDMAccessError("IDM-VTON timed out after 5 minutes")

                    if not raw_line.startswith("data:"):
                        continue
                    payload_str = raw_line[5:].strip()
                    if not payload_str or payload_str == "null":
                        continue

                    try:
                        evt = _json.loads(payload_str)
                    except Exception:
                        continue

                    msg = evt.get("msg", "")
                    logger.debug("[HF-IDM] SSE msg=%s", msg)

                    if msg == "process_completed":
                        output = evt.get("output", {})
                        if output.get("error"):
                            raise _IDMProcessError(f"IDM-VTON error: {output['error']}")
                        data = output.get("data", [])
                        if not data:
                            raise _IDMProcessError("IDM-VTON returned no data")

                        result_file = data[0]
                        result_url  = (result_file.get("url") or "").strip()
                        if not result_url:
                            rel = result_file.get("path", "")
                            result_url = f"{hf_space}/file={rel}"

                        logger.info("[HF-IDM] result URL: %s", result_url)

                        async with httpx.AsyncClient(timeout=60) as dl:
                            img_resp = await dl.get(result_url)
                            img_resp.raise_for_status()

                        return upload_tryon_result(user_id, img_resp.content)

                    elif msg == "queue_full":
                        raise _IDMProcessError(
                            "IDM-VTON queue is full — please try again in a moment"
                        )

    except (_IDMAccessError, _IDMProcessError):
        raise
    except (httpx.ConnectError, httpx.RemoteProtocolError,
            httpx.TimeoutException, httpx.ReadTimeout) as exc:
        raise _IDMAccessError(f"IDM-VTON connection lost during streaming: {exc}") from exc

    raise _IDMAccessError("IDM-VTON: SSE stream ended without a result")


# ══════════════════════════════════════════════════════════════════
# ── Internal: run one garment try-on step ─────────────────────
# ══════════════════════════════════════════════════════════════════

async def _run_one_step(
    settings,
    user_id: str,
    human_img_url: str,
    garm_img_url: str,
    category: str,
    garment_des: str,
) -> tuple:
    """Try engines in priority order. Returns (result_url, engine_name, fallback_reason)."""

    # ── 1. Replicate IDM-VTON (primary) ──────────────────────────
    if settings.replicate_api_key:
        try:
            url = await _replicate_tryon(
                settings.replicate_api_key,
                user_id, human_img_url, garm_img_url, garment_des, category,
            )
            return url, "IDM-VTON (Replicate)", ""

        except _ReplicateProcessError as exc:
            logger.error("[TryOn] Replicate process error (no fallback): %s", exc)
            raise RuntimeError(str(exc)) from exc

        except _ReplicateAccessError as exc:
            fallback_reason = str(exc)
            logger.warning("[TryOn] Replicate unreachable → falling back to HF Space: %s", exc)
    else:
        fallback_reason = "No REPLICATE_API_KEY configured"
        logger.info("[TryOn] Replicate key not set → using HF Space directly")

    # ── 2. HF Space IDM-VTON (fallback) ──────────────────────────
    hf_space = (getattr(settings, "hf_space_url", "") or "").strip().rstrip("/") \
               or _HF_SPACE_DEFAULT
    try:
        url = await _hf_space_tryon(
            user_id, human_img_url, garm_img_url, garment_des,
            category, hf_token=settings.hf_token, hf_space=hf_space,
        )
        return url, "IDM-VTON (HF Space)", fallback_reason

    except _IDMProcessError as exc:
        logger.error("[TryOn] HF Space process error: %s", exc)
        raise RuntimeError(str(exc)) from exc

    except _IDMAccessError as exc:
        raise RuntimeError(
            f"All try-on engines unavailable. "
            f"Replicate: {fallback_reason} | HF Space: {exc}"
        ) from exc


# ══════════════════════════════════════════════════════════════════
# ── Public API ────────────────════════════════════════════════
# ══════════════════════════════════════════════════════════════════

async def apply_tryon(
    user_id: str,
    garment_image_url: str,
    category: str = "",
    item_description: str = "",
) -> dict:
    settings    = get_settings()
    human_img_url, err = _get_body_url(user_id)
    if err:
        return err

    garment_des = (item_description or category or "clothing item").strip()

    try:
        result_url, engine, fallback_reason = await _run_one_step(
            settings, user_id, human_img_url, garment_image_url, category, garment_des,
        )
        logger.info("[TryOn] Success engine=%s user=%s", engine, user_id)
        return {"status": "success", "result_url": result_url,
                "message": "", "engine": engine, "idm_error": fallback_reason}
    except Exception as exc:
        logger.error("[TryOn] All engines failed: %s", exc)
        return {"status": "error", "result_url": None, "message": str(exc), "idm_error": ""}


async def apply_outfit_tryon(user_id: str, items: list) -> dict:
    if not items:
        return {"status": "error", "result_url": None, "card_items": [],
                "steps_completed": 0, "message": "No items provided"}

    settings = get_settings()
    current_human_url, err = _get_body_url(user_id)
    if err:
        err.update({"card_items": [], "steps_completed": 0})
        return err

    sorted_items = sorted(
        items,
        key=lambda it: _LAYER_ORDER.get(_idm_category(it.get("category", "")), 1),
    )

    card_items      = []
    steps_completed = 0
    last_engine     = ""

    for item in sorted_items:
        garment_url = item.get("image_url", "")
        category    = item.get("category", "")
        description = (item.get("description") or "").strip() or category or "clothing item"

        if not garment_url:
            continue

        if _should_skip(category):
            card_items.append({
                "image_url": garment_url, "category": category,
                "name": item.get("name", category), "skipped": True,
            })
            continue

        logger.info("[OutfitTryOn] step=%d category=%s", steps_completed + 1, category)

        try:
            step_url, engine, _ = await _run_one_step(
                settings, user_id, current_human_url, garment_url, category, description,
            )
            current_human_url = step_url
            last_engine       = engine
            steps_completed  += 1
            card_items.append({
                "image_url": garment_url, "category": category,
                "name": item.get("name", category), "skipped": False,
            })
        except Exception as exc:
            logger.warning("[OutfitTryOn] Step %d failed: %s", steps_completed + 1, exc)
            continue

    if steps_completed == 0:
        return {"status": "error", "result_url": None, "card_items": [],
                "steps_completed": 0, "message": "All try-on steps failed"}

    return {
        "status":          "success",
        "result_url":      current_human_url,
        "card_items":      card_items,
        "steps_completed": steps_completed,
        "message":         "",
        "engine":          last_engine,
    }
