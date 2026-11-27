"""Create or reset a login.

Usage:
  python create_admin.py <username> <password> superadmin
  python create_admin.py <username> <password> [admin|agent] <company_id>
"""
import sys

from sqlalchemy import select

import app.main  # noqa: F401  (creates tables and adds new columns)
from app.auth import hash_password
from app.database import SessionLocal
from app.models import Company, User

USAGE = __doc__.split("Usage:")[1]


def main():
    args = sys.argv[1:]
    if len(args) < 3 or args[2] not in ("superadmin", "admin", "agent"):
        sys.exit("Usage:" + USAGE)
    username, password, role = args[:3]
    company_id = None
    if role != "superadmin":
        if len(args) != 4 or not args[3].isdigit():
            sys.exit("Give the company id for an admin/agent login." + "\nUsage:" + USAGE)
        company_id = int(args[3])
    db = SessionLocal()
    try:
        if company_id and not db.get(Company, company_id):
            sys.exit(f"No company with id {company_id}")
        user = db.scalar(select(User).where(User.username == username))
        if user:
            user.password_hash = hash_password(password)
            user.role = role
            user.company_id = company_id
            print(f"Password reset for '{username}' ({role})")
        else:
            db.add(User(username=username, password_hash=hash_password(password), role=role, company_id=company_id))
            print(f"{role.capitalize()} '{username}' created")
        db.commit()
    finally:
        db.close()


if __name__ == "__main__":
    main()
