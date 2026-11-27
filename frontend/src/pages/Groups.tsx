import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate } from "react-router-dom";
import { api, errMsg } from "../api/client";
import MemberPicker from "../components/MemberPicker";
import Modal from "../components/Modal";
import type { Group, Member } from "../types";
import { fmtDate, money, today, withRef } from "../utils/format";

export default function Groups() {
  const nav = useNavigate();
  const [groups, setGroups] = useState<Group[]>([]);
  const [filter, setFilter] = useState<"" | "active" | "closed">("active");
  const [showNew, setShowNew] = useState(false);

  const load = () =>
    api.get<Group[]>("/groups", { params: filter ? { status: filter } : {} }).then((r) => setGroups(r.data));

  useEffect(() => {
    load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [filter]);

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Chit Groups</h1>
          <div className="sub">{groups.length} groups</div>
        </div>
        <div className="actions">
          <select value={filter} onChange={(e) => setFilter(e.target.value as typeof filter)}>
            <option value="active">Active</option>
            <option value="closed">Closed</option>
            <option value="">All</option>
          </select>
          <button onClick={() => setShowNew(true)}>+ New group</button>
        </div>
      </div>

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>Name</th>
              <th className="num">Chit value</th>
              <th className="num">Monthly</th>
              <th>Start</th>
              <th>Month</th>
              <th>Tickets</th>
              <th className="num">Collected</th>
              <th className="num">Pending</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {groups.length === 0 && (
              <tr>
                <td colSpan={9} className="empty">
                  No groups. Create your first chit group.
                </td>
              </tr>
            )}
            {groups.map((g) => (
              <tr key={g.id} className="clickable" onClick={() => nav(`/groups/${g.id}`)}>
                <td>
                  <Link to={`/groups/${g.id}`}>
                    <b>{g.name}</b>
                  </Link>
                </td>
                <td className="num">{money(g.chit_value)}</td>
                <td className="num">{money(g.monthly_amount)}</td>
                <td>{fmtDate(g.start_date)}</td>
                <td>
                  {g.current_month} / {g.duration_months}
                </td>
                <td>
                  {g.enrolled_count} / {g.duration_months}
                </td>
                <td className="num">{money(g.total_collected)}</td>
                <td className="num due">{Number(g.total_due) ? money(g.total_due) : "—"}</td>
                <td>
                  <span className={`badge ${g.status}`}>{g.status}</span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {showNew && <NewGroupModal onClose={() => setShowNew(false)} />}
    </>
  );
}

function NewGroupModal({ onClose }: { onClose: () => void }) {
  const nav = useNavigate();
  const [name, setName] = useState("");
  const [value, setValue] = useState("100000");
  const [months, setMonths] = useState("20");
  const [start, setStart] = useState(today());
  const [commissionPct, setCommissionPct] = useState("");
  const [members, setMembers] = useState<Member[]>([]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const autoMonthly = Number(value) && Number(months) ? Number(value) / Number(months) : 0;
  const maxMembers = Number(months) || 0;

  const addMember = (m: Member) => {
    setError("");
    if (members.length >= maxMembers) {
      setError(`Group has only ${maxMembers} tickets`);
      return false;
    }
    setMembers([...members, m]);
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (members.length > maxMembers) {
      setError(`Group has only ${maxMembers} tickets, remove ${members.length - maxMembers} member(s)`);
      return;
    }
    setBusy(true);
    setError("");
    let groupId: number;
    try {
      const { data } = await api.post<Group>("/groups", {
        name,
        chit_value: Number(value),
        duration_months: Number(months),
        commission_pct: Number(commissionPct) || 0,
        start_date: start,
      });
      groupId = data.id;
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
      return;
    }

    // ticket numbers follow list order; a failure on one member doesn't stop the rest
    const failed: string[] = [];
    for (const [i, m] of members.entries()) {
      try {
        await api.post(`/groups/${groupId}/members`, { member_id: m.id, ticket_no: i + 1, joined_on: start });
      } catch (err) {
        failed.push(`${m.name}: ${errMsg(err)}`);
      }
    }
    if (failed.length) alert(`Group created, but some members were not added:\n\n${failed.join("\n")}`);
    nav(`/groups/${groupId}`);
  };

  return (
    <Modal title="New chit group" onClose={onClose} wide>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid cols-2-1">
          <label className="field">
            Group name
            <input value={name} onChange={(e) => setName(e.target.value)} placeholder="e.g. 1L-20M-Nov26" required />
          </label>
          <label className="field">
            Start date
            <input type="date" value={start} onChange={(e) => setStart(e.target.value)} required />
          </label>
        </div>
        <div className="form-grid cols-3" style={{ marginTop: 12 }}>
          <label className="field">
            Chit value (₹)
            <input type="number" min="1" value={value} onChange={(e) => setValue(e.target.value)} required />
          </label>
          <label className="field">
            <span>
              Duration (months) <span className="hint">= members</span>
            </span>
            <input type="number" min="1" max="120" value={months} onChange={(e) => setMonths(e.target.value)} required />
          </label>
          <label className="field">
            <span>
              Installment (₹) <span className="hint">until auction</span>
            </span>
            <div className="readonly-value">{autoMonthly ? money(autoMonthly) : "—"}/month</div>
          </label>
        </div>

        <div className="form-grid cols-2-1" style={{ marginTop: 12, alignItems: "end" }}>
          <label className="field">
            <span>
              Commission (%) <span className="hint">for every auction in this group</span>
            </span>
            <input
              type="number"
              min="0"
              max="99"
              step="0.01"
              value={commissionPct}
              onChange={(e) => setCommissionPct(e.target.value)}
              placeholder="e.g. 10"
            />
          </label>
          <div className="sub" style={{ margin: "0 0 10px" }}>
            {Number(commissionPct) > 0 && Number(value) > 0 ? (
              <>
                = <b>{money((Number(value) * Number(commissionPct)) / 100)}</b> · bidding starts at{" "}
                <b>{money(Number(value) - (Number(value) * Number(commissionPct)) / 100)}</b>
              </>
            ) : (
              "No commission"
            )}
          </div>
        </div>
        <div className="section-head">
          <h2 style={{ margin: 0 }}>Members</h2>
          <span className="sub" style={{ margin: 0 }}>
            {members.length} / {maxMembers} added · optional, you can add later too
          </span>
        </div>
        {members.length > 0 && (
          <div className="chosen">
            {members.map((m, i) => (
              <div key={i} className="chosen-row">
                <span className="slot-no">#{i + 1}</span>
                <span className="pick-text">
                  <span className="pick-name">{withRef(m.name, m.referred_by)}</span>
                  <span className="pick-sub">
                    {m.member_code} · {m.phone}
                  </span>
                </span>
                <button
                  type="button"
                  className="small danger"
                  onClick={() => setMembers(members.filter((_, j) => j !== i))}
                >
                  Remove
                </button>
              </div>
            ))}
          </div>
        )}
        {members.length < maxMembers && (
          <MemberPicker
            onPick={addMember}
            markIds={members.map((m) => m.id)}
            buttonLabel={`+ Add as ticket #${members.length + 1}`}
          />
        )}

        <div className="actions" style={{ marginTop: 18 }}>
          <button type="submit" disabled={busy}>
            {busy ? "Creating…" : members.length ? `Create group with ${members.length} member(s)` : "Create group"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}
