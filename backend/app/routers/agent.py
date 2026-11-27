"""Read-only view for collection agents: who has to pay how much."""
from decimal import Decimal

from fastapi import APIRouter, Depends
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_company_user
from ..calc import enrollment_summary
from ..database import get_db
from ..models import ChitGroup, Enrollment, Member

router = APIRouter(prefix="/agent", tags=["agent"])


@router.get("/dues")
def agent_dues(q: str | None = None, db: Session = Depends(get_db), t: Tenant = Depends(require_company_user)):
    stmt = select(Enrollment).join(ChitGroup).join(Member).where(ChitGroup.company_id == t.company_id, ChitGroup.status == "active")
    if q and q.strip():
        like = f"%{q.strip()}%"
        stmt = stmt.where(
            or_(Member.name.ilike(like), Member.name_ta.ilike(like), Member.phone.ilike(like), ChitGroup.name.ilike(like))
        )
    items = []
    for e in db.scalars(stmt).all():
        s = enrollment_summary(e)
        items.append(
            {
                "enrollment_id": e.id,
                "member_name": e.member.name,
                "member_name_ta": e.member.name_ta,
                "member_referred_by": e.member.referred_by,
                "member_phone": e.member.phone,
                "group_name": e.group.name,
                "ticket_no": e.ticket_no,
                "monthly_amount": e.group.monthly_amount,
                "months_elapsed": s["months_elapsed"],
                "current_month_balance": s["current_month_balance"],
                "due": s["due"],
            }
        )
    # most owed first, then by name
    items.sort(key=lambda i: (-i["due"], i["member_name"].lower(), i["ticket_no"]))
    return {"items": items, "total_due": sum((i["due"] for i in items), Decimal("0"))}
