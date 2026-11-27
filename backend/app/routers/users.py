"""Company admin's management of its own logins (admins and agents)."""
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..auth import Tenant, hash_password, require_admin
from ..database import get_db
from ..models import User
from ..schemas import UserCreate, UserOut, UserUpdate
from ..subscription import check_limit

router = APIRouter(prefix="/users", tags=["users"])


def _admins_left(db: Session, company_id: int, excluding: int) -> int:
    return db.scalar(
        select(func.count(User.id)).where(User.company_id == company_id, User.role == "admin", User.id != excluding)
    )


def _get_user(db: Session, user_id: int, company_id: int) -> User:
    u = db.get(User, user_id)
    if not u or u.company_id != company_id:
        raise HTTPException(404, "User not found")
    return u


@router.get("", response_model=list[UserOut])
def list_users(db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    return db.scalars(select(User).where(User.company_id == t.company_id).order_by(User.role, User.username)).all()


@router.post("", response_model=UserOut, status_code=201)
def create_user(body: UserCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    if db.scalar(select(User).where(func.lower(User.username) == body.username.lower())):
        raise HTTPException(400, "Username already taken, try another one")
    if body.role == "agent":
        check_limit(db, t.company_id, "agents")
    u = User(
        username=body.username,
        password_hash=hash_password(body.password),
        role=body.role,
        company_id=t.company_id,
    )
    db.add(u)
    db.commit()
    db.refresh(u)
    return u


@router.put("/{user_id}", response_model=UserOut)
def update_user(user_id: int, body: UserUpdate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    u = _get_user(db, user_id, t.company_id)
    if body.role and body.role != u.role:
        if u.role == "admin" and not _admins_left(db, t.company_id, u.id):
            raise HTTPException(400, "At least one admin login is needed")
        if body.role == "agent":
            check_limit(db, t.company_id, "agents")
        u.role = body.role
    if body.password:
        u.password_hash = hash_password(body.password)
    db.commit()
    db.refresh(u)
    return u


@router.delete("/{user_id}", status_code=204)
def delete_user(user_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    u = _get_user(db, user_id, t.company_id)
    if u.id == t.user.id:
        raise HTTPException(400, "You cannot delete your own login")
    db.delete(u)
    db.commit()
