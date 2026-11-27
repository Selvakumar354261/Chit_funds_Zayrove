import re
from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from .subscription import TRIAL_DAYS


class ORM(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ---------- Auth ----------
class LoginIn(BaseModel):
    username: str
    password: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    username: str
    role: str = "admin"
    company_name: str | None = None


# ---------- Groups ----------
class GroupCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    chit_value: Decimal = Field(gt=0)
    duration_months: int = Field(ge=1, le=120)
    monthly_amount: Decimal | None = Field(default=None, gt=0)  # default = value / duration
    commission_pct: Decimal = Field(default=Decimal("0"), ge=0, lt=100)
    start_date: date


class GroupUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    monthly_amount: Decimal | None = Field(default=None, gt=0)
    commission_pct: Decimal | None = Field(default=None, ge=0, lt=100)
    start_date: date | None = None
    status: Literal["active", "closed"] | None = None


class GroupOut(ORM):
    id: int
    name: str
    chit_value: Decimal
    duration_months: int
    monthly_amount: Decimal
    commission_pct: Decimal = Decimal("0")
    commission_amount: Decimal = Decimal("0")
    start_date: date
    status: str
    created_at: datetime
    enrolled_count: int = 0
    current_month: int = 0
    total_collected: Decimal = Decimal("0")
    total_due: Decimal = Decimal("0")
    month_amounts: dict[str, Decimal] = {}


# ---------- Members ----------
IdDocType = Literal["aadhaar", "pan", "voter_id", "driving_licence", "passport", "ration_card"]

ID_DOC_PATTERNS = {
    "aadhaar": (r"^\d{12}$", "Aadhaar must be 12 digits"),
    "pan": (r"^[A-Z]{5}\d{4}[A-Z]$", "PAN must look like ABCDE1234F"),
}


def check_id_doc(doc_type: str | None, number: str | None) -> str | None:
    if number is None:
        return None
    number = re.sub(r"\s+", "", number).upper()
    rule = ID_DOC_PATTERNS.get(doc_type or "")
    if rule and not re.match(rule[0], number):
        raise ValueError(rule[1])
    return number


class MemberCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    name_ta: str | None = Field(default=None, max_length=100)
    phone: str = Field(pattern=r"^\d{10}$")
    address: str = Field(min_length=1)
    id_doc_type: IdDocType
    id_doc_number: str = Field(min_length=1, max_length=50)
    cheque_leaf: bool = False
    cheque_no: str | None = Field(default=None, max_length=30)
    referred_by: str | None = Field(default=None, max_length=100)
    is_self: bool = False

    @model_validator(mode="after")
    def _doc(self):
        self.id_doc_number = check_id_doc(self.id_doc_type, self.id_doc_number)
        return self


class MemberUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    name_ta: str | None = Field(default=None, max_length=100)
    phone: str | None = Field(default=None, pattern=r"^\d{10}$")
    address: str | None = None
    id_doc_type: IdDocType | None = None
    id_doc_number: str | None = Field(default=None, min_length=1, max_length=50)
    cheque_leaf: bool | None = None
    cheque_no: str | None = Field(default=None, max_length=30)
    referred_by: str | None = Field(default=None, max_length=100)
    is_self: bool | None = None


class MemberOut(ORM):
    id: int
    member_code: str | None
    name: str
    name_ta: str | None = None
    phone: str
    address: str | None
    id_doc_type: str | None
    id_doc_number: str | None
    id_doc_file: str | None
    photo_file: str | None
    cheque_leaf: bool
    cheque_no: str | None
    referred_by: str | None
    is_self: bool = False
    created_at: datetime
    tickets: int = 0
    total_due: Decimal = Decimal("0")


# ---------- Enrollments ----------
class EnrollmentCreate(BaseModel):
    member_id: int
    ticket_no: int | None = Field(default=None, ge=1)  # auto next if empty
    joined_on: date | None = None


class EnrollmentOut(BaseModel):
    id: int
    group_id: int
    group_name: str
    member_id: int
    member_name: str
    member_name_ta: str | None = None
    member_referred_by: str | None = None
    member_phone: str
    ticket_no: int
    joined_on: date
    monthly_amount: Decimal
    months_elapsed: int
    expected: Decimal
    total_paid: Decimal
    due: Decimal
    advance: Decimal
    current_month_paid: Decimal = Decimal("0")
    current_month_balance: Decimal = Decimal("0")
    current_month_amount: Decimal = Decimal("0")
    # set once this ticket has taken the chit in an auction
    auction_id: int | None = None
    auction_month: int | None = None
    auction_amount: Decimal | None = None
    auction_date: date | None = None
    auction_commission: Decimal | None = None
    auction_installment: Decimal | None = None
    auction_paid_before: Decimal | None = None
    auction_deduction: Decimal | None = None
    auction_payout: Decimal | None = None


# ---------- Payments ----------
class PaymentCreate(BaseModel):
    enrollment_id: int
    month_no: int = Field(ge=1)
    amount: Decimal = Field(gt=0)
    paid_on: date | None = None
    mode: Literal["cash", "upi", "bank", "cheque"] = "cash"
    note: str | None = None


class CollectIn(BaseModel):
    """Any amount, any day: filled into the oldest unpaid months first."""

    enrollment_id: int
    amount: Decimal = Field(gt=0)
    paid_on: date | None = None
    mode: Literal["cash", "upi", "bank", "cheque"] = "cash"
    note: str | None = None


class PaymentOut(BaseModel):
    id: int
    enrollment_id: int
    month_no: int
    amount: Decimal
    paid_on: date
    mode: str
    receipt_no: str | None
    batch_no: str | None = None
    note: str | None
    group_id: int
    group_name: str
    member_id: int
    member_name: str
    member_name_ta: str | None = None
    member_referred_by: str | None = None
    member_phone: str
    ticket_no: int


# ---------- Auctions ----------
class AuctionCreate(BaseModel):
    enrollment_id: int
    month_no: int = Field(ge=1)
    amount: Decimal = Field(gt=0)  # final auction amount; commission comes from the group
    auction_date: date | None = None
    note: str | None = None


class AuctionOut(BaseModel):
    id: int
    group_id: int
    group_name: str
    chit_value: Decimal
    enrollment_id: int
    ticket_no: int
    member_id: int
    member_name: str
    member_name_ta: str | None = None
    member_referred_by: str | None = None
    member_phone: str
    month_no: int
    amount: Decimal
    commission: Decimal = Decimal("0")
    total_amount: Decimal
    installment: Decimal
    winner_deduction: Decimal = Decimal("0")
    payout: Decimal
    discount: Decimal
    auction_date: date
    note: str | None


# ---------- Users ----------
class UserCreate(BaseModel):
    username: str = Field(min_length=3, max_length=50, pattern=r"^[A-Za-z0-9_.-]+$")
    password: str = Field(min_length=6, max_length=100)
    role: Literal["admin", "agent"] = "agent"


class UserUpdate(BaseModel):
    password: str | None = Field(default=None, min_length=6, max_length=100)
    role: Literal["admin", "agent"] | None = None


class UserOut(ORM):
    id: int
    username: str
    role: str


# ---------- My Balance ----------
class FundEntryCreate(BaseModel):
    kind: Literal["add", "withdraw"] = "add"
    amount: Decimal = Field(gt=0)
    entry_date: date | None = None
    note: str | None = Field(default=None, max_length=300)


# ---------- Company (own profile) ----------
class CompanyProfileUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=150)
    owner_name: str | None = Field(default=None, max_length=100)
    phone: str | None = Field(default=None, max_length=15)
    email: str | None = Field(default=None, max_length=150)
    address: str | None = Field(default=None, max_length=500)


