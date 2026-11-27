from collections import defaultdict
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin
from ..calc import current_month_no, enrollment_summary, month_amounts
from ..database import get_db
from ..models import ChitGroup, Enrollment, Member, Payment
from ..serializers import auction_info, enrollment_out, group_out, member_out, payment_out

router = APIRouter(prefix="/reports", tags=["reports"])

ZERO = Decimal("0")


@router.get("/dashboard")
def dashboard(db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    today = date.today()
    month_start = today.replace(day=1)

    groups = db.scalars(select(ChitGroup).where(ChitGroup.company_id == t.company_id)).all()
    total_due = ZERO
    for g in groups:
        for e in g.enrollments:
            total_due += enrollment_summary(e, today)["due"]

    def company_payments(stmt):
        return stmt.join(Enrollment, Payment.enrollment_id == Enrollment.id).join(ChitGroup).where(
            ChitGroup.company_id == t.company_id
        )

    total = func.coalesce(func.sum(Payment.amount), 0)
    collected_month = db.scalar(company_payments(select(total)).where(Payment.paid_on >= month_start))
    collected_today = db.scalar(company_payments(select(total)).where(Payment.paid_on == today))
    recent = db.scalars(company_payments(select(Payment)).order_by(Payment.id.desc()).limit(8)).all()

    return {
        "total_groups": len(groups),
        "active_groups": sum(1 for g in groups if g.status == "active"),
        "total_members": db.scalar(select(func.count(Member.id)).where(Member.company_id == t.company_id)),
        "collected_today": collected_today,
        "collected_this_month": collected_month,
        "total_due": total_due,
        "recent_payments": [payment_out(p) for p in recent],
    }


@router.get("/groups/{group_id}/ledger")
def group_ledger(group_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    """Ticket x month matrix of amounts paid."""
    g = db.get(ChitGroup, group_id)
    if not g or g.company_id != t.company_id:
        raise HTTPException(404, "Group not found")

    rows = []
    month_totals: dict[int, Decimal] = defaultdict(lambda: ZERO)
    for e in sorted(g.enrollments, key=lambda x: x.ticket_no):
        per_month: dict[int, Decimal] = defaultdict(lambda: ZERO)
        for p in e.payments:
            per_month[p.month_no] += Decimal(p.amount)
            month_totals[p.month_no] += Decimal(p.amount)
        s = enrollment_summary(e)
        rows.append(
            {
                "enrollment_id": e.id,
                "ticket_no": e.ticket_no,
                "member_id": e.member_id,
                "member_name": e.member.name,
                "member_name_ta": e.member.name_ta,
                "member_referred_by": e.member.referred_by,
                "member_phone": e.member.phone,
                "months": {str(k): v for k, v in per_month.items()},
                **s,
                **auction_info(e),
            }
        )

    return {
        "group": group_out(g),
        "months": list(range(1, g.duration_months + 1)),
        "current_month": current_month_no(g),
        "rows": rows,
        "month_totals": {str(k): v for k, v in month_totals.items()},
    }


@router.get("/members/{member_id}/statement")
def member_statement(member_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    m = db.get(Member, member_id)
    if not m or m.company_id != t.company_id:
        raise HTTPException(404, "Member not found")
    tickets = []
    for e in m.enrollments:
        amounts = month_amounts(e.group)
        paid_by_month: dict[int, Decimal] = defaultdict(lambda: ZERO)
        for p in e.payments:
            paid_by_month[p.month_no] += Decimal(p.amount)
        last = max(current_month_no(e.group), e.auction.month_no if e.auction else 0, max(paid_by_month, default=0))
        month_rows = [
            {
                "month_no": mo,
                "amount": amounts[mo],
                "paid": paid_by_month[mo],
                "balance": max(amounts[mo] - paid_by_month[mo], ZERO),
                "is_auction_month": any(a.month_no == mo for a in e.group.auctions),
                "won_here": bool(e.auction and e.auction.month_no == mo),
            }
            for mo in range(1, min(last, e.group.duration_months) + 1)
        ]
        tickets.append(
            {
                **enrollment_out(e),
                "group_start_date": e.group.start_date,
                "duration_months": e.group.duration_months,
                "month_rows": month_rows,
                "payments": [
                    payment_out(p)
                    for p in sorted(e.payments, key=lambda p: (p.paid_on, p.id), reverse=True)
                ],
            }
        )
    return {
        "member": member_out(m),
        "tickets": tickets,
        "total_paid": sum((t["total_paid"] for t in tickets), ZERO),
        "total_due": sum((t["due"] for t in tickets), ZERO),
    }


@router.get("/dues")
def dues(group_id: int | None = None, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    q = select(Enrollment).join(ChitGroup).where(ChitGroup.company_id == t.company_id, ChitGroup.status == "active")
    if group_id:
        q = q.where(Enrollment.group_id == group_id)
    items = [enrollment_out(e) for e in db.scalars(q).all()]
    items = [i for i in items if i["due"] > 0]
    items.sort(key=lambda i: i["due"], reverse=True)
    return {"items": items, "total_due": sum((i["due"] for i in items), ZERO)}


@router.get("/collections")
def collections(
    from_date: date,
    to_date: date,
    group_id: int | None = None,
    db: Session = Depends(get_db),
    t: Tenant = Depends(require_admin),
):
    q = (
        select(Payment)
        .join(Enrollment)
        .join(ChitGroup)
        .where(ChitGroup.company_id == t.company_id, Payment.paid_on >= from_date, Payment.paid_on <= to_date)
        .order_by(Payment.paid_on, Payment.id)
    )
    if group_id:
        q = q.where(Enrollment.group_id == group_id)
    payments = db.scalars(q).all()

    by_mode: dict[str, Decimal] = defaultdict(lambda: ZERO)
    by_group: dict[str, Decimal] = defaultdict(lambda: ZERO)
    by_day: dict[str, Decimal] = defaultdict(lambda: ZERO)
    for p in payments:
        amt = Decimal(p.amount)
        by_mode[p.mode] += amt
        by_group[p.enrollment.group.name] += amt
        by_day[p.paid_on.isoformat()] += amt

    return {
        "from_date": from_date,
        "to_date": to_date,
        "count": len(payments),
        "total": sum((Decimal(p.amount) for p in payments), ZERO),
        "by_mode": by_mode,
        "by_group": by_group,
        "by_day": dict(sorted(by_day.items())),
        "payments": [payment_out(p) for p in payments],
    }
