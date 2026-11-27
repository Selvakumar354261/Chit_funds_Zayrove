from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .database import Base


class Plan(Base):
    """Subscription plan the super admin sells. A limit of None = unlimited."""

    __tablename__ = "plans"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(50), unique=True)
    price_monthly: Mapped[Decimal] = mapped_column(Numeric(10, 2), default=0)
    price_yearly: Mapped[Decimal] = mapped_column(Numeric(10, 2), default=0)
    max_groups: Mapped[int | None] = mapped_column(Integer, nullable=True)
    max_members: Mapped[int | None] = mapped_column(Integer, nullable=True)
    max_agents: Mapped[int | None] = mapped_column(Integer, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)


class Company(Base):
    """A subscriber: one chit fund business. All its data is kept apart from other companies."""

    __tablename__ = "companies"

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(150))  # business name, printed on receipts
    owner_name: Mapped[str | None] = mapped_column(String(100), nullable=True)
    phone: Mapped[str | None] = mapped_column(String(15), nullable=True)
    email: Mapped[str | None] = mapped_column(String(150), nullable=True)
    address: Mapped[str | None] = mapped_column(Text, nullable=True)  # second line on receipts
    plan_id: Mapped[int | None] = mapped_column(ForeignKey("plans.id"), nullable=True)
    status: Mapped[str] = mapped_column(String(20), default="active")  # active | suspended
    # last day the company can use the app fully (trial end, or end of the paid period)
    valid_until: Mapped[date] = mapped_column(Date)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)  # super admin's own notes
    next_member_no: Mapped[int] = mapped_column(Integer, default=1)  # for C001, C002 … per company
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    plan: Mapped[Plan | None] = relationship()
    subscription_payments: Mapped[list["SubscriptionPayment"]] = relationship(
        back_populates="company", cascade="all, delete-orphan", order_by="SubscriptionPayment.id.desc()"
    )


