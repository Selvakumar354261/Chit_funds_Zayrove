import { useEffect, useMemo, useState, type FormEvent } from "react";
import { Link } from "react-router-dom";
import { api, errMsg } from "../api/client";
import type { Enrollment, Group, PayMode, Payment } from "../types";
import { money, monthAmount, monthLabel, n, today, withRef } from "../utils/format";

interface Props {
  /** Pre-select a group / ticket (e.g. from group detail page) */
  groupId?: number;
  enrollmentId?: number;
  onSaved?: (p: Payment) => void;
}

export default function PaymentForm({ groupId, enrollmentId, onSaved }: Props) {
  const [groups, setGroups] = useState<Group[]>([]);
  const [gid, setGid] = useState<number | "">(groupId ?? "");
  const [tickets, setTickets] = useState<Enrollment[]>([]);
  const [eid, setEid] = useState<number | "">(enrollmentId ?? "");
  const [history, setHistory] = useState<Payment[]>([]);

  const AUTO = 0; // any amount, filled into the oldest unpaid months first
  const [monthNo, setMonthNo] = useState<number>(AUTO);
  const [amount, setAmount] = useState<string>("");
  const [mode, setMode] = useState<PayMode>("cash");
  const [paidOn, setPaidOn] = useState(today());
  const [note, setNote] = useState("");

  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [saved, setSaved] = useState<Payment | null>(null);
  const [savedSplit, setSavedSplit] = useState<Payment[]>([]);

  useEffect(() => {
    api.get<Group[]>("/groups", { params: { status: "active" } }).then((r) => setGroups(r.data));
  }, []);

  useEffect(() => {
    setTickets([]);
    if (!gid) return;
    api.get<Enrollment[]>(`/groups/${gid}/members`).then((r) => setTickets(r.data));
  }, [gid]);

  const group = groups.find((g) => g.id === gid);
  const ticket = tickets.find((t) => t.id === eid);

  const loadHistory = (id: number) =>
    api.get<Payment[]>("/payments", { params: { enrollment_id: id } }).then((r) => setHistory(r.data));

  useEffect(() => {
    setHistory([]);
    if (eid) loadHistory(eid);
  }, [eid]);

  // paid amount per month for the selected ticket
  const paidByMonth = useMemo(() => {
    const m: Record<number, number> = {};
    history.forEach((p) => (m[p.month_no] = (m[p.month_no] ?? 0) + n(p.amount)));
    return m;
  }, [history]);

  // in month mode, auto-pick first month with balance
  useEffect(() => {
    if (!group || !eid || monthNo === AUTO) return;
    let next = 1;
    for (let i = 1; i <= group.duration_months; i++) {
      if ((paidByMonth[i] ?? 0) < monthAmount(group, i)) {
        next = i;
        break;
      }
    }
    setMonthNo(next);
  }, [group, eid, paidByMonth]);

  const remaining = group
    ? Array.from({ length: group.duration_months }, (_, i) => i + 1).reduce(
        (s, m) => s + Math.max(monthAmount(group, m) - (paidByMonth[m] ?? 0), 0),
        0,
      )
    : 0;
  const balance = !group ? 0 : monthNo === AUTO ? remaining : monthAmount(group, monthNo) - (paidByMonth[monthNo] ?? 0);

  // how an auto amount will be split, oldest month first
  const split = (amt: number) => {
    if (!group || amt <= 0) return [] as [number, number][];
    const out: [number, number][] = [];
    let left = amt;
    for (let m = 1; m <= group.duration_months && left > 0; m++) {
      const b = monthAmount(group, m) - (paidByMonth[m] ?? 0);
      if (b <= 0) continue;
      const take = Math.min(b, left);
      out.push([m, take]);
      left -= take;
    }
    return out;
  };

  useEffect(() => {
    // month mode: fill that month's balance; auto: leave empty for any amount
    setAmount(monthNo !== AUTO && balance > 0 ? String(balance) : "");
  }, [balance, monthNo]);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (!eid) return;
    setSaving(true);
    setError("");
    try {
      let data: Payment;
      if (monthNo === AUTO) {
        const r = await api.post<{ payments: Payment[] }>("/payments/collect", {
          enrollment_id: eid,
          amount: Number(amount),
          mode,
          paid_on: paidOn,
          note: note || null,
        });
        data = r.data.payments[0];
        setSavedSplit(r.data.payments);
        setAmount("");
      } else {
        data = (
          await api.post<Payment>("/payments", {
            enrollment_id: eid,
            month_no: monthNo,
            amount: Number(amount),
            mode,
            paid_on: paidOn,
            note: note || null,
          })
        ).data;
        setSavedSplit([data]);
      }
      setSaved(data);
      setNote("");
      await loadHistory(Number(eid));
      api.get<Enrollment[]>(`/groups/${gid}/members`).then((r) => setTickets(r.data));
      onSaved?.(data);
    } catch (err) {
      setError(errMsg(err));
    } finally {
      setSaving(false);
    }
  };

  return (
    <form onSubmit={submit}>
      {error && <div className="alert error">{error}</div>}
      {saved && (
        <div className="alert success">
          Saved {money(savedSplit.reduce((s, x) => s + n(x.amount), 0))} — receipt <b>{saved.batch_no ?? saved.receipt_no}</b>
          {savedSplit.length > 1 && <> ({savedSplit.map((x) => `M${x.month_no} ${money(x.amount)}`).join(" · ")})</>}.{" "}
          <Link to={`/receipt/${saved.id}`} target="_blank">
            Print receipt
          </Link>
        </div>
      )}

      <div className="form-grid">
        <label className="field">
          Chit group
          <select
            value={gid}
            onChange={(e) => {
              setGid(e.target.value ? Number(e.target.value) : "");
              setEid("");
              setSaved(null);
            }}
            disabled={!!groupId}
            required
          >
            <option value="">Select group</option>
            {groups.map((g) => (
              <option key={g.id} value={g.id}>
                {g.name}
              </option>
            ))}
          </select>
        </label>

        <label className="field">
          Ticket / Member
          <select
            value={eid}
            onChange={(e) => {
              setEid(e.target.value ? Number(e.target.value) : "");
              setSaved(null);
            }}
            disabled={!gid || !!enrollmentId}
            required
          >
            <option value="">Select member</option>
            {tickets.map((t) => (
              <option key={t.id} value={t.id}>
                #{t.ticket_no} — {withRef(t.member_name, t.member_referred_by)} ({t.member_phone})
              </option>
            ))}
          </select>
        </label>

        <label className="field">
          Month
          <select value={monthNo} onChange={(e) => setMonthNo(Number(e.target.value))} disabled={!group}>
            {group && <option value={AUTO}>Auto — oldest unpaid month first</option>}
            {group &&
              Array.from({ length: group.duration_months }, (_, i) => i + 1).map((m) => {
                const paid = paidByMonth[m] ?? 0;
                const full = paid >= monthAmount(group, m);
                return (
                  <option key={m} value={m} disabled={full}>
                    M{m} · {monthLabel(group.start_date, m)} · {money(monthAmount(group, m))}
                    {full ? " ✓ paid" : paid ? ` (paid ${paid})` : ""}
                  </option>
                );
              })}
          </select>
        </label>

        <label className="field">
          Amount (₹){" "}
          {group && (
            <span className="hint">
              {monthNo === AUTO ? `any amount · total remaining ${money(remaining)}` : `balance ${money(balance)}`}
            </span>
          )}
          <input
            type="number"
            min="1"
            step="0.01"
            max={balance > 0 ? balance : undefined}
            value={amount}
            onChange={(e) => setAmount(e.target.value)}
            required
          />
        </label>

        <label className="field">
          Mode
          <select value={mode} onChange={(e) => setMode(e.target.value as PayMode)}>
            <option value="cash">Cash</option>
            <option value="upi">UPI</option>
            <option value="bank">Bank transfer</option>
            <option value="cheque">Cheque</option>
          </select>
        </label>

        <label className="field">
          Paid on
          <input type="date" value={paidOn} max={today()} onChange={(e) => setPaidOn(e.target.value)} required />
        </label>
      </div>

      <label className="field" style={{ marginTop: 12 }}>
        Note
        <input value={note} onChange={(e) => setNote(e.target.value)} placeholder="UPI ref no, cheque no, etc." />
      </label>

      {monthNo === AUTO && split(Number(amount)).length > 0 && group && (
        <div className="alert success" style={{ marginTop: 12 }}>
          Will be applied to:{" "}
          {split(Number(amount))
            .map(([m, a]) => {
              const left = monthAmount(group, m) - (paidByMonth[m] ?? 0) - a;
              return `M${m} ${money(a)}${left <= 0 ? " ✓" : ` (${money(left)} still due)`}`;
            })
            .join(" · ")}
        </div>
      )}
      {ticket && ticket.months_elapsed > 0 && (
        <p className="sub">
          This month (M{ticket.months_elapsed}): paid {money(ticket.current_month_paid)} · balance{" "}
          <b className={n(ticket.current_month_balance) > 0 ? "due" : "paid"}>{money(ticket.current_month_balance)}</b>
        </p>
      )}
      {ticket && (
        <p className="sub">
          {withRef(ticket.member_name, ticket.member_referred_by)}: paid {money(ticket.total_paid)} of {money(ticket.expected)} till month{" "}
          {ticket.months_elapsed} —{" "}
          {n(ticket.due) > 0 ? <span className="due">due {money(ticket.due)}</span> : <span className="paid">no dues</span>}
        </p>
      )}

      <div className="actions" style={{ marginTop: 14 }}>
        <button type="submit" disabled={saving || !eid || balance <= 0}>
          {saving ? "Saving…" : "Save payment"}
        </button>
      </div>
    </form>
  );
}
