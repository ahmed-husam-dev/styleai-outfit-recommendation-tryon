"""StyleAI — Generic Firestore CRUD Repository."""
from __future__ import annotations

from typing import Optional
from app.db.firebase import get_firestore


class FirestoreRepository:
    """Generic CRUD operations for Firestore collections."""

    def __init__(self, collection: str):
        self.collection = collection

    @property
    def _col(self):
        return get_firestore().collection(self.collection)

    def create(self, doc_id: str, data: dict) -> dict:
        """Create a document."""
        self._col.document(doc_id).set(data)
        return data

    def get(self, doc_id: str) -> Optional[dict]:
        """Get a document by ID."""
        doc = self._col.document(doc_id).get()
        return doc.to_dict() if doc.exists else None

    def update(self, doc_id: str, data: dict) -> dict:
        """Update fields in a document."""
        # Filter out None values
        filtered = {k: v for k, v in data.items() if v is not None}
        if filtered:
            self._col.document(doc_id).update(filtered)
        return filtered

    def delete(self, doc_id: str) -> bool:
        """Delete a document."""
        self._col.document(doc_id).delete()
        return True

    def list_all(self, **filters) -> list[dict]:
        """List all documents, optionally filtered."""
        query = self._col
        for field, value in filters.items():
            query = query.where(field, "==", value)
        return [doc.to_dict() for doc in query.stream()]

    def subcollection(self, doc_id: str, sub: str):
        """Get a subcollection reference."""
        return self._col.document(doc_id).collection(sub)

    def create_in_sub(self, parent_id: str, sub: str, doc_id: str, data: dict) -> dict:
        """Create a document in a subcollection."""
        self.subcollection(parent_id, sub).document(doc_id).set(data)
        return data

    def get_from_sub(self, parent_id: str, sub: str, doc_id: str) -> Optional[dict]:
        """Get a document from a subcollection."""
        doc = self.subcollection(parent_id, sub).document(doc_id).get()
        return doc.to_dict() if doc.exists else None

    def list_sub(self, parent_id: str, sub: str) -> list[dict]:
        """List all documents in a subcollection."""
        return [doc.to_dict() for doc in self.subcollection(parent_id, sub).stream()]

    def update_in_sub(self, parent_id: str, sub: str, doc_id: str, data: dict) -> dict:
        """Update a document in a subcollection."""
        filtered = {k: v for k, v in data.items() if v is not None}
        if filtered:
            self.subcollection(parent_id, sub).document(doc_id).update(filtered)
        return filtered

    def delete_from_sub(self, parent_id: str, sub: str, doc_id: str) -> bool:
        """Delete a document from a subcollection."""
        self.subcollection(parent_id, sub).document(doc_id).delete()
        return True
