import { useEffect, useState } from "react";
import { api } from "../api/client";
import type { Member } from "../types";
import { withRef } from "../utils/format";
import { MemberAvatar } from "./MemberFiles";
import MemberModal from "./MemberModal";

/** Search an existing member or register a new one; calls onPick when the user confirms. */
export default function MemberPicker({
  onPick,
  markIds = [],
  buttonLabel = "Add",
  busy = false,
}: {
  /** return false to keep the picker's input (e.g. when adding failed) */
  onPick: (m: Member) => boolean | void | Promise<boolean | void>;
  markIds?: number[];
  buttonLabel?: string;
  busy?: boolean;
}) {
  const [creating, setCreating] = useState(false);
  const [q, setQ] = useState("");
  const [results, setResults] = useState<Member[]>([]);
  const [picked, setPicked] = useState<Member | null>(null);

  const search = () => api.get<Member[]>("/members", { params: q ? { q } : {} }).then((r) => setResults(r.data));
  useEffect(() => {
    const t = setTimeout(search, 250);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q]);

  const ready = !busy && !!picked;

  const confirm = async () => {
    if (!ready) return;
    const ok = await onPick(picked!);
    if (ok === false) return;
    setPicked(null);
    setQ("");
  };

  const created = async (m: Member) => {
    setCreating(false);
    search();
    // keep the new member selected if adding them failed, so a retry is one click
    if ((await onPick(m)) === false) setPicked(m);
  };

  return (
    <div
      className="member-picker"
      onKeyDown={(e) => {
        // stay inside the picker instead of submitting a surrounding form
        if (e.key === "Enter" && e.target instanceof HTMLInputElement) {
          e.preventDefault();
          confirm();
        }
      }}
    >
      <input
        type="search"
        value={q}
        onChange={(e) => setQ(e.target.value)}
        placeholder="Search name, phone or ID"
        style={{ width: "100%" }}
      />
      <div className="pick-list">
        {results.length === 0 && <div className="sub" style={{ padding: 12, marginTop: 0 }}>No members found</div>}
        {results.map((m) => (
          <button
            type="button"
            key={m.id}
            className={`pick ${picked?.id === m.id ? "on" : ""}`}
            onClick={() => setPicked(m)}
          >
            <MemberAvatar memberId={m.id} name={m.name} photo={m.photo_file} size="sm" />
            <span className="pick-text">
              <span className="pick-name">{withRef(m.name, m.referred_by)}</span>
              <span className="pick-sub">
                {m.member_code} · {m.phone}
              </span>
            </span>
            {markIds.includes(m.id) && <span className="badge active">added</span>}
          </button>
        ))}
      </div>

      <div className="actions" style={{ marginTop: 12 }}>
        <button type="button" className="secondary" disabled={!ready} onClick={confirm}>
          {busy ? "Adding…" : buttonLabel}
        </button>
        <button type="button" className="secondary" disabled={busy} onClick={() => setCreating(true)}>
          + Register new member
        </button>
      </div>

      {creating && <MemberModal member={null} onClose={() => setCreating(false)} onSaved={created} />}
    </div>
  );
}
