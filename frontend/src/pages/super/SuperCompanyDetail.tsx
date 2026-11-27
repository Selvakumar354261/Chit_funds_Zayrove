import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { api, errMsg } from "../../api/client";
import { useAuth } from "../../auth/AuthContext";
import Modal from "../../components/Modal";
import { StatusBadge, UsageBars, planPrice, validityText } from "../../components/PlanBits";
import type { AppUser, Plan, SuperCompany } from "../../types";
import { fmtDate, modeLabel, money, today } from "../../utils/format";

type Dialog = "edit" | "pay" | { reset: AppUser } | null;

export default function SuperCompanyDetail() {
  const { id } = useParams();
  const nav = useNavigate();
  const { loginAs } = useAuth();
  const [c, setC] = useState<SuperCompany | null>(null);
  const [plans, setPlans] = useState<Plan[]>([]);
  const [dialog, setDialog] = useState<Dialog>(null);
  const [error, setError] = useState("");

  const load = () => api.get<SuperCompany>(`/super/companies/${id}`).then((r) => setC(r.data));
  useEffect(() => {
    load().catch((e) => setError(errMsg(e)));
    api.get<Plan[]>("/super/plans").then((r) => setPlans(r.data));
  }, [id]);

  const run = async (fn: () => Promise<unknown>) => {
    setError("");
    try {
      await fn();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  if (!c) return error ? <div className="alert error">{error}</div> : <p className="sub">Loading…</p>;
  const s = c.subscription;
  const suspended = c.status === "suspended";
  const latestPaymentId = c.payments?.length ? Math.max(...c.payments.map((p) => p.id)) : null;

  const toggleSuspend = () =>
    run(async () => {
      const msg = suspended
        ? `Activate ${c.name}? They can log in again.`
        : `Suspend ${c.name}? Nobody from this company can log in until you activate it.`;
      if (!confirm(msg)) return;
      await api.put(`/super/companies/${c.id}`, { status: suspended ? "active" : "suspended" });
      await load();
    });

  const del = () =>
    run(async () => {
      const typed = prompt(
        `This deletes ${c.name} and ALL its groups, members and payments for ever.\nType the company name to confirm:`,
      );
      if (typed?.trim() !== c.name) return;
      await api.delete(`/super/companies/${c.id}`);
      nav("/super/companies");
    });

  const delPayment = (pid: number) =>
    run(async () => {
      if (!confirm("Delete this payment? The plan end date goes back to what it was before.")) return;
      await api.delete(`/super/companies/${c.id}/payments/${pid}`);
      await load();
    });

  return (
    <>
      <Link to="/super/companies" className="back-link">
        ← Companies
      </Link>
      <div className="page-head">
        <div>
          <h1 style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
            {c.name} <StatusBadge status={s.status} />
          </h1>
          <div className="sub">
            Customer since {fmtDate(c.created_at.slice(0, 10))} · paid {money(c.total_paid)} so far
          </div>
        </div>
        <div className="actions">
          <button onClick={() => setDialog("pay")}>+ Record payment</button>
          <button className="secondary" onClick={() => run(() => loginAs(c.id))} disabled={suspended}>
            Login as
          </button>
          <button className="secondary" onClick={() => setDialog("edit")}>
            Edit
          </button>
          <button className={suspended ? "secondary" : "danger"} onClick={toggleSuspend}>
            {suspended ? "Activate" : "Suspend"}
          </button>
          {suspended && (
            <button className="danger" onClick={del}>
              Delete
            </button>
          )}
        </div>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="grid-2">
        <div className="card">
          <h2 style={{ marginTop: 0 }}>{c.plan ? `${c.plan.name} plan` : "No plan"}</h2>
          <div className="sub">{validityText(s)}</div>
          {c.plan && <div className="sub" style={{ marginTop: 4 }}>{planPrice(c.plan)}</div>}
          {s.status === "grace" && (
            <div className="alert warn" style={{ marginTop: 12 }}>
              Read-only after {s.grace_days} days past the end date.
            </div>
          )}
          <h3 style={{ marginTop: 20 }}>Usage</h3>
          <UsageBars usage={c.usage} plan={c.plan} />
        </div>
        <div className="card">
          <h2 style={{ marginTop: 0 }}>Details</h2>
          <div className="info-grid">
            <Info label="Owner" value={c.owner_name} />
            <Info label="Phone" value={c.phone} />
            <Info label="Email" value={c.email} />
            <Info label="Address" value={c.address} />
            <Info label="Notes" value={c.notes} />
          </div>
        </div>
      </div>

      <h2 className="section-head">Payments</h2>
      <div className="card table-wrap">
        {!c.payments?.length ? (
          <div className="empty">No payments yet. Use “+ Record payment” when the client pays you.</div>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Paid on</th>
                <th>Plan</th>
                <th>Period</th>
                <th>Mode</th>
                <th className="num">Amount</th>
                <th></th>
              </tr>
            </thead>
            <tbody>
              {c.payments.map((p) => (
                <tr key={p.id}>
                  <td>{fmtDate(p.paid_on)}</td>
                  <td>{p.plan_name}</td>
                  <td>
                    {fmtDate(p.period_from)} – {fmtDate(p.period_to)}{" "}
                    <span className="hint">({p.months} mo)</span>
                    {p.note && <div className="hint">{p.note}</div>}
                  </td>
                  <td>{modeLabel[p.mode] ?? p.mode}</td>
                  <td className="num">{money(p.amount)}</td>
                  <td className="actions">
                    {p.id === latestPaymentId && (
                      <button className="small danger" onClick={() => delPayment(p.id)}>
                        Delete
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      <h2 className="section-head">Logins</h2>
      <div className="card table-wrap">
        <table>
          <tbody>
            {c.users?.map((u) => (
              <tr key={u.id}>
                <td>
                  <b>{u.username}</b>
                </td>
                <td>
                  <span className={`badge ${u.role === "admin" ? "active" : "closed"}`}>
                    {u.role === "admin" ? "Admin" : "Agent"}
                  </span>
                </td>
                <td className="actions">
                  <button className="small secondary" onClick={() => setDialog({ reset: u })}>
                    Reset password
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {dialog === "edit" && (
        <EditModal
          c={c}
          plans={plans}
          onClose={() => setDialog(null)}
          onSaved={(x) => {
            setC(x);
            setDialog(null);
          }}
        />
      )}
      {dialog === "pay" && (
        <PayModal
          c={c}
          plans={plans.filter((p) => p.is_active || p.id === c.plan?.id)}
          onClose={() => setDialog(null)}
          onSaved={(x) => {
            setC(x);
            setDialog(null);
          }}
        />
      )}
      {dialog && typeof dialog === "object" && <ResetModal user={dialog.reset} onClose={() => setDialog(null)} />}
    </>
  );
}

function Info({ label, value }: { label: string; value: string | null }) {
  return (
    <div>
      <div className="label">{label}</div>
      <div className="value">{value || "—"}</div>
    </div>
  );
}

const pad = (n: number) => String(n).padStart(2, "0");
const isoLocal = (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;

const nextDay = (iso: string) => {
  const d = new Date(iso + "T00:00:00");
  d.setDate(d.getDate() + 1);
  return isoLocal(d);
};

/** Last day of a period of `months` starting on `iso` (same rule as the server). */
const periodEnd = (iso: string, months: number) => {
  const d = new Date(iso + "T00:00:00");
  const day = d.getDate();
  d.setDate(1);
  d.setMonth(d.getMonth() + months);
  d.setDate(Math.min(day, new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()) - 1);
  return isoLocal(d);
};

function PayModal({
  c,
  plans,
  onClose,
  onSaved,
}: {
  c: SuperCompany;
  plans: Plan[];
  onClose: () => void;
  onSaved: (c: SuperCompany) => void;
}) {
  const [planId, setPlanId] = useState(String(c.plan?.id ?? plans[0]?.id ?? ""));
  const [months, setMonths] = useState(12);
  const [amount, setAmount] = useState("");
  const [paidOn, setPaidOn] = useState(today());
  const [mode, setMode] = useState("upi");
  const [note, setNote] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const plan = plans.find((p) => String(p.id) === planId);
  const suggested = plan
    ? months % 12 === 0
      ? Number(plan.price_yearly) * (months / 12)
      : Number(plan.price_monthly) * months
    : 0;
  useEffect(() => setAmount(String(suggested)), [suggested]);

  // same rule as the server: early renewal adds after the current end, late renewal starts today
  const t = today();
  const from = c.subscription.valid_until >= t ? nextDay(c.subscription.valid_until) : t;
  const to = periodEnd(from, months);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const { data } = await api.post<SuperCompany>(`/super/companies/${c.id}/payments`, {
        plan_id: Number(planId),
        months,
        amount: Number(amount),
        paid_on: paidOn,
        mode,
        note: note || null,
      });
      onSaved(data);
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={`Record payment · ${c.name}`} onClose={onClose}>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid">
          <label className="field">
            Plan
            <select value={planId} onChange={(e) => setPlanId(e.target.value)} required>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            Period
            <select value={months} onChange={(e) => setMonths(Number(e.target.value))}>
              {[1, 3, 6, 12, 24].map((m) => (
                <option key={m} value={m}>
                  {m === 12 ? "1 year" : m === 24 ? "2 years" : `${m} ${m === 1 ? "month" : "months"}`}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            Amount received (₹)
            <input type="number" min={0} step="0.01" value={amount} onChange={(e) => setAmount(e.target.value)} required />
          </label>
          <label className="field">
            Paid on
            <input type="date" value={paidOn} onChange={(e) => setPaidOn(e.target.value)} required />
          </label>
          <label className="field">
            Mode
            <select value={mode} onChange={(e) => setMode(e.target.value)}>
              <option value="upi">UPI</option>
              <option value="cash">Cash</option>
              <option value="bank">Bank</option>
              <option value="cheque">Cheque</option>
            </select>
          </label>
          <label className="field">
            Note
            <input value={note} onChange={(e) => setNote(e.target.value)} placeholder="UPI ref no, etc." />
          </label>
        </div>
        <div className="alert info" style={{ marginTop: 14 }}>
          Plan will run <b>{fmtDate(from)}</b> to <b>{fmtDate(to)}</b>.
        </div>
        <div className="actions" style={{ marginTop: 12 }}>
          <button type="submit" disabled={busy || !plan}>
            {busy ? "Saving…" : "Save payment"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}

function EditModal({
  c,
  plans,
  onClose,
  onSaved,
}: {
  c: SuperCompany;
  plans: Plan[];
  onClose: () => void;
  onSaved: (c: SuperCompany) => void;
}) {
  const [f, setF] = useState({
    name: c.name,
    owner_name: c.owner_name ?? "",
    phone: c.phone ?? "",
    email: c.email ?? "",
    address: c.address ?? "",
    plan_id: String(c.plan?.id ?? ""),
    valid_until: c.subscription.valid_until,
    notes: c.notes ?? "",
  });
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const { data } = await api.put<SuperCompany>(`/super/companies/${c.id}`, {
        ...f,
        plan_id: f.plan_id ? Number(f.plan_id) : null,
        owner_name: f.owner_name || null,
        phone: f.phone || null,
        email: f.email || null,
        address: f.address || null,
        notes: f.notes || null,
      });
      onSaved(data);
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={`Edit · ${c.name}`} onClose={onClose} wide>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid">
          <label className="field">
            Business name
            <input value={f.name} onChange={set("name")} required />
          </label>
          <label className="field">
            Owner name
            <input value={f.owner_name} onChange={set("owner_name")} />
          </label>
          <label className="field">
            Phone
            <input value={f.phone} onChange={set("phone")} maxLength={15} />
          </label>
          <label className="field">
            Email
            <input type="email" value={f.email} onChange={set("email")} />
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          Address
          <input value={f.address} onChange={set("address")} />
        </label>
        <div className="form-grid" style={{ marginTop: 12 }}>
          <label className="field">
            Plan
            <select value={f.plan_id} onChange={set("plan_id")}>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                  {!p.is_active ? " (not available)" : ""}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            <span>
              Valid until <span className="hint">extend trial / give free days</span>
            </span>
            <input type="date" value={f.valid_until} onChange={set("valid_until")} required />
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          Notes (only you see this)
          <input value={f.notes} onChange={set("notes")} />
        </label>
        <div className="actions" style={{ marginTop: 18 }}>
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

function ResetModal({ user, onClose }: { user: AppUser; onClose: () => void }) {
  const [pw, setPw] = useState("");
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    try {
      await api.put(`/super/users/${user.id}/password`, { password: pw });
      setMsg({ ok: true, text: `Password changed. Tell ${user.username} the new password.` });
    } catch (err) {
      setMsg({ ok: false, text: errMsg(err) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={`Reset password · ${user.username}`} onClose={onClose}>
      <form onSubmit={submit}>
        {msg && <div className={`alert ${msg.ok ? "success" : "error"}`}>{msg.text}</div>}
        <label className="field">
          New password
          <input value={pw} onChange={(e) => setPw(e.target.value)} minLength={6} required autoFocus autoComplete="new-password" />
        </label>
        <div className="actions" style={{ marginTop: 18 }}>
          {!msg?.ok && (
            <button type="submit" disabled={busy}>
              {busy ? "Saving…" : "Change password"}
            </button>
          )}
          <button type="button" className="secondary" onClick={onClose}>
            {msg?.ok ? "Done" : "Cancel"}
          </button>
        </div>
      </form>
    </Modal>
  );
}
