"""Super admin: companies (subscribers), plans and subscription payments."""
from datetime import date, timedelta
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..auth import create_token, hash_password, require_superadmin
from ..database import get_db
from ..models import ChitGroup, Company, Member, Plan, SubscriptionPayment, User
from ..schemas import CompanyCreate, CompanyUpdate, PasswordReset, PlanIn, SubscriptionPaymentIn
from ..subscription import add_months, company_state, plan_out, usage
from .members import _remove_file

router = APIRouter(prefix="/super", tags=["super admin"], dependencies=[Depends(require_superadmin)])
ZERO = Decimal("0")
EXPIRING_DAYS = 7


def _get_company(db: Session, company_id: int) -> Company:
    c = db.get(Company, company_id)
    if not c:
        raise HTTPException(404, "Company not found")
    return c


def _get_plan(db: Session, plan_id: int) -> Plan:
    p = db.get(Plan, plan_id)
    if not p:
        raise HTTPException(404, "Plan not found")
    return p


def _payment_out(p: SubscriptionPayment) -> dict:
    return {
        "id": p.id,
        "company_id": p.company_id,
        "company_name": p.company.name,
        "plan_name": p.plan.name if p.plan else None,
        "amount": p.amount,
        "months": p.months,
        "period_from": p.period_from,
        "period_to": p.period_to,
        "paid_on": p.paid_on,
        "mode": p.mode,
        "note": p.note,
    }


def _company_out(db: Session, c: Company, detail: bool = False) -> dict:
    out = {
        "id": c.id,
        "name": c.name,
        "owner_name": c.owner_name,
        "phone": c.phone,
        "email": c.email,
        "address": c.address,
        "notes": c.notes,
        "status": c.status,
        "plan": plan_out(c.plan),
        "subscription": company_state(c),
        "usage": usage(db, c.id),
        "total_paid": sum((Decimal(p.amount) for p in c.subscription_payments), ZERO),
        "created_at": c.created_at,
    }
    if detail:
        out["payments"] = [_payment_out(p) for p in c.subscription_payments]
        out["users"] = [
            {"id": u.id, "username": u.username, "role": u.role}
            for u in db.scalars(select(User).where(User.company_id == c.id).order_by(User.role, User.username))
        ]
    return out


# ---------- Dashboard ----------
@router.get("/dashboard")
def dashboard(db: Session = Depends(get_db)):
    today = date.today()
    companies = db.scalars(select(Company)).all()
    states = {c.id: company_state(c, today) for c in companies}
    counts = {s: 0 for s in ("trial", "active", "grace", "expired", "suspended")}
    for s in states.values():
        counts[s["status"]] += 1

    def revenue(since: date | None = None):
        q = select(func.coalesce(func.sum(SubscriptionPayment.amount), 0))
        if since:
            q = q.where(SubscriptionPayment.paid_on >= since)
        return db.scalar(q)

    expiring = [
        c for c in companies
        if states[c.id]["status"] in ("trial", "active") and states[c.id]["days_left"] <= EXPIRING_DAYS
    ]
    overdue = [c for c in companies if states[c.id]["status"] in ("grace", "expired")]
    recent = db.scalars(select(SubscriptionPayment).order_by(SubscriptionPayment.id.desc()).limit(8)).all()
    return {
        "total_companies": len(companies),
        "counts": counts,
        "revenue_this_month": revenue(today.replace(day=1)),
        "revenue_this_year": revenue(today.replace(month=1, day=1)),
        "revenue_total": revenue(),
        "total_members": db.scalar(select(func.count(Member.id))),
        "total_groups": db.scalar(select(func.count(ChitGroup.id))),
        "expiring_soon": [_company_out(db, c) for c in sorted(expiring, key=lambda c: c.valid_until)],
        "overdue": [_company_out(db, c) for c in sorted(overdue, key=lambda c: c.valid_until)],
        "recent_payments": [_payment_out(p) for p in recent],
    }


# ---------- Plans ----------
@router.get("/plans")
def list_plans(db: Session = Depends(get_db)):
    plans = db.scalars(select(Plan).order_by(Plan.price_monthly)).all()
    used = dict(db.execute(select(Company.plan_id, func.count(Company.id)).group_by(Company.plan_id)).all())
    return [{**plan_out(p), "companies": used.get(p.id, 0)} for p in plans]


@router.post("/plans", status_code=201)
def create_plan(body: PlanIn, db: Session = Depends(get_db)):
    if db.scalar(select(Plan).where(Plan.name == body.name)):
        raise HTTPException(400, "Plan name already exists")
    p = Plan(**body.model_dump())
    db.add(p)
    db.commit()
    return plan_out(p)


@router.put("/plans/{plan_id}")
def update_plan(plan_id: int, body: PlanIn, db: Session = Depends(get_db)):
    p = _get_plan(db, plan_id)
    if body.name != p.name and db.scalar(select(Plan).where(Plan.name == body.name)):
        raise HTTPException(400, "Plan name already exists")
    for k, v in body.model_dump().items():
        setattr(p, k, v)
    db.commit()
    return plan_out(p)


@router.delete("/plans/{plan_id}", status_code=204)
def delete_plan(plan_id: int, db: Session = Depends(get_db)):
    p = _get_plan(db, plan_id)
    in_use = db.scalar(select(func.count(Company.id)).where(Company.plan_id == plan_id)) or db.scalar(
        select(func.count(SubscriptionPayment.id)).where(SubscriptionPayment.plan_id == plan_id)
    )
    if in_use:
        raise HTTPException(400, "Plan is in use. Turn off 'Available' instead of deleting.")
    db.delete(p)
    db.commit()


