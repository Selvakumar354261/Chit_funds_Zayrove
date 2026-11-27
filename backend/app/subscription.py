"""Subscription rules: trial, paid period, grace days, plan limits."""
import calendar
import os
from datetime import date, timedelta
from decimal import Decimal

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .models import ChitGroup, Company, Member, Plan, User

TRIAL_DAYS = int(os.getenv("TRIAL_DAYS", "14"))
# after valid_until the company keeps full access for this many days, then becomes read-only
GRACE_DAYS = int(os.getenv("GRACE_DAYS", "5"))

# created on first start when there are no plans yet; the super admin can edit them
SAMPLE_PLANS = [
    {"name": "Basic", "price_monthly": 499, "price_yearly": 4999, "max_groups": 5, "max_members": 250, "max_agents": 2},
    {"name": "Standard", "price_monthly": 999, "price_yearly": 9999, "max_groups": 20, "max_members": 1000, "max_agents": 5},
    {"name": "Premium", "price_monthly": 1999, "price_yearly": 19999, "max_groups": None, "max_members": None, "max_agents": None},
]


def add_months(d: date, months: int) -> date:
    m = d.month - 1 + months
    y = d.year + m // 12
    m = m % 12 + 1
    return date(y, m, min(d.day, calendar.monthrange(y, m)[1]))


def company_state(c: Company, today: date | None = None) -> dict:
    """status: trial | active | grace | expired | suspended.
    read_only: can look at data but not add/change anything."""
    today = today or date.today()
    days_left = (c.valid_until - today).days
    paid = bool(c.subscription_payments)
    if c.status == "suspended":
        status = "suspended"
    elif days_left >= 0:
        status = "active" if paid else "trial"
    elif -days_left <= GRACE_DAYS:
        status = "grace"
    else:
        status = "expired"
    return {
        "status": status,
        "valid_until": c.valid_until,
        "days_left": days_left,
        "grace_days": GRACE_DAYS,
        "read_only": status in ("expired", "suspended"),
    }


def usage(db: Session, company_id: int) -> dict:
    return {
        "groups": db.scalar(
            select(func.count(ChitGroup.id)).where(ChitGroup.company_id == company_id, ChitGroup.status == "active")
        ),
        "members": db.scalar(select(func.count(Member.id)).where(Member.company_id == company_id)),
        "agents": db.scalar(
            select(func.count(User.id)).where(User.company_id == company_id, User.role == "agent")
        ),
    }


LIMIT_LABEL = {"groups": "active chit groups", "members": "members", "agents": "agent logins"}


def check_limit(db: Session, company_id: int, kind: str) -> None:
    """Raise 403 if adding one more `kind` (groups | members | agents) goes over the plan."""
    c = db.get(Company, company_id)
    limit = getattr(c.plan, f"max_{kind}") if c and c.plan else None
    if limit is None:
        return
    if usage(db, company_id)[kind] >= limit:
        raise HTTPException(
            403,
            f"Your {c.plan.name} plan allows only {limit} {LIMIT_LABEL[kind]}. "
            "Please upgrade your plan to add more.",
        )


def plan_out(p: Plan | None) -> dict | None:
    if not p:
        return None
    return {
        "id": p.id,
        "name": p.name,
        "price_monthly": p.price_monthly,
        "price_yearly": p.price_yearly,
        "max_groups": p.max_groups,
        "max_members": p.max_members,
        "max_agents": p.max_agents,
        "is_active": p.is_active,
    }


def seed_plans(db: Session) -> None:
    if db.scalar(select(func.count(Plan.id))):
        return
    for p in SAMPLE_PLANS:
        db.add(Plan(**{k: (Decimal(v) if k.startswith("price") else v) for k, v in p.items()}))
    db.commit()


def trial_end(today: date | None = None) -> date:
    return (today or date.today()) + timedelta(days=TRIAL_DAYS)
