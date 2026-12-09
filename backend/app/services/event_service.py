"""StyleAI — Event Service."""
from __future__ import annotations

import uuid
from app.db.repository import FirestoreRepository

_repo = FirestoreRepository("users")


def create_event(user_id: str, data: dict) -> dict:
    """Create a calendar event."""
    event_id = str(uuid.uuid4())
    event_data = {"id": event_id, "user_id": user_id, **data}
    _repo.create_in_sub(user_id, "events", event_id, event_data)
    return event_data


def get_events(user_id: str) -> list[dict]:
    """Get all events for a user."""
    return _repo.list_sub(user_id, "events")


def get_event(user_id: str, event_id: str) -> dict | None:
    """Get a single event."""
    return _repo.get_from_sub(user_id, "events", event_id)


def update_event(user_id: str, event_id: str, data: dict) -> dict:
    """Update an event."""
    return _repo.update_in_sub(user_id, "events", event_id, data)


def delete_event(user_id: str, event_id: str) -> bool:
    """Delete an event."""
    return _repo.delete_from_sub(user_id, "events", event_id)
