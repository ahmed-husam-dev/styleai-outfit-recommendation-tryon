"""StyleAI — Firebase Admin SDK Initialization."""

import firebase_admin
from firebase_admin import credentials, firestore, storage, auth
from app.config import get_settings

_initialized = False


def init_firebase():
    """Initialize Firebase Admin SDK (call once at startup)."""
    global _initialized
    if _initialized:
        return

    settings = get_settings()
    cred = credentials.Certificate(settings.firebase_credentials_path)
    firebase_admin.initialize_app(cred, {
        "storageBucket": settings.firebase_storage_bucket,
    })
    _initialized = True


def get_firestore():
    """Get Firestore client."""
    init_firebase()
    return firestore.client()


def get_storage_bucket():
    """Get Firebase Storage bucket."""
    init_firebase()
    return storage.bucket()


def get_auth():
    """Get Firebase Auth module."""
    init_firebase()
    return auth
