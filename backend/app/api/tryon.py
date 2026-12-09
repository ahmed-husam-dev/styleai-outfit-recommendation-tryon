"""StyleAI — 2D Virtual Try-On API Routes (IDM-VTON via Replicate).

Async job pattern
-----------------
POST /tryon/apply   → returns {job_id, status:"processing"} in < 1 s
POST /tryon/outfit  → returns {job_id, status:"processing"} in < 1 s
GET  /tryon/status/{job_id} → poll every 5 s until status != "processing"

This avoids Cloudflare Quick Tunnel's ~100 s connection timeout (HTTP 524).
"""

import asyncio
import logging
import uuid
from typing import Any, Dict

from fastapi import APIRouter, HTTPException
from app.models.tryon import TryOnApplyRequest, OutfitTryOnRequest
from app.services.tryon_service import apply_tryon, apply_outfit_tryon

logger = logging.getLogger(__name__)
router = APIRouter()

# In-memory job store  {job_id → result dict}
_jobs: Dict[str, Any] = {}


@router.post("/apply")
async def tryon_apply(request: TryOnApplyRequest):
    job_id = str(uuid.uuid4())
    _jobs[job_id] = {"status": "processing", "result_url": None, "message": ""}

    async def _run():
        result = await apply_tryon(
            user_id=request.user_id,
            garment_image_url=request.garment_image_url,
            category=request.category,
            item_description=request.item_description,
        )
        _jobs[job_id] = result

    asyncio.create_task(_run())
    return {"job_id": job_id, "status": "processing"}


@router.post("/outfit")
async def tryon_outfit(request: OutfitTryOnRequest):
    job_id = str(uuid.uuid4())
    _jobs[job_id] = {"status": "processing", "result_url": None,
                     "card_items": [], "steps_completed": 0, "message": ""}

    items = [item.model_dump() for item in request.items]

    async def _run():
        result = await apply_outfit_tryon(user_id=request.user_id, items=items)
        _jobs[job_id] = result

    asyncio.create_task(_run())
    return {"job_id": job_id, "status": "processing"}


@router.get("/status/{job_id}")
async def tryon_status(job_id: str):
    job = _jobs.get(job_id)
    if job is None:
        raise HTTPException(status_code=404, detail="Job not found")
    return job
