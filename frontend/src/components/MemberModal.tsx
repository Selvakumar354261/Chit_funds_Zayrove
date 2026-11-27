import { useEffect, useMemo, useState, type FormEvent } from "react";
import { api, errMsg } from "../api/client";
import type { IdDocType, Member } from "../types";
import { idDocLabel } from "../utils/format";
import { toTamil } from "../utils/transliterate";
import { openMemberFile, uploadMemberFile, useMemberFile, type FileKind } from "./MemberFiles";
import Modal from "./Modal";

const MAX_FILE = 8 * 1024 * 1024;

const docHint: Partial<Record<IdDocType, string>> = {
  aadhaar: "12 digits",
  pan: "e.g. ABCDE1234F",
};

export default function MemberModal({
  member,
  onClose,
  onSaved,
}: {
  member: Member | null;
  onClose: () => void;
  onSaved: (m: Member) => void;
}) {
  // after a create, later saves become updates (e.g. retry when an upload failed)
  const [current, setCurrent] = useState(member);
  const [name, setName] = useState(member?.name ?? "");
  // Tamil name: saved value, else converted from the English name; follows the English
  // field as you type until you edit it yourself (same as the mobile app)
  const [nameTa, setNameTa] = useState(member?.name_ta?.trim() ? member.name_ta : toTamil(member?.name ?? ""));
  const [nameTaEdited, setNameTaEdited] = useState(!!member?.name_ta?.trim());
  const [phone, setPhone] = useState(member?.phone ?? "");
  const [address, setAddress] = useState(member?.address ?? "");
  const [docType, setDocType] = useState<IdDocType | "">(member?.id_doc_type ?? "");
  const [docNumber, setDocNumber] = useState(member?.id_doc_number ?? "");
  const [docFile, setDocFile] = useState<File | null>(null);
  const [photo, setPhoto] = useState<File | null>(null);
  const [chequeLeaf, setChequeLeaf] = useState(member?.cheque_leaf ?? false);
  const [chequeNo, setChequeNo] = useState(member?.cheque_no ?? "");
  const [referredBy, setReferredBy] = useState(member?.referred_by ?? "");
  const [isSelf, setIsSelf] = useState(member?.is_self ?? false);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const photoUrl = useMemberFile(current?.id ?? 0, "photo", current?.photo_file ?? null);
  const localPhoto = useMemo(() => (photo ? URL.createObjectURL(photo) : null), [photo]);
  useEffect(() => () => void (localPhoto && URL.revokeObjectURL(localPhoto)), [localPhoto]);
  const photoPreview = localPhoto ?? photoUrl;
  // a member created here whose upload failed still exists, so the caller must hear about it
  const close = () => (current && !member ? onSaved(current) : onClose());

  const pickFile = (set: (f: File | null) => void) => (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0] ?? null;
    if (f && f.size > MAX_FILE) {
      setError(`${f.name} is larger than 8 MB`);
      e.target.value = "";
      return;
    }
    setError("");
    set(f);
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    e.stopPropagation(); // React events bubble out of portals into a surrounding form
    setBusy(true);
    setError("");
    const body = {
      name,
      name_ta: nameTa.trim() || null,
      phone,
      address,
      id_doc_type: docType,
      id_doc_number: docNumber,
      cheque_leaf: chequeLeaf,
      cheque_no: chequeLeaf ? chequeNo || null : null,
      referred_by: referredBy || null,
      is_self: isSelf,
    };
    let saved: Member;
    try {
      saved = current
        ? (await api.put<Member>(`/members/${current.id}`, body)).data
        : (await api.post<Member>("/members", body)).data;
      setCurrent(saved);
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
      return;
    }
    const uploads: [FileKind, File | null, (f: null) => void][] = [
      ["id_doc", docFile, setDocFile],
      ["photo", photo, setPhoto],
    ];
    for (const [kind, f, clear] of uploads) {
      if (!f) continue;
      try {
        saved = (await uploadMemberFile(saved.id, kind, f)).data;
        setCurrent(saved);
        clear(null);
      } catch (err) {
        setError(`Details saved, but ${kind === "photo" ? "photo" : "document"} upload failed: ${errMsg(err)}`);
        setBusy(false);
        return;
      }
    }
    onSaved(saved);
  };

  return (
    <Modal
      title={current ? `Edit member · ${current.member_code ?? ""}` : "New member"}
      onClose={close}
      wide
    >
      <form onSubmit={submit} onKeyDown={(e) => e.stopPropagation()}>
        {error && <div className="alert error">{error}</div>}
        {!current && <p className="sub" style={{ marginTop: 0 }}>Customer ID is generated automatically on save.</p>}

        <div className="form-grid">
          <label className="field">
            Full name
            <input
              value={name}
              onChange={(e) => {
                setName(e.target.value);
                if (!nameTaEdited) setNameTa(toTamil(e.target.value.trim()));
              }}
              required
              autoFocus
            />
          </label>
          <label className="field">
            <span>
              Referred by <span className="hint">optional</span>
            </span>
            <input value={referredBy} onChange={(e) => setReferredBy(e.target.value)} />
          </label>
        </div>
        <div className="form-grid" style={{ marginTop: 12 }}>
          <label className="field">
            <span>
              Phone <span className="hint">10 digits</span>
            </span>
            <input
              value={phone}
              onChange={(e) => setPhone(e.target.value.replace(/\D/g, "").slice(0, 10))}
              pattern="\d{10}"
              inputMode="numeric"
              required
            />
          </label>
          <label className="field" title="Shown in the mobile app's Tamil mode">
            <span>
              Name in Tamil <span className="hint">auto · correct if needed</span>
            </span>
            <input
              value={nameTa}
              onChange={(e) => {
                setNameTa(e.target.value);
                setNameTaEdited(e.target.value.trim() !== "");
              }}
              lang="ta"
            />
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          Address
          <textarea rows={2} value={address} onChange={(e) => setAddress(e.target.value)} required />
        </label>

        <div className="form-section">ID document (any one)</div>
        <div className="form-grid">
          <label className="field">
            Document type
            <select value={docType} onChange={(e) => setDocType(e.target.value as IdDocType)} required>
              <option value="" disabled>
                Select…
              </option>
              {Object.entries(idDocLabel).map(([k, v]) => (
                <option key={k} value={k}>
                  {v}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>
              Document number {docType && docHint[docType] && <span className="hint">{docHint[docType]}</span>}
            </span>
            <input
              value={docNumber}
              onChange={(e) => setDocNumber(docType === "pan" ? e.target.value.toUpperCase() : e.target.value)}
              inputMode={docType === "aadhaar" ? "numeric" : undefined}
              required
            />
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          <span>
            Document copy <span className="hint">photo or PDF, max 8 MB</span>
          </span>
          <span className="file-field">
            <input type="file" accept="image/*,application/pdf" onChange={pickFile(setDocFile)} />
            {current?.id_doc_file && !docFile && (
              <button type="button" className="small secondary" onClick={() => openMemberFile(current.id, "id_doc")}>
                View uploaded
              </button>
            )}
          </span>
        </label>

        <div className="form-section">Photo &amp; other details</div>
        <label className="field">
          <span>
            Photo <span className="hint">optional</span>
          </span>
          <span className="file-field">
            {photoPreview && (
              <span className="avatar lg">
                <img src={photoPreview} alt="" />
              </span>
            )}
            <input type="file" accept="image/*" onChange={pickFile(setPhoto)} />
          </span>
        </label>
        <div className="form-grid" style={{ marginTop: 12, alignItems: "end" }}>
          <label className="check">
            <input type="checkbox" checked={chequeLeaf} onChange={(e) => setChequeLeaf(e.target.checked)} />
            Cheque leaf collected
          </label>
          {chequeLeaf && (
            <label className="field">
              <span>
                Cheque no <span className="hint">optional</span>
              </span>
              <input value={chequeNo} onChange={(e) => setChequeNo(e.target.value)} />
            </label>
          )}
        </div>

        <label className="check self-check" style={{ marginTop: 14 }}>
          <input type="checkbox" checked={isSelf} onChange={(e) => setIsSelf(e.target.checked)} />
          <span>
            <b>This is me (admin)</b>
            <span className="hint">
              {" "}
              — installments I pay on my own tickets are taken from My Balance
            </span>
          </span>
        </label>

        <div className="actions" style={{ marginTop: 18 }}>
          <button type="submit" disabled={busy}>
            {busy ? "Saving…" : "Save"}
          </button>
          <button type="button" className="secondary" onClick={close}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}
