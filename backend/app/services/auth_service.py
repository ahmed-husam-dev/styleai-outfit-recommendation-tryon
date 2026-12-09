"""StyleAI — Authentication Service."""

from app.db.firebase import get_auth, get_firestore


def register_user(email: str, password: str) -> dict:
    """Create a new user in Firebase Auth and Firestore."""
    auth = get_auth()
    user = auth.create_user(email=email, password=password)

    # Create user document in Firestore
    db = get_firestore()
    user_data = {
        "user_id": user.uid,
        "email": email,
        "name": "",
        "created_at": user.user_metadata.creation_timestamp,
    }
    db.collection("users").document(user.uid).set(user_data)

    return {"user_id": user.uid, "email": email}


def verify_token(id_token: str) -> dict:
    """Verify a Firebase ID token and return user info."""
    auth = get_auth()
    decoded = auth.verify_id_token(id_token)
    return {"user_id": decoded["uid"], "email": decoded.get("email", "")}


def get_user_by_email(email: str) -> dict:
    """Look up a user by email."""
    auth = get_auth()
    user = auth.get_user_by_email(email)
    return {"user_id": user.uid, "email": user.email}
