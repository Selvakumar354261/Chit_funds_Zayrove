from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin
from ..database import get_db
from ..calc import auction_installment, group_commission
from ..subscription import check_limit
from ..models import Auction, ChitGroup, Enrollment, Member, Payment
from ..schemas import (
    AuctionCreate,
    AuctionOut,
    EnrollmentCreate,
    EnrollmentOut,
    GroupCreate,
    GroupOut,
    GroupUpdate,
)
from ..serializers import auction_out, enrollment_out, group_out

router = APIRouter(prefix="/groups", tags=["groups"])


def _get_group(db: Session, group_id: int, company_id: int) -> ChitGroup:
    g = db.get(ChitGroup, group_id)
    if not g or g.company_id != company_id:
        raise HTTPException(404, "Group not found")
    return g


@router.get("", response_model=list[GroupOut])
def list_groups(status: str | None = None, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    q = select(ChitGroup).where(ChitGroup.company_id == t.company_id).order_by(ChitGroup.created_at.desc())
    if status:
        q = q.where(ChitGroup.status == status)
    return [group_out(g) for g in db.scalars(q).all()]


@router.post("", response_model=GroupOut, status_code=201)
def create_group(body: GroupCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    if db.scalar(select(ChitGroup).where(ChitGroup.company_id == t.company_id, ChitGroup.name == body.name)):
        raise HTTPException(400, "Group name already exists")
    check_limit(db, t.company_id, "groups")
    monthly = body.monthly_amount or (body.chit_value / body.duration_months).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP
    )
    g = ChitGroup(
        company_id=t.company_id,
        name=body.name,
        chit_value=body.chit_value,
        duration_months=body.duration_months,
        monthly_amount=monthly,
        commission_pct=body.commission_pct,
        start_date=body.start_date,
    )
    db.add(g)
    db.commit()
    db.refresh(g)
    return group_out(g)


@router.get("/{group_id}", response_model=GroupOut)
def get_group(group_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    return group_out(_get_group(db, group_id, t.company_id))


@router.put("/{group_id}", response_model=GroupOut)
def update_group(group_id: int, body: GroupUpdate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    g = _get_group(db, group_id, t.company_id)
    data = body.model_dump(exclude_unset=True)
    if "name" in data and data["name"] != g.name:
        if db.scalar(select(ChitGroup).where(ChitGroup.company_id == t.company_id, ChitGroup.name == data["name"])):
            raise HTTPException(400, "Group name already exists")
    if data.get("status") == "active" and g.status != "active":
        check_limit(db, t.company_id, "groups")
    for k, v in data.items():
        setattr(g, k, v)
    db.commit()
    db.refresh(g)
    return group_out(g)


@router.delete("/{group_id}", status_code=204)
def delete_group(group_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    g = _get_group(db, group_id, t.company_id)
    has_payments = db.scalar(
        select(func.count(Payment.id)).join(Enrollment).where(Enrollment.group_id == group_id)
    )
    if has_payments:
        raise HTTPException(400, "Group has payments. Close it instead of deleting.")
    db.delete(g)
    db.commit()


# ---------- Group members (tickets) ----------
@router.get("/{group_id}/members", response_model=list[EnrollmentOut])
def list_group_members(group_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    g = _get_group(db, group_id, t.company_id)
    return [enrollment_out(e) for e in sorted(g.enrollments, key=lambda e: e.ticket_no)]


@router.post("/{group_id}/members", response_model=EnrollmentOut, status_code=201)
def add_group_member(group_id: int, body: EnrollmentCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    g = _get_group(db, group_id, t.company_id)
    if g.status != "active":
        raise HTTPException(400, "Group is closed")
    m = db.get(Member, body.member_id)
    if not m or m.company_id != t.company_id:
        raise HTTPException(404, "Member not found")
    if len(g.enrollments) >= g.duration_months:
        raise HTTPException(400, f"Group is full ({g.duration_months} tickets)")

    used = {e.ticket_no for e in g.enrollments}
    ticket = body.ticket_no
    if ticket is None:
        ticket = next(i for i in range(1, g.duration_months + 1) if i not in used)
    elif ticket > g.duration_months:
        raise HTTPException(400, f"Ticket no must be 1 to {g.duration_months}")
    elif ticket in used:
        raise HTTPException(400, f"Ticket {ticket} already taken")

    e = Enrollment(
        group_id=g.id,
        member_id=body.member_id,
        ticket_no=ticket,
        joined_on=body.joined_on or date.today(),
    )
    db.add(e)
    db.commit()
    db.refresh(e)
    return enrollment_out(e)


@router.delete("/{group_id}/members/{enrollment_id}", status_code=204)
def remove_group_member(group_id: int, enrollment_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    _get_group(db, group_id, t.company_id)
    e = db.get(Enrollment, enrollment_id)
    if not e or e.group_id != group_id:
        raise HTTPException(404, "Ticket not found")
    if e.payments:
        raise HTTPException(400, "Ticket has payments, cannot remove")
    if e.auction:
        raise HTTPException(400, "Ticket has taken the chit, delete the auction first")
    db.delete(e)
    db.commit()


# ---------- Auctions (ஏலம்) ----------
@router.get("/{group_id}/auctions", response_model=list[AuctionOut])
def list_auctions(group_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    return [auction_out(a) for a in _get_group(db, group_id, t.company_id).auctions]


@router.post("/{group_id}/auctions", response_model=AuctionOut, status_code=201)
def create_auction(group_id: int, body: AuctionCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    g = _get_group(db, group_id, t.company_id)
    e = db.get(Enrollment, body.enrollment_id)
    if not e or e.group_id != g.id:
        raise HTTPException(404, "Ticket not found in this group")
    if body.month_no > g.duration_months:
        raise HTTPException(400, f"Month must be 1 to {g.duration_months}")
    commission = group_commission(g)
    if body.amount + commission > g.chit_value:
        raise HTTPException(
            400, f"Auction amount cannot be more than ₹{Decimal(g.chit_value) - commission:,.0f} (chit value − commission)"
        )
    if any(a.month_no == body.month_no for a in g.auctions):
        raise HTTPException(400, f"Month {body.month_no} auction is already recorded")
    if e.auction:
        raise HTTPException(400, f"Ticket #{e.ticket_no} already took the chit in month {e.auction.month_no}")
    a = Auction(
        group_id=g.id,
        enrollment_id=e.id,
        month_no=body.month_no,
        amount=body.amount,
        commission=commission,
        auction_date=body.auction_date or date.today(),
        note=body.note or None,
    )
    db.add(a)
    db.flush()
    # the winner's own installment for this month is taken out of the payout
    paid = sum((Decimal(p.amount) for p in e.payments if p.month_no == a.month_no), Decimal("0"))
    deduct = auction_installment(a, g) - paid
    if deduct > 0:
        p = Payment(
            enrollment_id=e.id,
            month_no=a.month_no,
            amount=deduct,
            paid_on=a.auction_date,
            mode="auction",
            note="Deducted from auction payout",
        )
        db.add(p)
        db.flush()
        p.receipt_no = f"RC{p.paid_on.year}{p.id:06d}"
        p.batch_no = p.receipt_no
        a.payment_id = p.id
    db.commit()
    db.refresh(a)
    return auction_out(a)


@router.delete("/{group_id}/auctions/{auction_id}", status_code=204)
def delete_auction(group_id: int, auction_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    _get_group(db, group_id, t.company_id)
    a = db.get(Auction, auction_id)
    if not a or a.group_id != group_id:
        raise HTTPException(404, "Auction not found")
    if a.payment:
        db.delete(a.payment)
    db.delete(a)
    db.commit()
