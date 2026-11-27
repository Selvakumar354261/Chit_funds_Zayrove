import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { api, errMsg } from "../api/client";
import MemberPicker from "../components/MemberPicker";
import Modal from "../components/Modal";
import PaymentForm from "../components/PaymentForm";
import type { Auction, Enrollment, Group, Ledger, Member, Payment } from "../types";
import { fmtDate, money, monthAmount, monthLabel, n, today, withRef } from "../utils/format";

type Tab = "members" | "add" | "auctions" | "ledger";

export default function GroupDetail() {
  const { id } = useParams();
  const gid = Number(id);
  const nav = useNavigate();
  const [ledger, setLedger] = useState<Ledger | null>(null);
  const [tickets, setTickets] = useState<Enrollment[]>([]);
  const [tab, setTab] = useState<Tab>("members");
  const [payFor, setPayFor] = useState<Enrollment | null>(null);
  const [editing, setEditing] = useState(false);
  const [error, setError] = useState("");

  const load = () => {
    api.get<Ledger>(`/reports/groups/${gid}/ledger`).then((r) => setLedger(r.data));
    api.get<Enrollment[]>(`/groups/${gid}/members`).then((r) => setTickets(r.data));
  };

  useEffect(load, [gid]);

  if (!ledger) return <p className="sub">Loading…</p>;
  const g = ledger.group;

  const toggleStatus = async () => {
    const status = g.status === "active" ? "closed" : "active";
    if (!confirm(`Mark this group as ${status}?`)) return;
    await api.put(`/groups/${gid}`, { status });
    load();
  };

  const deleteGroup = async () => {
    if (!confirm("Delete this group permanently?")) return;
    try {
      await api.delete(`/groups/${gid}`);
      nav("/groups");
    } catch (err) {
      setError(errMsg(err));
    }
  };

  const removeTicket = async (t: Enrollment) => {
    if (!confirm(`Remove ${withRef(t.member_name, t.member_referred_by)} (ticket #${t.ticket_no}) from this group?`)) return;
    try {
      await api.delete(`/groups/${gid}/members/${t.id}`);
      load();
    } catch (err) {
      setError(errMsg(err));
    }
  };


  return (
    <>
      <div className="page-head">
        <div>
          <h1>
            {g.name} <span className={`badge ${g.status}`}>{g.status}</span>
          </h1>
          <div className="sub">
            {money(g.chit_value)} · {g.duration_months} months · {money(g.monthly_amount)}/month ·{" "}
            {n(g.commission_pct)}% commission · started{" "}
            {fmtDate(g.start_date)}
          </div>
        </div>
        <div className="actions">
          {g.status === "active" && (
            <button onClick={() => setTab("add")} disabled={g.enrolled_count >= g.duration_months}>
              + Add members
            </button>
          )}
          <button className="secondary" onClick={() => setEditing(true)}>
            Edit
          </button>
          <button className="secondary" onClick={toggleStatus}>
            {g.status === "active" ? "Close group" : "Reopen"}
          </button>
          <button className="danger" onClick={deleteGroup}>
            Delete
          </button>
        </div>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="stats">
        <div className="stat">
          <div className="label">Current month</div>
          <div className="value">
            {g.current_month} / {g.duration_months}
          </div>
        </div>
        <div className="stat">
          <div className="label">Tickets filled</div>
          <div className="value">
            {g.enrolled_count} / {g.duration_months}
          </div>
        </div>
        <div className="stat good">
          <div className="label">Collected</div>
          <div className="value">{money(g.total_collected)}</div>
        </div>
        <div className="stat warn">
          <div className="label">Pending</div>
          <div className="value">{money(g.total_due)}</div>
        </div>
      </div>

      <div className="tabs no-print">
        <button className={tab === "members" ? "on" : ""} onClick={() => setTab("members")}>
          Members ({tickets.length})
        </button>
        {g.status === "active" && (
          <button className={tab === "add" ? "on" : ""} onClick={() => setTab("add")}>
            Add Members
          </button>
        )}
        <button className={tab === "auctions" ? "on" : ""} onClick={() => setTab("auctions")}>
          Auctions
        </button>
        <button className={tab === "ledger" ? "on" : ""} onClick={() => setTab("ledger")}>
          Ledger
        </button>
      </div>

      {tab === "members" && (
        <div className="card table-wrap">
          <table>
            <thead>
              <tr>
                <th>Ticket</th>
                <th>Member</th>
                <th>Phone</th>
                <th>Joined</th>
                <th>Chit taken</th>
                <th className="num">Expected</th>
                <th className="num">Paid</th>
                <th className="num">Due</th>
                <th></th>
              </tr>
            </thead>
            <tbody>
              {tickets.length === 0 && (
                <tr>
                  <td colSpan={9} className="empty">
                    No members yet.{" "}
                    {g.status === "active" && (
                      <a href="#" onClick={(e) => { e.preventDefault(); setTab("add"); }}>
                        Add members
                      </a>
                    )}
                  </td>
                </tr>
              )}
              {tickets.map((t) => (
                <tr key={t.id} className="clickable" onClick={() => nav(`/members/${t.member_id}`)}>
                  <td>#{t.ticket_no}</td>
                  <td>
                    <Link to={`/members/${t.member_id}`}>{withRef(t.member_name, t.member_referred_by)}</Link>
                  </td>
                  <td>{t.member_phone}</td>
                  <td>{fmtDate(t.joined_on)}</td>
                  <td>
                    {t.auction_month ? (
                      <span className="badge active">
                        M{t.auction_month} · {money(t.auction_amount)}
                      </span>
                    ) : (
                      <span className="hint">—</span>
                    )}
                  </td>
                  <td className="num">{money(t.expected)}</td>
                  <td className="num">{money(t.total_paid)}</td>
                  <td className="num">
                    {n(t.due) > 0 ? <span className="due">{money(t.due)}</span> : <span className="paid">Nil</span>}
                  </td>
                  <td className="actions" onClick={(e) => e.stopPropagation()}>
                    {g.status === "active" && (
                      <button className="small" onClick={() => setPayFor(t)}>
                        Collect
                      </button>
                    )}
                    {n(t.total_paid) === 0 && (
                      <button className="small danger" onClick={() => removeTicket(t)}>
                        Remove
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {tab === "add" && g.status === "active" && (
        <AddMembersTab group={g} tickets={tickets} onChange={load} onRemove={removeTicket} />
      )}

      {tab === "auctions" && <AuctionsTab group={g} tickets={tickets} onChange={load} />}

      {tab === "ledger" && <LedgerTab ledger={ledger} />}

      {editing && (
        <EditGroupModal
          group={g}
          onClose={() => setEditing(false)}
          onSaved={() => {
            setEditing(false);
            load();
          }}
        />
      )}

      {payFor && (
        <Modal title={`Collect — #${payFor.ticket_no} ${withRef(payFor.member_name, payFor.member_referred_by)}`} onClose={() => setPayFor(null)}>
          <PaymentForm groupId={gid} enrollmentId={payFor.id} onSaved={load} />
        </Modal>
      )}
    </>
  );
}
function AddMembersTab({
  group,
  tickets,
  onChange,
  onRemove,
}: {
  group: Group;
  tickets: Enrollment[];
  onChange: () => void;
  onRemove: (t: Enrollment) => void;
}) {
  const taken = new Map(tickets.map((t) => [t.ticket_no, t]));
  const slots = Array.from({ length: group.duration_months }, (_, i) => i + 1);
  const free = slots.filter((s) => !taken.has(s));
  const [ticket, setTicket] = useState<number | "">(free[0] ?? "");
  const [joinedOn, setJoinedOn] = useState(today());
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [busy, setBusy] = useState(false);

  // keep the selected ticket on an open slot as slots fill up
  useEffect(() => {
    if (ticket === "" || taken.has(ticket)) setTicket(free[0] ?? "");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tickets]);

  const add = async (member: Member) => {
    if (ticket === "") return false;
    setBusy(true);
    setError("");
    setSuccess("");
    try {
      await api.post(`/groups/${group.id}/members`, { member_id: member.id, ticket_no: ticket, joined_on: joinedOn });
      setSuccess(`${withRef(member.name, member.referred_by)} added as ticket #${ticket}`);
      onChange();
    } catch (err) {
      setError(errMsg(err));
      return false;
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="enroll-grid">
      <div className="card">
        <div className="section-head" style={{ marginTop: 0 }}>
          <h2 style={{ margin: 0 }}>Tickets</h2>
          <span className="sub" style={{ margin: 0 }}>
            {free.length} open of {group.duration_months} · click an open ticket to pick it
          </span>
        </div>
        <div className="slots">
          {slots.map((s) => {
            const t = taken.get(s);
            if (t)
              return (
                <div key={s} className="slot filled">
                  <span className="slot-no">#{s}</span>
                  <Link to={`/members/${t.member_id}`} className="slot-name">
                    {withRef(t.member_name, t.member_referred_by)}
                  </Link>
                  <span className="slot-sub">{t.member_phone}</span>
                  {n(t.total_paid) === 0 && (
                    <button className="slot-x" title="Remove from group" onClick={() => onRemove(t)}>
                      ×
                    </button>
                  )}
                </div>
              );
            return (
              <button
                key={s}
                type="button"
                className={`slot open ${ticket === s ? "on" : ""}`}
                onClick={() => setTicket(s)}
              >
                <span className="slot-no">#{s}</span>
                <span className="slot-sub">Open</span>
              </button>
            );
          })}
        </div>
      </div>

      <div className="card">
        <h2>Add member</h2>
        {free.length === 0 ? (
          <div className="alert success">All {group.duration_months} tickets are filled.</div>
        ) : (
          <>
            {error && <div className="alert error">{error}</div>}
            {success && <div className="alert success">{success}</div>}
            <div className="form-grid" style={{ gridTemplateColumns: "1fr 1fr", marginBottom: 14 }}>
              <label className="field">
                Ticket no
                <select value={ticket} onChange={(e) => setTicket(Number(e.target.value))}>
                  {free.map((t) => (
                    <option key={t} value={t}>
                      #{t}
                    </option>
                  ))}
                </select>
              </label>
              <label className="field">
                Joined on
                <input type="date" value={joinedOn} onChange={(e) => setJoinedOn(e.target.value)} />
              </label>
            </div>
            <MemberPicker
              onPick={add}
              busy={busy}
              markIds={tickets.map((t) => t.member_id)}
              buttonLabel={`+ Add as ticket #${ticket}`}
            />
          </>
        )}
      </div>
    </div>
  );
}

/** Monthly auction (ஏலம்): who took the chit each month and for how much. */
function AuctionsTab({ group, tickets, onChange }: { group: Group; tickets: Enrollment[]; onChange: () => void }) {
  const [auctions, setAuctions] = useState<Auction[]>([]);
  const [month, setMonth] = useState<number | "">("");
  const [enrollmentId, setEnrollmentId] = useState<number | "">("");
  const [amount, setAmount] = useState("");
  const [date, setDate] = useState(today());
  const [note, setNote] = useState("");
  // what the chosen ticket has already paid per month (its own share is only the unpaid balance)
  const [paidByMonth, setPaidByMonth] = useState<Record<number, number>>({});
  useEffect(() => {
    setPaidByMonth({});
    if (enrollmentId === "") return;
    api.get<Payment[]>("/payments", { params: { enrollment_id: enrollmentId } }).then((r) => {
      const m: Record<number, number> = {};
      r.data.forEach((p) => (m[p.month_no] = (m[p.month_no] ?? 0) + n(p.amount)));
      setPaidByMonth(m);
    });
  }, [enrollmentId]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const load = () => api.get<Auction[]>(`/groups/${group.id}/auctions`).then((r) => setAuctions(r.data));
  useEffect(() => {
    load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [group.id]);

  const doneMonths = new Set(auctions.map((a) => a.month_no));
  const openMonths = Array.from({ length: group.duration_months }, (_, i) => i + 1).filter((m) => !doneMonths.has(m));
  const openTickets = tickets.filter((t) => !t.auction_id);
  const chitValue = n(group.chit_value);
  const amt = Number(amount) || 0;
  // commission is fixed per group (% of chit value); the bid can go up to chit value − commission
  const comm = n(group.commission_amount);
  const maxBid = chitValue - comm;
  const total = amt + comm;
  const tooHigh = amt > maxBid;
  // every ticket pays this for the auction month; the winner's share comes out of the payout
  const installment = amt > 0 ? Math.round((total / group.duration_months) * 100) / 100 : 0;
  const paidBefore = month === "" ? 0 : (paidByMonth[month] ?? 0);
  const ownCut = Math.max(installment - paidBefore, 0);
  const payout = amt - ownCut;

  // default to the earliest month that has no auction yet
  useEffect(() => {
    if (month === "" || doneMonths.has(month)) setMonth(openMonths[0] ?? "");
    if (enrollmentId !== "" && !openTickets.some((t) => t.id === enrollmentId)) setEnrollmentId("");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auctions, tickets]);

  const save = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await api.post(`/groups/${group.id}/auctions`, {
        enrollment_id: enrollmentId,
        month_no: month,
        amount: amt,
        auction_date: date,
        note: note || null,
      });
      setAmount("");
      setNote("");
      setEnrollmentId("");
      await load();
      onChange();
    } catch (err) {
      setError(errMsg(err));
    } finally {
      setBusy(false);
    }
  };

  const del = async (a: Auction) => {
    if (!confirm(`Delete month ${a.month_no} auction of ${withRef(a.member_name, a.member_referred_by)}?`)) return;
    try {
      await api.delete(`/groups/${group.id}/auctions/${a.id}`);
      await load();
      onChange();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  const byMonth = new Map(auctions.map((a) => [a.month_no, a]));
  const allMonths = Array.from({ length: group.duration_months }, (_, i) => i + 1);

  return (
    <>
      <div className="card" style={{ marginBottom: 18 }}>
        <div className="section-head" style={{ marginTop: 0 }}>
          <h2 style={{ margin: 0 }}>All months</h2>
          <span className="sub" style={{ margin: 0 }}>
            {auctions.length} of {group.duration_months} auctions done
          </span>
        </div>
        <div className="progress" style={{ marginBottom: 14 }}>
          <span style={{ width: `${(auctions.length / group.duration_months) * 100}%` }} />
        </div>
        <div className="month-tiles">
          {allMonths.map((m) => {
            const a = byMonth.get(m);
            const now = m === group.current_month;
            return (
              <div key={m} className={`month-tile ${a ? "done" : ""} ${now ? "now" : ""}`}>
                <div className="mt-top">
                  <b>M{m}</b>
                  <span>{monthLabel(group.start_date, m)}</span>
                </div>
                {a ? (
                  <>
                    <div className="mt-name">{a.member_name}</div>
                    <div className="mt-amt">{money(a.amount)}</div>
                    <div className="mt-sub">each pays {money(a.installment)}</div>
                  </>
                ) : (
                  <>
                    <div className="mt-empty">{now ? "This month" : m < group.current_month ? "Not recorded" : "Upcoming"}</div>
                    <div className="mt-sub">each pays {money(monthAmount(group, m))}</div>
                  </>
                )}
              </div>
            );
          })}
        </div>
      </div>

      <div className="enroll-grid">
      <div className="card">
        <div className="section-head" style={{ marginTop: 0 }}>
          <h2 style={{ margin: 0 }}>Auction details</h2>
          <span className="sub" style={{ margin: 0 }}>
            newest first
          </span>
        </div>
        {auctions.length === 0 && <div className="empty">No auctions recorded yet</div>}
        <div className="auction-cards">
          {[...auctions].reverse().map((a) => (
            <div key={a.id} className="auction-card">
              <div className="ac-head">
                <span className="ac-month">M{a.month_no}</span>
                <div className="ac-who">
                  <Link to={`/members/${a.member_id}`}>{withRef(a.member_name, a.member_referred_by)}</Link>
                  <span className="hint">
                    Ticket #{a.ticket_no} · {monthLabel(group.start_date, a.month_no)} · auction on {fmtDate(a.auction_date)}
                  </span>
                </div>
                <button className="icon-del" title="Delete this auction" onClick={() => del(a)}>
                  ✕
                </button>
              </div>
              <div className="ac-stats">
                <div>
                  <span>Auction amount</span>
                  <b>{money(a.amount)}</b>
                </div>
                <div>
                  <span>Each member pays</span>
                  <b className="paid">{money(a.installment)}</b>
                </div>
                <div className="hl">
                  <span>Paid to {a.member_name}</span>
                  <b>{money(a.payout)}</b>
                </div>
              </div>
              <div className="ac-foot">
                {money(a.amount)} + {money(a.commission)} commission = {money(n(a.amount) + n(a.commission))} ÷{" "}
                {group.duration_months} = <b>{money(a.installment)}</b> each
                {n(a.winner_deduction) > 0 && (
                  <>
                    {" "}
                    · {a.member_name}'s own balance {money(a.winner_deduction)} cut from payout
                  </>
                )}
                {a.note && <div className="hint">Note: {a.note}</div>}
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="card">
        <h2>Record auction</h2>
        {error && <div className="alert error">{error}</div>}
        {openMonths.length === 0 || openTickets.length === 0 ? (
          <div className="alert success">
            {openMonths.length === 0 ? "All months are auctioned." : "Every ticket has already taken the chit."}
          </div>
        ) : (
          <form onSubmit={save}>
            <div className="form-grid" style={{ gridTemplateColumns: "1fr 1fr" }}>
              <label className="field">
                Month
                <select value={month} onChange={(e) => setMonth(Number(e.target.value))} required>
                  {openMonths.map((m) => (
                    <option key={m} value={m}>
                      M{m} · {monthLabel(group.start_date, m)}
                    </option>
                  ))}
                </select>
              </label>
              <label className="field">
                Auction date
                <input type="date" value={date} onChange={(e) => setDate(e.target.value)} required />
              </label>
            </div>
            <label className="field" style={{ marginTop: 12 }}>
              Taken by
              <select value={enrollmentId} onChange={(e) => setEnrollmentId(Number(e.target.value))} required>
                <option value="" disabled>
                  Select ticket…
                </option>
                {openTickets.map((t) => (
                  <option key={t.id} value={t.id}>
                    #{t.ticket_no} — {withRef(t.member_name, t.member_referred_by)}
                  </option>
                ))}
              </select>
            </label>
            <label className="field" style={{ marginTop: 12 }}>
              <span>
                Auction amount (₹) <span className="hint">bidding starts at {money(maxBid)}</span>
              </span>
              <input
                type="number"
                min="1"
                max={maxBid}
                step="0.01"
                value={amount}
                onChange={(e) => setAmount(e.target.value)}
                required
              />
            </label>
            {amt > 0 && (
              <div className="auction-calc">
                <div>
                  <span>Auction amount</span>
                  <b>{money(amt)}</b>
                </div>
                <div>
                  <span>+ Commission ({n(group.commission_pct)}%)</span>
                  <b>{money(comm)}</b>
                </div>
                <div className="total">
                  <span>Total</span>
                  <b>{money(total)}</b>
                </div>
                <div className="total highlight">
                  <span>
                    Each ticket pays this month <small>({money(total)} ÷ {group.duration_months})</small>
                  </span>
                  <b>{money(installment)}</b>
                </div>
                <div>
                  <span>
                    − Winner's own share{" "}
                    {paidBefore > 0 && (
                      <small>
                        ({money(installment)} − {money(paidBefore)} already paid)
                      </small>
                    )}
                  </span>
                  <b>{money(ownCut)}</b>
                </div>
                <div className="total">
                  <span>Pay to winner</span>
                  <b>{money(payout)}</b>
                </div>
                {tooHigh && <div className="due">Auction amount cannot be more than {money(maxBid)}</div>}
              </div>
            )}
            <label className="field" style={{ marginTop: 12 }}>
              <span>
                Note <span className="hint">optional</span>
              </span>
              <input value={note} onChange={(e) => setNote(e.target.value)} />
            </label>
            <div className="actions" style={{ marginTop: 16 }}>
              <button type="submit" disabled={busy || enrollmentId === "" || month === "" || amt <= 0 || tooHigh}>
                {busy ? "Saving…" : "Save auction"}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
    </>
  );
}

function EditGroupModal({ group, onClose, onSaved }: { group: Group; onClose: () => void; onSaved: () => void }) {
  const [name, setName] = useState(group.name);
  const [pct, setPct] = useState(String(n(group.commission_pct)));
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const value = n(group.chit_value);
  const comm = (value * (Number(pct) || 0)) / 100;

  const save = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await api.put(`/groups/${group.id}`, { name, commission_pct: Number(pct) || 0 });
      onSaved();
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={`Edit group · ${group.name}`} onClose={onClose}>
      <form onSubmit={save}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid cols-2-1">
          <label className="field">
            Group name
            <input value={name} onChange={(e) => setName(e.target.value)} required />
          </label>
          <label className="field">
            Commission (%)
            <input type="number" min="0" max="99" step="0.01" value={pct} onChange={(e) => setPct(e.target.value)} />
          </label>
        </div>
        <p className="sub">
          {comm > 0 ? (
            <>
              = <b>{money(comm)}</b> per auction · bidding starts at <b>{money(value - comm)}</b>
            </>
          ) : (
            "No commission"
          )}
          <br />
          Applies to auctions recorded from now on; saved auctions keep their commission.
        </p>
        <div className="actions" style={{ marginTop: 16 }}>
          <button type="submit" disabled={busy}>
            {busy ? "Saving…" : "Save"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}

/** Ledger: one month at a time (easy), or every month in one grid. */
function LedgerTab({ ledger }: { ledger: Ledger }) {
  const [view, setView] = useState<"month" | "grid">("month");
  const cur = ledger.current_month || 1;
  const [sel, setSel] = useState(cur);
  return (
    <>
      <div className="view-toggle no-print">
        <button className={view === "month" ? "on" : ""} onClick={() => setView("month")}>
          Month view
        </button>
        <button className={view === "grid" ? "on" : ""} onClick={() => setView("grid")}>
          All months (grid)
        </button>
      </div>
      {view === "month" ? <LedgerMonth ledger={ledger} sel={sel} setSel={setSel} /> : <LedgerGrid ledger={ledger} />}
    </>
  );
}

/** One month: who has to pay how much, who paid, who is pending. */
function LedgerMonth({ ledger, sel, setSel }: { ledger: Ledger; sel: number; setSel: (m: number) => void }) {
  const g = ledger.group;
  const cur = ledger.current_month;
  const rows = ledger.rows;
  const amt = monthAmount(g, sel);
  const future = sel > cur;
  const winner = rows.find((r) => r.auction_month === sel);
  const expected = amt * rows.length;
  const collected = n(ledger.month_totals[String(sel)]);
  const pct = expected ? Math.min(100, (collected / expected) * 100) : 0;

  const state = (m: number) => {
    const a = monthAmount(g, m);
    if (m > cur) return rows.some((r) => n(r.months[String(m)]) > 0) ? "adv" : "future";
    const short = rows.some((r) => n(r.months[String(m)]) < a);
    return short ? "due" : "paid";
  };

  const list = rows.map((r) => {
    const paid = n(r.months[String(sel)]);
    const bal = Math.max(amt - paid, 0);
    let status: [string, string];
    if (future) status = paid > 0 ? ["adv", "Paid in advance"] : ["future", "Not started"];
    else if (paid >= amt) status = ["ok", paid > amt ? `Paid (+${money(paid - amt)} extra)` : "Paid"];
    else if (paid > 0) status = ["warn", "Part paid"];
    else status = ["due", "Not paid"];
    return { r, paid, bal, status };
  });
  const pending = list.filter((x) => !future && x.bal > 0);

  return (
    <div className="card">
      <div className="month-picker">
        {ledger.months.map((m) => (
          <button key={m} className={`mp ${state(m)} ${m === sel ? "on" : ""}`} onClick={() => setSel(m)}>
            <b>M{m}</b>
            <span>{monthLabel(g.start_date, m)}</span>
            {m === cur && <i>NOW</i>}
          </button>
        ))}
      </div>

      <div className="month-head">
        <div>
          <h2>
            Month {sel} <span className="sub">· {monthLabel(g.start_date, sel)}</span>
          </h2>
          <div className="month-facts">
            <span>
              Each member pays <b>{money(amt)}</b>
            </span>
            {winner ? (
              <span>
                Chit taken by <b>{winner.member_name}</b> for <b>{money(winner.auction_amount)}</b>
              </span>
            ) : (
              <span className="hint">{future ? "Auction not done yet" : "No auction recorded for this month"}</span>
            )}
          </div>
        </div>
        <div className="month-progress">
          <div className="mp-nums">
            <b className={collected >= expected ? "paid" : ""}>{money(collected)}</b>
            <span> collected of {money(expected)}</span>
          </div>
          <div className="progress">
            <span style={{ width: `${pct}%` }} />
          </div>
          <div className="hint">
            {future
              ? "Month not started"
              : pending.length
                ? `${pending.length} member${pending.length > 1 ? "s" : ""} still to pay ${money(pending.reduce((s, x) => s + x.bal, 0))}`
                : "Everyone has paid"}
          </div>
        </div>
      </div>

      <div className="table-wrap">
        <table className="month-ledger">
          <thead>
            <tr>
              <th>Member</th>
              <th className="num">Paid</th>
              <th className="num">Balance</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {list.map(({ r, paid, bal, status }) => (
              <tr key={r.enrollment_id}>
                <td>
                  <span className="lr-ticket">#{r.ticket_no}</span>{" "}
                  <Link to={`/members/${r.member_id}`}>{withRef(r.member_name, r.member_referred_by)}</Link>
                  {r.auction_month === sel && <span className="won-tag" style={{ marginLeft: 8 }}>TOOK CHIT</span>}
                </td>
                <td className="num" data-label="Paid">
                  <b>{money(paid)}</b>
                </td>
                <td className={`num ${bal > 0 && !future ? "due" : ""}`} data-label="Balance">
                  {bal > 0 ? (future ? <span className="hint">{money(bal)}</span> : <b>{money(bal)}</b>) : "—"}
                </td>
                <td className="st">
                  <span className={`pchip ${status[0]}`}>{status[1]}</span>
                </td>
              </tr>
            ))}
          </tbody>
          <tfoot>
            <tr>
              <td>
                <b>Total</b>
              </td>
              <td className="num" data-label="Paid">
                <b className="paid">{money(collected)}</b>
              </td>
              <td className="num" data-label="Balance">
                <b className={!future && expected - collected > 0 ? "due" : ""}>
                  {money(Math.max(expected - collected, 0))}
                </b>
              </td>
              <td></td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  );
}

/** Ticket × month grid (all months at once, for printing). */
function LedgerGrid({ ledger }: { ledger: Ledger }) {
  const g = ledger.group;
  const cur = ledger.current_month;
  const rows = ledger.rows;
  const winnerOf = new Map(rows.filter((r) => r.auction_month).map((r) => [r.auction_month!, r]));
  const toCollect = rows.reduce((s, r) => s + n(r.expected), 0);
  const advance = rows.reduce((s, r) => s + n(r.advance), 0);
  const fmt = (v: number) => v.toLocaleString("en-IN");

  return (
    <div className="card">
      <div className="ticket-kpis" style={{ marginTop: 0 }}>
        <div>
          <span>To collect till M{cur}</span>
          <b>{money(toCollect)}</b>
        </div>
        <div>
          <span>Collected</span>
          <b className="paid">{money(g.total_collected)}</b>
        </div>
        <div>
          <span>Pending</span>
          <b className={n(g.total_due) > 0 ? "due" : "paid"}>{money(g.total_due)}</b>
        </div>
        <div>
          <span>Paid in advance</span>
          <b className="adv">{money(advance)}</b>
        </div>
      </div>

      <div className="ledger-legend no-print">
        <span>
          <i className="lg paid" /> Paid full
        </span>
        <span>
          <i className="lg part" /> Part paid
        </span>
        <span>
          <i className="lg due" /> Not paid
        </span>
        <span>
          <i className="lg adv" /> Paid in advance
        </span>
        <span>
          <span className="won-tag">TAKEN</span> took the chit
        </span>
        <button className="secondary small" onClick={() => window.print()}>
          Print ledger
        </button>
      </div>

      <div className="table-wrap">
        <table className="ledger ledger2">
          <thead>
            <tr>
              <th className="sticky">Member</th>
              <th className="num">Total paid</th>
              <th className="num">Balance</th>
              {ledger.months.map((m) => {
                const w = winnerOf.get(m);
                return (
                  <th key={m} className={`num ${m === cur ? "col-now" : ""}`}>
                    <div className="lh-month">
                      M{m} {m === cur && <span className="now-tag">NOW</span>}
                    </div>
                    <div className="lh-sub">{monthLabel(g.start_date, m)}</div>
                    <div className={`lh-amt ${monthAmount(g, m) !== n(g.monthly_amount) ? "paid" : ""}`}>
                      {money(monthAmount(g, m))}
                    </div>
                    {w && <div className="lh-win">Taken: {w.member_name}</div>}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.enrollment_id}>
                <td className="sticky">
                  <div className="lr-name">
                    <span className="lr-ticket">#{r.ticket_no}</span>
                    <Link to={`/members/${r.member_id}`}>{withRef(r.member_name, r.member_referred_by)}</Link>
                  </div>
                  {r.auction_month && (
                    <div className="lr-won">Took chit in M{r.auction_month}</div>
                  )}
                </td>
                <td className="num">
                  <b>{money(r.total_paid)}</b>
                </td>
                <td className="num">
                  {n(r.due) > 0 ? (
                    <b className="due">{money(r.due)}</b>
                  ) : n(r.advance) > 0 ? (
                    <span className="adv">
                      <b>{money(r.advance)}</b>
                      <div className="lc-sub">advance</div>
                    </span>
                  ) : (
                    <b className="paid">Nil</b>
                  )}
                </td>
                {ledger.months.map((m) => {
                  const amt = monthAmount(g, m);
                  const paid = n(r.months[String(m)]);
                  const future = m > cur;
                  const won = r.auction_month === m;
                  let cls = "";
                  let main: React.ReactNode = "";
                  let sub: React.ReactNode = null;
                  if (future) {
                    if (paid > 0) {
                      cls = "c-adv";
                      main = fmt(paid);
                      sub = "advance";
                    }
                  } else if (paid >= amt) {
                    cls = "c-paid";
                    main = fmt(paid);
                    if (paid > amt) sub = `+${fmt(paid - amt)} extra`;
                  } else if (paid > 0) {
                    cls = "c-part";
                    main = fmt(paid);
                    sub = `bal ${fmt(amt - paid)}`;
                  } else {
                    cls = "c-due";
                    main = fmt(amt);
                    sub = "due";
                  }
                  return (
                    <td key={m} className={`num ${cls} ${m === cur ? "col-now" : ""}`}>
                      <div className="lc-main">{main}</div>
                      {won && <span className="won-tag">TAKEN</span>}
                      {sub && <div className="lc-sub">{sub}</div>}
                    </td>
                  );
                })}
              </tr>
            ))}
          </tbody>
          <tfoot>
            <tr>
              <td className="sticky">
                <b>Collected</b>
                <div className="lc-sub">of expected</div>
              </td>
              <td className="num">
                <b>{money(g.total_collected)}</b>
              </td>
              <td className="num">
                <b className={n(g.total_due) > 0 ? "due" : "paid"}>{money(g.total_due)}</b>
              </td>
              {ledger.months.map((m) => {
                const got = n(ledger.month_totals[String(m)]);
                const exp = monthAmount(g, m) * rows.length;
                const future = m > cur;
                return (
                  <td key={m} className={`num ${m === cur ? "col-now" : ""}`}>
                    {future ? (
                      got ? (
                        <span className="adv">{fmt(got)}</span>
                      ) : (
                        ""
                      )
                    ) : (
                      <>
                        <div className={got >= exp ? "paid" : "due"}>
                          <b>{fmt(got)}</b>
                        </div>
                        <div className="lc-sub">of {fmt(exp)}</div>
                      </>
                    )}
                  </td>
                );
              })}
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  );
}
