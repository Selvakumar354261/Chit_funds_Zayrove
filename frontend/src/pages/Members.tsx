import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { api } from "../api/client";
import { MemberAvatar } from "../components/MemberFiles";
import MemberModal from "../components/MemberModal";
import type { Member } from "../types";
import { idDocLabel, money, n, withRef } from "../utils/format";

export default function Members() {
  const nav = useNavigate();
  const [q, setQ] = useState("");
  const [members, setMembers] = useState<Member[]>([]);
  const [editing, setEditing] = useState<Member | "new" | null>(null);

  const load = () => api.get<Member[]>("/members", { params: q ? { q } : {} }).then((r) => setMembers(r.data));

  useEffect(() => {
    const t = setTimeout(load, 250);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q]);

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Members</h1>
          <div className="sub">{members.length} members</div>
        </div>
        <button onClick={() => setEditing("new")}>+ New member</button>
      </div>

      <div className="toolbar">
        <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, phone, ID or document no" />
      </div>

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>ID</th>
              <th>Name</th>
              <th>Phone</th>
              <th>Document</th>
              <th>Address</th>
              <th>Tickets</th>
              <th className="num">Due</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {members.length === 0 && (
              <tr>
                <td colSpan={8} className="empty">
                  No members found
                </td>
              </tr>
            )}
            {members.map((m) => (
              <tr key={m.id} className="clickable" onClick={() => nav(`/members/${m.id}`)}>
                <td className="code">{m.member_code}</td>
                <td>
                  <Link to={`/members/${m.id}`} className="name-cell">
                    <MemberAvatar memberId={m.id} name={m.name} photo={m.photo_file} size="sm" />
                    <b>{withRef(m.name, m.referred_by)}</b>
                    {m.is_self && <span className="me-tag">ME</span>}
                  </Link>
                </td>
                <td>
                  <a href={`tel:${m.phone}`} onClick={(e) => e.stopPropagation()}>{m.phone}</a>
                </td>
                <td>{m.id_doc_type ? idDocLabel[m.id_doc_type] : <span className="due">Missing</span>}</td>
                <td style={{ whiteSpace: "normal" }}>{m.address || "—"}</td>
                <td>{m.tickets}</td>
                <td className="num">{n(m.total_due) ? <span className="due">{money(m.total_due)}</span> : "—"}</td>
                <td>
                  <button
                    className="small secondary"
                    onClick={(e) => {
                      e.stopPropagation();
                      setEditing(m);
                    }}
                  >
                    Edit
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {editing && (
        <MemberModal
          member={editing === "new" ? null : editing}
          onClose={() => setEditing(null)}
          onSaved={() => {
            setEditing(null);
            load();
          }}
        />
      )}
    </>
  );
}
