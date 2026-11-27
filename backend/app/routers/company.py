"""A company's own profile (printed on receipts) and its subscription."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin, require_company_user
from ..database import get_db
from ..models import Company
from ..schemas import CompanyProfileUpdate
from ..subscription import company_state, plan_out, usage

router = APIRouter(prefix="/company", tags=["company"])


def _out(db: Session, c: Company, with_history: bool) -> dict:
    out = {
        "id": c.id,
        "name": c.name,
        "owner_name": c.owner_name,
        "phone": c.phone,
        "email": c.email,
        "address": c.address,
        "plan": plan_out(c.plan),
        "subscription": company_state(c),
        "usage": usage(db, c.id),
    }
    if with_history:
        out["payments"] = [
            {
                "id": p.id,
                "plan_name": p.plan.name if p.plan else None,
                "amount": p.amount,
                "months": p.months,
                "period_from": p.period_from,
                "period_to": p.period_to,
                "paid_on": p.paid_on,
                "mode": p.mode,
            }
            for p in c.subscription_payments
        ]
    return out


@router.get("")
def get_company(db: Session = Depends(get_db), t: Tenant = Depends(require_company_user)):
    """Agents get it too (business name for receipts, expiry banner); the payment list is admin-only."""
    return _out(db, db.get(Company, t.company_id), with_history=t.user.role == "admin")


@router.put("")
def update_company(body: CompanyProfileUpdate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    c = db.get(Company, t.company_id)
    for k, v in body.model_dump(exclude_unset=True).items():
        setattr(c, k, (v.strip() or None) if isinstance(v, str) else v)
    if not c.name:
        c.name = "My Chit Fund"
    db.commit()
    return _out(db, c, with_history=True)
