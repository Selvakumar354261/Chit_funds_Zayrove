"""Due / elapsed-month calculations shared by routers."""
from datetime import date
from decimal import ROUND_HALF_UP, Decimal

from .models import Auction, ChitGroup, Enrollment

ZERO = Decimal("0")


def group_commission(g: ChitGroup) -> Decimal:
    """Commission in rupees: commission % of the chit value."""
    return (Decimal(g.chit_value) * Decimal(g.commission_pct or 0) / 100).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP
    )


def auction_installment(a: Auction, g: ChitGroup) -> Decimal:
    """(auction amount + commission) / no. of months = what every ticket pays for that month."""
    total = Decimal(a.amount) + Decimal(a.commission or 0)
    return (total / g.duration_months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def month_amounts(g: ChitGroup) -> dict[int, Decimal]:
    """Installment for each month: the auction's share where one is recorded, else the fixed amount."""
    out = {m: Decimal(g.monthly_amount) for m in range(1, g.duration_months + 1)}
    for a in g.auctions:
        if 1 <= a.month_no <= g.duration_months:
            out[a.month_no] = auction_installment(a, g)
    return out


def current_month_no(group: ChitGroup, today: date | None = None) -> int:
    """Month number the group is in today (0 = not started, capped at duration)."""
    today = today or date.today()
    if today < group.start_date:
        return 0
    n = (today.year - group.start_date.year) * 12 + (today.month - group.start_date.month) + 1
    return min(n, group.duration_months)


def enrollment_summary(e: Enrollment, today: date | None = None) -> dict:
    months = current_month_no(e.group, today)
    amounts = month_amounts(e.group)
    expected = sum((amounts[m] for m in range(1, months + 1)), ZERO)
    paid = sum((Decimal(p.amount) for p in e.payments), Decimal("0"))
    due = expected - paid
    month_paid = sum((Decimal(p.amount) for p in e.payments if p.month_no == months), Decimal("0"))
    month_balance = amounts[months] - month_paid if months else Decimal("0")
    return {
        "months_elapsed": months,
        "expected": expected,
        "total_paid": paid,
        "due": due if due > 0 else Decimal("0"),
        "advance": -due if due < 0 else Decimal("0"),
        "current_month_amount": amounts[months] if months else Decimal("0"),
        # progress on the current month's installment (members pay it in parts)
        "current_month_paid": month_paid,
        "current_month_balance": month_balance if month_balance > 0 else Decimal("0"),
    }