# ---------- Super admin ----------
class PlanIn(BaseModel):
    name: str = Field(min_length=1, max_length=50)
    price_monthly: Decimal = Field(ge=0)
    price_yearly: Decimal = Field(ge=0)
    max_groups: int | None = Field(default=None, ge=1)  # empty = unlimited
    max_members: int | None = Field(default=None, ge=1)
    max_agents: int | None = Field(default=None, ge=0)
    is_active: bool = True


class CompanyCreate(BaseModel):
    name: str = Field(min_length=1, max_length=150)
    owner_name: str | None = Field(default=None, max_length=100)
    phone: str | None = Field(default=None, max_length=15)
    email: str | None = Field(default=None, max_length=150)
    address: str | None = Field(default=None, max_length=500)
    plan_id: int | None = None
    trial_days: int = Field(default=TRIAL_DAYS, ge=0, le=365)
    notes: str | None = None
    # the company's first admin login
    admin_username: str = Field(min_length=3, max_length=50, pattern=r"^[A-Za-z0-9_.-]+$")
    admin_password: str = Field(min_length=6, max_length=100)


class CompanyUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=150)
    owner_name: str | None = Field(default=None, max_length=100)
    phone: str | None = Field(default=None, max_length=15)
    email: str | None = Field(default=None, max_length=150)
    address: str | None = Field(default=None, max_length=500)
    plan_id: int | None = None
    status: Literal["active", "suspended"] | None = None
    valid_until: date | None = None
    notes: str | None = None


class SubscriptionPaymentIn(BaseModel):
    plan_id: int | None = None  # default: the company's current plan
    months: int = Field(default=1, ge=1, le=60)
    amount: Decimal | None = Field(default=None, ge=0)  # default: plan price
    paid_on: date | None = None
    mode: Literal["cash", "upi", "bank", "cheque"] = "upi"
    note: str | None = Field(default=None, max_length=300)


class PasswordReset(BaseModel):
    password: str = Field(min_length=6, max_length=100)