# ---------- Companies ----------
@router.get("/companies")
def list_companies(q: str | None = None, db: Session = Depends(get_db)):
    stmt = select(Company).order_by(Company.name)
    if q and q.strip():
        like = f"%{q.strip()}%"
        stmt = stmt.where(Company.name.ilike(like) | Company.owner_name.ilike(like) | Company.phone.ilike(like))
    return [_company_out(db, c) for c in db.scalars(stmt).all()]


@router.post("/companies", status_code=201)
def create_company(body: CompanyCreate, db: Session = Depends(get_db)):
    if db.scalar(select(User).where(func.lower(User.username) == body.admin_username.lower())):
        raise HTTPException(400, f"Username '{body.admin_username}' is already taken")
    if body.plan_id:
        _get_plan(db, body.plan_id)
    data = body.model_dump(exclude={"admin_username", "admin_password", "trial_days"})
    c = Company(**data, status="active", valid_until=date.today() + timedelta(days=body.trial_days))
    db.add(c)
    db.flush()
    db.add(
        User(
            username=body.admin_username,
            password_hash=hash_password(body.admin_password),
            role="admin",
            company_id=c.id,
        )
    )
    db.commit()
    return _company_out(db, c, detail=True)


@router.get("/companies/{company_id}")
def get_company(company_id: int, db: Session = Depends(get_db)):
    return _company_out(db, _get_company(db, company_id), detail=True)


@router.put("/companies/{company_id}")
def update_company(company_id: int, body: CompanyUpdate, db: Session = Depends(get_db)):
    c = _get_company(db, company_id)
    data = body.model_dump(exclude_unset=True)
    if data.get("plan_id"):
        _get_plan(db, data["plan_id"])
    if "valid_until" in data and data["valid_until"] is None:
        del data["valid_until"]
    for k, v in data.items():
        setattr(c, k, v)
    db.commit()
    return _company_out(db, c, detail=True)


@router.delete("/companies/{company_id}", status_code=204)
def delete_company(company_id: int, db: Session = Depends(get_db)):
    """Deletes the company and ALL its data. Only allowed once it is suspended."""
    c = _get_company(db, company_id)
    if c.status != "suspended":
        raise HTTPException(400, "Suspend the company first. Deleting removes all its data for ever.")
    members = db.scalars(select(Member).where(Member.company_id == c.id)).all()
    files = [f for m in members for f in (m.id_doc_file, m.photo_file)]
    # remove in dependency order: groups (with tickets, payments, auctions) → members → the rest
    for g in db.scalars(select(ChitGroup).where(ChitGroup.company_id == c.id)).all():
        db.delete(g)
    db.flush()
    for m in members:
        db.delete(m)
    db.flush()
    db.delete(c)
    db.commit()
    for f in files:
        _remove_file(f)


@router.post("/companies/{company_id}/payments", status_code=201)
def add_payment(company_id: int, body: SubscriptionPaymentIn, db: Session = Depends(get_db)):
    """Record money received from the company and extend its subscription."""
    c = _get_company(db, company_id)
    plan = _get_plan(db, body.plan_id) if body.plan_id else c.plan
    if not plan:
        raise HTTPException(400, "Choose a plan for this company first")
    amount = body.amount
    if amount is None:
        if body.months % 12 == 0:
            amount = Decimal(plan.price_yearly) * (body.months // 12)
        else:
            amount = Decimal(plan.price_monthly) * body.months
    today = date.today()
    # renewing early adds on after the current end; renewing late starts today
    start = c.valid_until + timedelta(days=1) if c.valid_until >= today else today
    end = add_months(start, body.months) - timedelta(days=1)
    p = SubscriptionPayment(
        company_id=c.id,
        plan_id=plan.id,
        amount=amount,
        months=body.months,
        period_from=start,
        period_to=end,
        previous_valid_until=c.valid_until,
        paid_on=body.paid_on or today,
        mode=body.mode,
        note=(body.note or "").strip() or None,
    )
    db.add(p)
    c.plan_id = plan.id
    c.valid_until = end
    db.commit()
    db.refresh(c)
    return _company_out(db, c, detail=True)


@router.delete("/companies/{company_id}/payments/{payment_id}", status_code=204)
def delete_payment(company_id: int, payment_id: int, db: Session = Depends(get_db)):
    """Only the latest payment can be removed; the end date goes back to what it was."""
    c = _get_company(db, company_id)
    p = db.get(SubscriptionPayment, payment_id)
    if not p or p.company_id != c.id:
        raise HTTPException(404, "Payment not found")
    latest = max(c.subscription_payments, key=lambda x: x.id)
    if p.id != latest.id:
        raise HTTPException(400, "Only the latest payment can be deleted")
    if p.previous_valid_until and c.valid_until == p.period_to:
        c.valid_until = p.previous_valid_until
    db.delete(p)
    db.commit()


@router.post("/companies/{company_id}/login-as")
def login_as(company_id: int, db: Session = Depends(get_db), me: User = Depends(require_superadmin)):
    """Open the company's app as its admin, to help with support."""
    c = _get_company(db, company_id)
    admin = db.scalar(select(User).where(User.company_id == c.id, User.role == "admin").order_by(User.id))
    if not admin:
        raise HTTPException(400, "This company has no admin login")
    return {
        "access_token": create_token(admin, impersonated_by=me.id),
        "username": admin.username,
        "role": admin.role,
        "company_name": c.name,
    }


@router.put("/users/{user_id}/password", status_code=204)
def reset_password(user_id: int, body: PasswordReset, db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if not u or not u.company_id:
        raise HTTPException(404, "User not found")
    u.password_hash = hash_password(body.password)
    db.commit()
