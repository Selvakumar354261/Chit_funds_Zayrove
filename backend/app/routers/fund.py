"""My Balance: the admin's own money.

balance = money added by hand − money taken out by hand
        + commission share of every member who has paid an auction month in full
        − installments the admin pays on their own tickets (cash/UPI/…; not the auto 'auction adjust')
"""
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin
from ..calc import auction_installment
from ..database import get_db
from ..models import Auction, ChitGroup, Enrollment, FundEntry, Member, Payment
from ..schemas import FundEntryCreate

router = APIRouter(prefix="/fund", tags=["fund"])
ZERO = Decimal("0")


@router.get("")
def my_balance(db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    history = []
    added = withdrawn = commission = own_paid = ZERO

    for f in db.scalars(select(FundEntry).where(FundEntry.company_id == t.company_id)).all():
        amt = Decimal(f.amount)
        if amt >= 0:
            added += amt
        else:
            withdrawn += -amt
        history.append(
            {
                "kind": "add" if amt >= 0 else "withdraw",
                "id": f.id,
                "date": f.entry_date,
                "amount": amt,
                "title": "Money added" if amt >= 0 else "Money taken out",
                "detail": f.note or "",
            }
        )

    # commission is earned member by member: each auction's commission ÷ no. of months is added
    # when that member has paid that month in full (the winner's month counts once its share is cut)
    commission_pending = ZERO
    for a in db.scalars(select(Auction).join(ChitGroup).where(ChitGroup.company_id == t.company_id)).all():
        c = Decimal(a.commission or 0)
        if c <= 0:
            continue
        g = a.group
        share = (c / g.duration_months).quantize(Decimal("0.01"))
        inst = auction_installment(a, g)
        paid_members = 0
        last_paid = None
        for e in g.enrollments:
            month_pays = [p for p in e.payments if p.month_no == a.month_no]
            if sum((Decimal(p.amount) for p in month_pays), ZERO) >= inst:
                paid_members += 1
                d = max(p.paid_on for p in month_pays)
                last_paid = d if last_paid is None or d > last_paid else last_paid
        earned = share * paid_members
        commission += earned
        commission_pending += share * (g.duration_months - paid_members)
        if paid_members:
            history.append(
                {
                    "kind": "commission",
                    "id": a.id,
                    "date": last_paid,
                    "amount": earned,
                    "title": f"Commission · {g.name} M{a.month_no}",
                    "detail": f"{paid_members} of {g.duration_months} members paid in full × {share:,.0f} "
                    f"(commission {c:,.0f} ÷ {g.duration_months})",
                    "group_id": a.group_id,
                }
            )

    own = db.scalars(
        select(Payment)
        .join(Enrollment)
        .join(Member)
        .where(Member.company_id == t.company_id, Member.is_self.is_(True), Payment.mode != "auction")
    ).all()
    for p in own:
        amt = Decimal(p.amount)
        own_paid += amt
        e = p.enrollment
        history.append(
            {
                "kind": "own_installment",
                "id": p.id,
                "date": p.paid_on,
                "amount": -amt,
                "title": f"My installment · {e.group.name} M{p.month_no}",
                "detail": f"Ticket #{e.ticket_no} · receipt {p.receipt_no or ''}",
                "group_id": e.group_id,
            }
        )

    history.sort(key=lambda h: (h["date"], h["kind"] != "add"), reverse=True)
    me = db.scalar(select(Member).where(Member.company_id == t.company_id, Member.is_self.is_(True)))
    return {
        "balance": added - withdrawn + commission - own_paid,
        "added": added,
        "withdrawn": withdrawn,
        "commission": commission,
        "commission_pending": commission_pending,
        "own_paid": own_paid,
        "self_member": {"id": me.id, "name": me.name, "member_code": me.member_code} if me else None,
        "history": history,
    }


@router.post("/entries", status_code=201)
def add_entry(body: FundEntryCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    f = FundEntry(
        company_id=t.company_id,
        entry_date=body.entry_date or date.today(),
        amount=body.amount if body.kind == "add" else -body.amount,
        note=(body.note or "").strip() or None,
    )
    db.add(f)
    db.commit()
    return {"id": f.id}


@router.delete("/entries/{entry_id}", status_code=204)
def delete_entry(entry_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    f = db.get(FundEntry, entry_id)
    if not f or f.company_id != t.company_id:
        raise HTTPException(404, "Entry not found")
    db.delete(f)
    db.commit()
