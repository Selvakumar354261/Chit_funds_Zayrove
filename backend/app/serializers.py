from decimal import Decimal

from .calc import auction_installment, current_month_no, enrollment_summary, group_commission, month_amounts
from .models import Auction, ChitGroup, Enrollment, Member, Payment


def enrollment_out(e: Enrollment) -> dict:
    return {
        "id": e.id,
        "group_id": e.group_id,
        "group_name": e.group.name,
        "member_id": e.member_id,
        "member_name": e.member.name,
        "member_name_ta": e.member.name_ta,
        "member_referred_by": e.member.referred_by,
        "member_phone": e.member.phone,
        "ticket_no": e.ticket_no,
        "joined_on": e.joined_on,
        "monthly_amount": e.group.monthly_amount,
        **enrollment_summary(e),
        **auction_info(e),
    }


def auction_info(e: Enrollment) -> dict:
    a = e.auction
    if not a:
        return {
            "auction_id": None,
            "auction_month": None,
            "auction_amount": None,
            "auction_date": None,
        }
    deduction = Decimal(a.payment.amount) if a.payment else Decimal("0")
    # what the winner had already paid for that month before the auction (not the auto adjust row)
    paid_before = sum(
        (Decimal(p.amount) for p in e.payments if p.month_no == a.month_no and p.id != a.payment_id),
        Decimal("0"),
    )
    return {
        "auction_id": a.id,
        "auction_month": a.month_no,
        "auction_amount": a.amount,
        "auction_date": a.auction_date,
        "auction_commission": a.commission or Decimal("0"),
        "auction_installment": auction_installment(a, e.group),
        "auction_paid_before": paid_before,
        "auction_deduction": deduction,
        "auction_payout": Decimal(a.amount) - deduction,
    }


def auction_out(a: Auction) -> dict:
    e = a.enrollment
    deducted = Decimal(a.payment.amount) if a.payment else Decimal("0")
    return {
        "id": a.id,
        "group_id": a.group_id,
        "group_name": a.group.name,
        "chit_value": a.group.chit_value,
        "enrollment_id": e.id,
        "ticket_no": e.ticket_no,
        "member_id": e.member_id,
        "member_name": e.member.name,
        "member_name_ta": e.member.name_ta,
        "member_referred_by": e.member.referred_by,
        "member_phone": e.member.phone,
        "month_no": a.month_no,
        "amount": a.amount,
        "commission": a.commission or Decimal("0"),
        "total_amount": Decimal(a.amount) + Decimal(a.commission or 0),  # divided among the tickets
        "installment": auction_installment(a, a.group),
        "winner_deduction": deducted,
        "payout": Decimal(a.amount) - deducted,
        "discount": Decimal(a.group.chit_value) - Decimal(a.amount),
        "auction_date": a.auction_date,
        "note": a.note,
    }


def payment_out(p: Payment) -> dict:
    e = p.enrollment
    return {
        "id": p.id,
        "enrollment_id": p.enrollment_id,
        "month_no": p.month_no,
        "amount": p.amount,
        "paid_on": p.paid_on,
        "mode": p.mode,
        "receipt_no": p.receipt_no,
        "batch_no": p.batch_no,
        "note": p.note,
        "group_id": e.group_id,
        "group_name": e.group.name,
        "member_id": e.member_id,
        "member_name": e.member.name,
        "member_name_ta": e.member.name_ta,
        "member_referred_by": e.member.referred_by,
        "member_phone": e.member.phone,
        "ticket_no": e.ticket_no,
    }


def group_out(g: ChitGroup) -> dict:
    collected = Decimal("0")
    due = Decimal("0")
    for e in g.enrollments:
        s = enrollment_summary(e)
        collected += s["total_paid"]
        due += s["due"]
    return {
        "id": g.id,
        "name": g.name,
        "chit_value": g.chit_value,
        "duration_months": g.duration_months,
        "monthly_amount": g.monthly_amount,
        "commission_pct": g.commission_pct or Decimal("0"),
        "commission_amount": group_commission(g),
        "start_date": g.start_date,
        "status": g.status,
        "created_at": g.created_at,
        "enrolled_count": len(g.enrollments),
        "current_month": current_month_no(g),
        "total_collected": collected,
        "total_due": due,
        "month_amounts": {str(k): v for k, v in month_amounts(g).items()},
    }


def member_out(m: Member) -> dict:
    due = sum((enrollment_summary(e)["due"] for e in m.enrollments), Decimal("0"))
    return {
        "id": m.id,
        "member_code": m.member_code,
        "name": m.name,
        "name_ta": m.name_ta,
        "phone": m.phone,
        "address": m.address,
        "id_doc_type": m.id_doc_type,
        "id_doc_number": m.id_doc_number,
        "id_doc_file": m.id_doc_file,
        "photo_file": m.photo_file,
        "cheque_leaf": bool(m.cheque_leaf),
        "cheque_no": m.cheque_no,
        "referred_by": m.referred_by,
        "is_self": bool(m.is_self),
        "created_at": m.created_at,
        "tickets": len(m.enrollments),
        "total_due": due,
    }
