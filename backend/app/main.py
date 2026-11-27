import os

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from sqlalchemy import text

from .database import Base, engine
from .routers import agent, auth, company, fund, groups, members, payments, reports, superadmin, users

Base.metadata.create_all(bind=engine)

# create_all doesn't add columns to existing tables; patch the members table in place
with engine.begin() as conn:
    for col in (
        "member_code VARCHAR(20)",
        "name_ta VARCHAR(100)",
        "id_doc_type VARCHAR(30)",
        "id_doc_number VARCHAR(50)",
        "id_doc_file VARCHAR(255)",
        "photo_file VARCHAR(255)",
        "cheque_leaf BOOLEAN NOT NULL DEFAULT FALSE",
        "cheque_no VARCHAR(30)",
        "referred_by VARCHAR(100)",
        "is_self BOOLEAN NOT NULL DEFAULT FALSE",
    ):
        conn.execute(text(f"ALTER TABLE members ADD COLUMN IF NOT EXISTS {col}"))
    conn.execute(text("ALTER TABLE payments ADD COLUMN IF NOT EXISTS batch_no VARCHAR(30)"))
    conn.execute(text("ALTER TABLE users ADD COLUMN IF NOT EXISTS role VARCHAR(20) NOT NULL DEFAULT 'admin'"))
    conn.execute(text("ALTER TABLE auctions ADD COLUMN IF NOT EXISTS commission NUMERIC(12, 2) NOT NULL DEFAULT 0"))
    conn.execute(text("ALTER TABLE chit_groups ADD COLUMN IF NOT EXISTS commission_pct NUMERIC(5, 2) NOT NULL DEFAULT 0"))
    conn.execute(text(
        "ALTER TABLE auctions ADD COLUMN IF NOT EXISTS payment_id INTEGER REFERENCES payments(id) ON DELETE SET NULL"
    ))
    conn.execute(text("CREATE INDEX IF NOT EXISTS ix_payments_batch_no ON payments (batch_no)"))
    # customer IDs are C + 3-digit number (LPAD would cut ids above 999, so only pad shorter ones)
    code = "'C' || CASE WHEN id < 1000 THEN LPAD(id::text, 3, '0') ELSE id::text END"
    conn.execute(text(f"UPDATE members SET member_code = {code} WHERE member_code IS NULL"))
    # convert older formats (CM00005, CM005) -> C005
    conn.execute(text(
        f"UPDATE members SET member_code = {code} WHERE member_code IN "
        "('CM' || LPAD(id::text, 5, '0'), 'CM' || LPAD(id::text, 3, '0'), 'CM' || id::text)"
    ))


def _migrate_to_companies():
    """Single-company database → multi-company: every table gets company_id, and data from before
    (if any) moves into one company. Uniques like group name / member phone become per company."""
    tenant_tables = ("users", "chit_groups", "members", "fund_entries")
    with engine.begin() as conn:
        for t in tenant_tables:
            conn.execute(text(
                f"ALTER TABLE {t} ADD COLUMN IF NOT EXISTS company_id INTEGER REFERENCES companies(id) ON DELETE CASCADE"
            ))
            conn.execute(text(f"CREATE INDEX IF NOT EXISTS ix_{t}_company_id ON {t} (company_id)"))

        orphans = sum(
            conn.scalar(text(f"SELECT COUNT(*) FROM {t} WHERE company_id IS NULL"
                             + (" AND role <> 'superadmin'" if t == "users" else "")))
            for t in tenant_tables
        )
        if orphans:
            from .subscription import trial_end

            name = os.getenv("LEGACY_COMPANY_NAME", "").strip() or "My Chit Fund"
            cid = conn.scalar(
                text("INSERT INTO companies (name, status, valid_until, next_member_no, created_at) "
                     "VALUES (:n, 'active', :v, 1, NOW()) RETURNING id"),
                {"n": name, "v": trial_end()},
            )
            for t in tenant_tables:
                extra = " AND role <> 'superadmin'" if t == "users" else ""
                conn.execute(text(f"UPDATE {t} SET company_id = :c WHERE company_id IS NULL{extra}"), {"c": cid})
            conn.execute(text(
                "UPDATE companies SET next_member_no = COALESCE((SELECT MAX(SUBSTRING(member_code FROM 2)::int) "
                "FROM members WHERE company_id = :c AND member_code ~ '^C[0-9]+$'), 0) + 1 WHERE id = :c"
            ), {"c": cid})

        for t in ("chit_groups", "members", "fund_entries"):
            conn.execute(text(f"ALTER TABLE {t} ALTER COLUMN company_id SET NOT NULL"))

        # old global uniques → per company
        conn.execute(text("ALTER TABLE chit_groups DROP CONSTRAINT IF EXISTS chit_groups_name_key"))
        conn.execute(text("ALTER TABLE members DROP CONSTRAINT IF EXISTS members_member_code_key"))
        phone_unique = conn.scalar(text(
            "SELECT indexdef LIKE 'CREATE UNIQUE%' FROM pg_indexes WHERE indexname = 'ix_members_phone'"
        ))
        if phone_unique:
            conn.execute(text("DROP INDEX ix_members_phone"))
            conn.execute(text("CREATE INDEX ix_members_phone ON members (phone)"))
        conn.execute(text("CREATE UNIQUE INDEX IF NOT EXISTS uq_company_group_name ON chit_groups (company_id, name)"))
        conn.execute(text("CREATE UNIQUE INDEX IF NOT EXISTS uq_company_member_phone ON members (company_id, phone)"))
        conn.execute(text(
            "CREATE UNIQUE INDEX IF NOT EXISTS uq_company_member_code ON members (company_id, member_code)"
        ))


_migrate_to_companies()


def _bootstrap():
    """Sample plans, and the super admin login from SUPERADMIN_USERNAME / SUPERADMIN_PASSWORD."""
    from sqlalchemy import func, select

    from .auth import hash_password
    from .database import SessionLocal
    from .models import User
    from .subscription import seed_plans

    with SessionLocal() as db:
        seed_plans(db)
        user, pw = os.getenv("SUPERADMIN_USERNAME", "").strip(), os.getenv("SUPERADMIN_PASSWORD", "")
        if user and pw and not db.scalar(select(func.count(User.id)).where(User.role == "superadmin")):
            existing = db.scalar(select(User).where(func.lower(User.username) == user.lower()))
            if existing:
                print(f"SUPERADMIN_USERNAME '{user}' is already a company login; choose another name")
            else:
                db.add(User(username=user, password_hash=hash_password(pw), role="superadmin"))
                db.commit()


_bootstrap()

app = FastAPI(title="Chit Fund API", version="2.0.0")

origins = [o.strip() for o in os.getenv("CORS_ORIGINS", "http://localhost:5173").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

for r in (auth, agent, company, fund, groups, members, payments, reports, superadmin, users):
    app.include_router(r.router, prefix="/api")


@app.get("/api/health")
def health():
    return {"status": "ok"}
