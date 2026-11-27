from collections import defaultdict
from datetime import date
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin
from ..database import get_db
from ..calc import month_amounts
from ..models import ChitGroup, Enrollment, Payment
from ..schemas import CollectIn, PaymentCreate, PaymentOut
from ..serializers import payment_out

router = APIRouter(prefix="/payments", tags=["payments"])


def _get_enrollment(db: Session, enrollment_id: int, company_id: int) -> Enrollment:
    e = db.get(Enrollment, enrollment_id)
    if not e or e.group.company_id != company_id:
        raise HTTPException(404, "Ticket not found")
    return e


def _get_payment(db: Session, payment_id: int, company_id: int) -> Payment:
    p = db.get(Payment, payment_id)
    if not p or p.enrollment.group.company_id != company_id:
        raise HTTPException(404, "Payment not found")
    return p


@router.get("", response_model=list[PaymentOut])
def list_payments(
    group_id: int | None = None,
    member_id: int | None = None,
    enrollment_id: int | None = None,
    from_date: date | None = None,
    to_date: date | None = None,
    limit: int = 500,
    db: Session = Depends(get_db),
    t: Tenant = Depends(require_admin),
):
    q = (
        select(Payment)
        .join(Enrollment)
        .join(ChitGroup)
        .where(ChitGroup.company_id == t.company_id)
        .order_by(Payment.paid_on.desc(), Payment.id.desc())
    )
    if group_id:
        q = q.where(Enrollment.group_id == group_id)
    if member_id:
        q = q.where(Enrollment.member_id == member_id)
    if enrollment_id:
        q = q.where(Payment.enrollment_id == enrollment_id)
    if from_date:
        q = q.where(Payment.paid_on >= from_date)
    if to_date:
        q = q.where(Payment.paid_on <= to_date)
    return [payment_out(p) for p in db.scalars(q.limit(limit)).all()]


@router.post("", response_model=PaymentOut, status_code=201)
def create_payment(body: PaymentCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    e = _get_enrollment(db, body.enrollment_id, t.company_id)
    g = e.group
    if body.month_no > g.duration_months:
        raise HTTPException(400, f"Month must be 1 to {g.duration_months}")

    already = sum(
        (Decimal(p.amount) for p in e.payments if p.month_no == body.month_no), Decimal("0")
    )
    balance = month_amounts(g)[body.month_no] - already
    if body.amount > balance:
        raise HTTPException(
            400, f"Month {body.month_no} balance is only ₹{balance:.2f} (already paid ₹{already:.2f})"
        )

    p = Payment(
        enrollment_id=e.id,
        month_no=body.month_no,
        amount=body.amount,
        paid_on=body.paid_on or date.today(),
        mode=body.mode,
        note=body.note,
    )
    db.add(p)
    db.flush()
    p.receipt_no = f"RC{p.paid_on.year}{p.id:06d}"
    db.commit()
    db.refresh(p)
    return payment_out(p)


@router.post("/collect", status_code=201)
def collect(body: CollectIn, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    """Record any amount on any day. It is filled into the oldest unpaid months first
    (one payment row per month touched); all rows share one receipt via batch_no."""
    e = _get_enrollment(db, body.enrollment_id, t.company_id)
    g = e.group
    amounts = month_amounts(g)

    paid: dict[int, Decimal] = defaultdict(lambda: Decimal("0"))
    for p in e.payments:
        paid[p.month_no] += Decimal(p.amount)
    remaining = sum((max(amounts[m] - paid[m], Decimal("0")) for m in range(1, g.duration_months + 1)), Decimal("0"))
    if body.amount > remaining:
        raise HTTPException(400, f"Amount is more than the total remaining ₹{remaining:.2f} for this ticket")

    left = body.amount
    rows: list[Payment] = []
    for m in range(1, g.duration_months + 1):
        balance = amounts[m] - paid[m]
        if balance <= 0:
            continue
        take = min(balance, left)
        rows.append(
            Payment(
                enrollment_id=e.id,
                month_no=m,
                amount=take,
                paid_on=body.paid_on or date.today(),
                mode=body.mode,
                note=body.note,
            )
        )
        left -= take
        if left <= 0:
            break
    db.add_all(rows)
    db.flush()
    for p in rows:
        p.receipt_no = f"RC{p.paid_on.year}{p.id:06d}"
    batch = rows[0].receipt_no
    for p in rows:
        p.batch_no = batch
    db.commit()
    return {"batch_no": batch, "total": body.amount, "payments": [payment_out(p) for p in rows]}


@router.get("/batch/{batch_no}", response_model=list[PaymentOut])
def get_batch(batch_no: str, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    rows = db.scalars(
        select(Payment)
        .join(Enrollment)
        .join(ChitGroup)
        .where(ChitGroup.company_id == t.company_id, Payment.batch_no == batch_no)
        .order_by(Payment.month_no)
    ).all()
    if not rows:
        raise HTTPException(404, "Receipt not found")
    return [payment_out(p) for p in rows]


@router.get("/{payment_id}", response_model=PaymentOut)
def get_payment(payment_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    p = _get_payment(db, payment_id, t.company_id)
    return payment_out(p)


@router.delete("/{payment_id}", status_code=204)
def delete_payment(payment_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    p = _get_payment(db, payment_id, t.company_id)
    db.delete(p)
    db.commit()
