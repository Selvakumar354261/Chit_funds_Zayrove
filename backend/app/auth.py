import os
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt
from dotenv import load_dotenv
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from .database import get_db
from .models import User

load_dotenv()
JWT_SECRET = os.getenv("JWT_SECRET", "dev-secret-change-me")
JWT_EXPIRE_HOURS = int(os.getenv("JWT_EXPIRE_HOURS", "12"))
ALGO = "HS256"

bearer = HTTPBearer(auto_error=False)

SUSPENDED_MSG = "This account is suspended. Please contact support."
EXPIRED_MSG = "Your subscription has expired. You can view your data, but renew the plan to add or change anything."


def hash_password(pw: str) -> str:
    return bcrypt.hashpw(pw.encode(), bcrypt.gensalt()).decode()


def verify_password(pw: str, hashed: str) -> bool:
    try:
        return bcrypt.checkpw(pw.encode(), hashed.encode())
    except ValueError:
        return False


def create_token(user: User, impersonated_by: int | None = None) -> str:
    payload = {
        "sub": str(user.id),
        "username": user.username,
        "role": user.role,
        "exp": datetime.now(timezone.utc) + timedelta(hours=JWT_EXPIRE_HOURS),
    }
    if impersonated_by:
        payload["imp"] = impersonated_by
    return jwt.encode(payload, JWT_SECRET, algorithm=ALGO)


def get_current_user(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    unauthorized = HTTPException(status.HTTP_401_UNAUTHORIZED, "Not authenticated")
    if not creds:
        raise unauthorized
    try:
        payload = jwt.decode(creds.credentials, JWT_SECRET, algorithms=[ALGO])
    except jwt.PyJWTError:
        raise unauthorized
    user = db.get(User, int(payload["sub"]))
    if not user:
        raise unauthorized
    return user


def require_superadmin(user: User = Depends(get_current_user)) -> User:
    if user.role != "superadmin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Super admin only")
    return user


@dataclass
class Tenant:
    """The logged-in company user. Every query must be filtered by `company_id`."""

    user: User
    company_id: int


def require_company_user(request: Request, user: User = Depends(get_current_user)) -> Tenant:
    """Admin or agent of a company. Suspended → nothing; expired → read only."""
    from .subscription import company_state

    if user.role == "superadmin" or not user.company_id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Super admin: use 'Login as' to open a company")
    state = company_state(user.company)
    if state["status"] == "suspended":
        raise HTTPException(status.HTTP_403_FORBIDDEN, SUSPENDED_MSG)
    if state["read_only"] and request.method not in ("GET", "HEAD", "OPTIONS"):
        raise HTTPException(status.HTTP_402_PAYMENT_REQUIRED, EXPIRED_MSG)
    return Tenant(user=user, company_id=user.company_id)


def require_admin(t: Tenant = Depends(require_company_user)) -> Tenant:
    """Agents may only use the agent endpoints."""
    if t.user.role != "admin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Admin access only")
    return t