class SubscriptionPayment(Base):
    """Money a company paid the super admin (entered by hand). Each one extends valid_until."""

    __tablename__ = "subscription_payments"

    id: Mapped[int] = mapped_column(primary_key=True)
    company_id: Mapped[int] = mapped_column(ForeignKey("companies.id", ondelete="CASCADE"), index=True)
    plan_id: Mapped[int | None] = mapped_column(ForeignKey("plans.id"), nullable=True)
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    months: Mapped[int] = mapped_column(Integer)
    period_from: Mapped[date] = mapped_column(Date)
    period_to: Mapped[date] = mapped_column(Date)
    # valid_until before this payment, so deleting it can put the date back
    previous_valid_until: Mapped[date | None] = mapped_column(Date, nullable=True)
    paid_on: Mapped[date] = mapped_column(Date, default=date.today, index=True)
    mode: Mapped[str] = mapped_column(String(20), default="upi")  # cash | upi | bank | cheque
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    company: Mapped[Company] = relationship(back_populates="subscription_payments")
    plan: Mapped[Plan | None] = relationship()


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    # usernames are unique across all companies, so login needs no company code
    username: Mapped[str] = mapped_column(String(50), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(String(20), default="admin")  # superadmin | admin | agent
    # None only for super admins
    company_id: Mapped[int | None] = mapped_column(
        ForeignKey("companies.id", ondelete="CASCADE"), index=True, nullable=True
    )

    company: Mapped[Company | None] = relationship()


class ChitGroup(Base):
    __tablename__ = "chit_groups"
    __table_args__ = (UniqueConstraint("company_id", "name", name="uq_company_group_name"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    company_id: Mapped[int] = mapped_column(ForeignKey("companies.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(100))
    chit_value: Mapped[Decimal] = mapped_column(Numeric(12, 2))
    duration_months: Mapped[int] = mapped_column(Integer)
    monthly_amount: Mapped[Decimal] = mapped_column(Numeric(12, 2))
    # company commission for every auction, as % of chit value (10% of 1,00,000 -> bidding starts at 90,000)
    commission_pct: Mapped[Decimal] = mapped_column(Numeric(5, 2), default=0)
    start_date: Mapped[date] = mapped_column(Date)
    status: Mapped[str] = mapped_column(String(20), default="active")  # active | closed
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    enrollments: Mapped[list["Enrollment"]] = relationship(
        back_populates="group", cascade="all, delete-orphan"
    )
    auctions: Mapped[list["Auction"]] = relationship(
        back_populates="group", cascade="all, delete-orphan", order_by="Auction.month_no"
    )


class Member(Base):
    __tablename__ = "members"
    __table_args__ = (
        UniqueConstraint("company_id", "phone", name="uq_company_member_phone"),
        UniqueConstraint("company_id", "member_code", name="uq_company_member_code"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    company_id: Mapped[int] = mapped_column(ForeignKey("companies.id", ondelete="CASCADE"), index=True)
    member_code: Mapped[str | None] = mapped_column(String(20), nullable=True)  # C001 (per company)
    name: Mapped[str] = mapped_column(String(100))
    name_ta: Mapped[str | None] = mapped_column(String(100), nullable=True)  # name in Tamil script
    phone: Mapped[str] = mapped_column(String(15), index=True)
    address: Mapped[str | None] = mapped_column(Text, nullable=True)
    # KYC: any one ID document
    id_doc_type: Mapped[str | None] = mapped_column(String(30), nullable=True)
    id_doc_number: Mapped[str | None] = mapped_column(String(50), nullable=True)
    id_doc_file: Mapped[str | None] = mapped_column(String(255), nullable=True)
    photo_file: Mapped[str | None] = mapped_column(String(255), nullable=True)
    cheque_leaf: Mapped[bool] = mapped_column(Boolean, default=False)
    cheque_no: Mapped[str | None] = mapped_column(String(30), nullable=True)
    referred_by: Mapped[str | None] = mapped_column(String(100), nullable=True)
    # the admin's own customer record: installments paid on its tickets come out of My Balance
    is_self: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    enrollments: Mapped[list["Enrollment"]] = relationship(back_populates="member")


class Enrollment(Base):
    """A member's ticket in a chit group. One member can hold multiple tickets."""

    __tablename__ = "enrollments"
    __table_args__ = (UniqueConstraint("group_id", "ticket_no", name="uq_group_ticket"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    group_id: Mapped[int] = mapped_column(ForeignKey("chit_groups.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id"))
    ticket_no: Mapped[int] = mapped_column(Integer)
    joined_on: Mapped[date] = mapped_column(Date, default=date.today)

    group: Mapped[ChitGroup] = relationship(back_populates="enrollments")
    member: Mapped[Member] = relationship(back_populates="enrollments")
    payments: Mapped[list["Payment"]] = relationship(
        back_populates="enrollment", cascade="all, delete-orphan"
    )
    auction: Mapped["Auction | None"] = relationship(
        back_populates="enrollment", cascade="all, delete-orphan", uselist=False
    )


class Payment(Base):
    __tablename__ = "payments"

    id: Mapped[int] = mapped_column(primary_key=True)
    enrollment_id: Mapped[int] = mapped_column(ForeignKey("enrollments.id", ondelete="CASCADE"))
    month_no: Mapped[int] = mapped_column(Integer)
    amount: Mapped[Decimal] = mapped_column(Numeric(12, 2))
    paid_on: Mapped[date] = mapped_column(Date, default=date.today, index=True)
    mode: Mapped[str] = mapped_column(String(20), default="cash")  # cash | upi | bank | cheque
    receipt_no: Mapped[str | None] = mapped_column(String(30), unique=True, nullable=True)
    # one collection spread over several months shares a batch_no (= receipt no of its first row)
    batch_no: Mapped[str | None] = mapped_column(String(30), index=True, nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    enrollment: Mapped[Enrollment] = relationship(back_populates="payments")


class Auction(Base):
    """Monthly chit auction (ஏலம்): which ticket took the chit that month, and for how much."""

    __tablename__ = "auctions"
    __table_args__ = (UniqueConstraint("group_id", "month_no", name="uq_group_auction_month"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    group_id: Mapped[int] = mapped_column(ForeignKey("chit_groups.id", ondelete="CASCADE"), index=True)
    # a ticket can take the chit only once
    enrollment_id: Mapped[int] = mapped_column(
        ForeignKey("enrollments.id", ondelete="CASCADE"), unique=True
    )
    month_no: Mapped[int] = mapped_column(Integer)
    amount: Mapped[Decimal] = mapped_column(Numeric(12, 2))  # final auction amount (what the bid closed at)
    # group commission (in rupees) at the time of the auction
    commission: Mapped[Decimal] = mapped_column(Numeric(12, 2), default=0)
    # the winner's own installment for this month, deducted from the payout (recorded as a payment)
    payment_id: Mapped[int | None] = mapped_column(
        ForeignKey("payments.id", ondelete="SET NULL"), nullable=True
    )
    auction_date: Mapped[date] = mapped_column(Date, default=date.today)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)

    group: Mapped[ChitGroup] = relationship(back_populates="auctions")
    enrollment: Mapped[Enrollment] = relationship(back_populates="auction")
    payment: Mapped["Payment | None"] = relationship(foreign_keys=[payment_id])


class FundEntry(Base):
    """Money the admin adds to (or takes out of) My Balance by hand."""

    __tablename__ = "fund_entries"

    id: Mapped[int] = mapped_column(primary_key=True)
    company_id: Mapped[int] = mapped_column(ForeignKey("companies.id", ondelete="CASCADE"), index=True)
    entry_date: Mapped[date] = mapped_column(Date, default=date.today, index=True)
    amount: Mapped[Decimal] = mapped_column(Numeric(12, 2))  # + added, − taken out
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
