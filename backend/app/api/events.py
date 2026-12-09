"""StyleAI — Events API Routes."""

from fastapi import APIRouter, HTTPException
from app.models.event import EventCreate, EventUpdate, ConfirmOutfitRequest
from app.services import event_service

router = APIRouter()


@router.post("/{user_id}")
async def create_event(user_id: str, event: EventCreate):
    """Create a new calendar event."""
    data = event.model_dump()
    # Convert datetime to ISO string for Firestore
    data["date"] = data["date"].isoformat()
    result = event_service.create_event(user_id, data)
    return {"status": "success", "event": result}


@router.get("/{user_id}")
async def get_events(user_id: str):
    """Get all events for a user."""
    events = event_service.get_events(user_id)
    return {"events": events, "count": len(events)}


@router.get("/{user_id}/{event_id}")
async def get_event(user_id: str, event_id: str):
    """Get a single event."""
    event = event_service.get_event(user_id, event_id)
    if not event:
        raise HTTPException(status_code=404, detail="Event not found")
    return event


@router.put("/{user_id}/{event_id}")
async def update_event(user_id: str, event_id: str, update: EventUpdate):
    """Update an event."""
    data = update.model_dump(exclude_none=True)
    if "date" in data and data["date"]:
        data["date"] = data["date"].isoformat()
    if not data:
        raise HTTPException(status_code=400, detail="No fields to update")
    result = event_service.update_event(user_id, event_id, data)
    return {"status": "success", "updated": result}


@router.delete("/{user_id}/{event_id}")
async def delete_event(user_id: str, event_id: str):
    """Delete an event."""
    event_service.delete_event(user_id, event_id)
    return {"status": "success", "message": "Event removed"}


@router.post("/{user_id}/{event_id}/confirm-outfit")
async def confirm_event_outfit(
    user_id: str, event_id: str, request: ConfirmOutfitRequest
):
    """Persist the outfit the user confirmed wearing to this event.

    Saves `confirmed_outfit_ids` (sorted item IDs) on the event document
    so the confirmed state survives app restarts.
    """
    data: dict = {"confirmed_outfit_ids": sorted(request.item_ids)}
    if request.score is not None:
        data["confirmed_outfit_score"] = request.score
    elif not request.item_ids:
        # Clearing confirmation — also wipe the stored score
        data["confirmed_outfit_score"] = None
    event_service.update_event(user_id, event_id, data)
    return {"status": "success"}
