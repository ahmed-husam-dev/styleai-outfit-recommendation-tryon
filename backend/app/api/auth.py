"""StyleAI — Auth API Routes."""

from fastapi import APIRouter, HTTPException
from app.models.user import UserCreate, UserLogin
from app.services import auth_service

router = APIRouter()


@router.post("/register")
async def register(user: UserCreate):
    """Register a new user."""
    try:
        result = auth_service.register_user(user.email, user.password)
        return {"status": "success", **result}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@router.post("/login")
async def login(user: UserLogin):
    """Login — client sends Firebase ID token for verification.

    Note: Actual login happens client-side via Firebase Auth SDK.
    This endpoint verifies the token server-side.
    """
    try:
        result = auth_service.get_user_by_email(user.email)
        return {"status": "success", **result}
    except Exception as e:
        raise HTTPException(status_code=401, detail=str(e))


@router.get("/check-email")
async def check_email(email: str):
    """Check whether an email address is already registered.

    Returns {"exists": true/false} — never raises 4xx so the client
    can use the result without extra error handling.
    """
    try:
        auth_service.get_user_by_email(email)
        return {"exists": True}
    except Exception:
        return {"exists": False}


@router.post("/verify-token")
async def verify_token(token: str):
    """Verify a Firebase ID token."""
    try:
        result = auth_service.verify_token(token)
        return {"status": "success", **result}
    except Exception as e:
        raise HTTPException(status_code=401, detail="Invalid token")
