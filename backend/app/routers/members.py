import os
import uuid
from pathlib import Path
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import FileResponse
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..auth import Tenant, require_admin
from ..database import get_db
from ..models import Company, Member
from ..schemas import EnrollmentOut, MemberCreate, MemberOut, MemberUpdate, check_id_doc
from ..serializers import enrollment_out, member_out
from ..subscription import check_limit

router = APIRouter(prefix="/members", tags=["members"])

UPLOAD_DIR = Path(os.getenv("UPLOAD_DIR", Path(__file__).resolve().parents[2] / "uploads"))
MAX_UPLOAD = 8 * 1024 * 1024
FILE_TYPES = {"image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "application/pdf": "pdf"}
FileKind = Literal["id_doc", "photo"]


def _clear_self(db: Session, company_id: int, keep: int | None = None):
    """Only one customer record can be the admin's own."""
    for other in db.scalars(select(Member).where(Member.company_id == company_id, Member.is_self.is_(True))).all():
        if other.id != keep:
            other.is_self = False


def _get_member(db: Session, member_id: int, company_id: int) -> Member:
    m = db.get(Member, member_id)
    if not m or m.company_id != company_id:
        raise HTTPException(404, "Member not found")
    return m


@router.get("", response_model=list[MemberOut])
def list_members(q: str | None = None, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    stmt = select(Member).where(Member.company_id == t.company_id).order_by(Member.name)
    if q:
        like = f"%{q}%"
        stmt = stmt.where(
            or_(
                Member.name.ilike(like),
                Member.name_ta.ilike(like),
                Member.phone.like(like),
                Member.member_code.ilike(like),
                Member.id_doc_number.ilike(like),
            )
        )
    return [member_out(m) for m in db.scalars(stmt).all()]


@router.post("", response_model=MemberOut, status_code=201)
def create_member(body: MemberCreate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    if db.scalar(select(Member).where(Member.company_id == t.company_id, Member.phone == body.phone)):
        raise HTTPException(400, "Phone number already registered")
    check_limit(db, t.company_id, "members")
    if body.is_self:
        _clear_self(db, t.company_id)
    m = Member(**body.model_dump(), company_id=t.company_id)
    if not m.cheque_leaf:
        m.cheque_no = None
    # each company numbers its own customers: C001 … C999, then C1000
    c = db.scalar(select(Company).where(Company.id == t.company_id).with_for_update())
    m.member_code = f"C{c.next_member_no:03d}"
    c.next_member_no += 1
    db.add(m)
    db.commit()
    db.refresh(m)
    return member_out(m)


@router.get("/{member_id}", response_model=MemberOut)
def get_member(member_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    return member_out(_get_member(db, member_id, t.company_id))


@router.get("/{member_id}/tickets", response_model=list[EnrollmentOut])
def member_tickets(member_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    m = _get_member(db, member_id, t.company_id)
    return [enrollment_out(e) for e in m.enrollments]


@router.put("/{member_id}", response_model=MemberOut)
def update_member(member_id: int, body: MemberUpdate, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    m = _get_member(db, member_id, t.company_id)
    data = body.model_dump(exclude_unset=True)
    if data.get("is_self"):
        _clear_self(db, t.company_id, keep=m.id)
    if "phone" in data and data["phone"] != m.phone:
        if db.scalar(select(Member).where(Member.company_id == t.company_id, Member.phone == data["phone"])):
            raise HTTPException(400, "Phone number already registered")
    for k, v in data.items():
        setattr(m, k, v)
    try:
        m.id_doc_number = check_id_doc(m.id_doc_type, m.id_doc_number)
    except ValueError as e:
        raise HTTPException(400, str(e))
    if not m.cheque_leaf:
        m.cheque_no = None
    db.commit()
    db.refresh(m)
    return member_out(m)


@router.delete("/{member_id}", status_code=204)
def delete_member(member_id: int, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    m = _get_member(db, member_id, t.company_id)
    if m.enrollments:
        raise HTTPException(400, "Member is in a chit group, remove tickets first")
    files = [m.id_doc_file, m.photo_file]
    db.delete(m)
    db.commit()
    for f in files:
        _remove_file(f)


def _remove_file(name: str | None):
    if name:
        (UPLOAD_DIR / name).unlink(missing_ok=True)


@router.put("/{member_id}/files/{kind}", response_model=MemberOut)
async def upload_file(member_id: int, kind: FileKind, request: Request, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    """Upload the raw file as the request body, with its Content-Type (jpeg/png/webp/pdf)."""
    m = _get_member(db, member_id, t.company_id)
    ctype = request.headers.get("content-type", "").split(";")[0].strip()
    ext = FILE_TYPES.get(ctype)
    if not ext or (kind == "photo" and ext == "pdf"):
        raise HTTPException(400, "Upload a JPG, PNG or WebP image" + (" or PDF" if kind == "id_doc" else ""))
    data = await request.body()
    if not data:
        raise HTTPException(400, "Empty file")
    if len(data) > MAX_UPLOAD:
        raise HTTPException(400, "File is larger than 8 MB")
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    name = f"m{m.id}_{kind}_{uuid.uuid4().hex[:10]}.{ext}"
    (UPLOAD_DIR / name).write_bytes(data)
    attr = f"{kind}_file"
    old = getattr(m, attr)
    setattr(m, attr, name)
    db.commit()
    _remove_file(old)
    db.refresh(m)
    return member_out(m)


@router.get("/{member_id}/files/{kind}")
def get_file(member_id: int, kind: FileKind, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    name = getattr(_get_member(db, member_id, t.company_id), f"{kind}_file")
    if not name or not (UPLOAD_DIR / name).is_file():
        raise HTTPException(404, "File not found")
    return FileResponse(UPLOAD_DIR / name)


@router.delete("/{member_id}/files/{kind}", response_model=MemberOut)
def delete_file(member_id: int, kind: FileKind, db: Session = Depends(get_db), t: Tenant = Depends(require_admin)):
    m = _get_member(db, member_id, t.company_id)
    attr = f"{kind}_file"
    old = getattr(m, attr)
    setattr(m, attr, None)
    db.commit()
    _remove_file(old)
    db.refresh(m)
    return member_out(m)
