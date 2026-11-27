from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..auth import SUSPENDED_MSG, create_token, get_current_user, verify_password
from ..database import get_db
from ..models import User
from ..schemas import LoginIn, TokenOut
from ..subscription import company_state

router = APIRouter(prefix="/auth", tags=["auth"])


def _company_info(user: User) -> dict:
    c = user.company
    if not c:
        return {"company_id": None, "company_name": None, "subscription": None}
    return {"company_id": c.id, "company_name": c.name, "subscription": company_state(c)}


@router.post("/login", response_model=TokenOut)
def login(body: LoginIn, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(func.lower(User.username) == body.username.strip().lower()))
    if not user or not verify_password(body.password, user.password_hash):
        raise HTTPException(401, "Invalid username or password")
    if user.company and user.company.status == "suspended":
        raise HTTPException(403, SUSPENDED_MSG)
    return TokenOut(
        access_token=create_token(user),
        username=user.username,
        role=user.role,
        company_name=user.company.name if user.company else None,
    )


@router.get("/me")
def me(user: User = Depends(get_current_user)):
    return {"id": user.id, "username": user.username, "role": user.role, **_company_info(user)}
