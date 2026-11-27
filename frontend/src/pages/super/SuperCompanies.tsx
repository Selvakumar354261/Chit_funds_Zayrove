import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate, useSearchParams } from "react-router-dom";
import { api, errMsg } from "../../api/client";
import Modal from "../../components/Modal";
import { StatusBadge, validityText } from "../../components/PlanBits";
import type { Plan, SuperCompany } from "../../types";
import { money } from "../../utils/format";

export default function SuperCompanies() {
  const [items, setItems] = useState<SuperCompany[] | null>(null);
  const [q, setQ] = useState("");
  const [params, setParams] = useSearchParams();
  const creating = params.get("new") === "1";
  const nav = useNavigate();

  useEffect(() => {
    const t = setTimeout(() => {
      api.get<SuperCompany[]>("/super/companies", { params: { q: q || undefined } }).then((r) => setItems(r.data));
    }, 200);
    return () => clearTimeout(t);
  }, [q]);

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Companies</h1>
          <div className="sub">Every chit fund business using the app</div>
        </div>
        <button onClick={() => setParams({ new: "1" })}>+ New company</button>
      </div>

      <div className="toolbar">
        <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, owner or phone" />
      </div>

      <div className="card table-wrap">
        {!items ? (
          <p className="sub">Loading…</p>
        ) : !items.length ? (
          <div className="empty">No companies yet. Add your first client with “+ New company”.</div>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Company</th>
                <th>Plan</th>
                <th>Status</th>
                <th className="num">Groups</th>
                <th className="num">Members</th>
                <th className="num">Paid so far</th>
              </tr>
            </thead>
            <tbody>
              {items.map((c) => (
                <tr key={c.id} style={{ cursor: "pointer" }} onClick={() => nav(`/super/companies/${c.id}`)}>
                  <td>
                    <Link to={`/super/companies/${c.id}`}>
                      <b>{c.name}</b>
                    </Link>
                    <div className="hint">{[c.owner_name, c.phone].filter(Boolean).join(" · ")}</div>
                  </td>
                  <td>{c.plan?.name ?? <span className="hint">none</span>}</td>
                  <td>
                    <StatusBadge status={c.subscription.status} />
                    <div className="hint">{validityText(c.subscription)}</div>
                  </td>
                  <td className="num">{c.usage.groups}</td>
                  <td className="num">{c.usage.members}</td>
                  <td className="num">{money(c.total_paid)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {creating && (
        <NewCompanyModal
          onClose={() => setParams({})}
          onSaved={(id) => nav(`/super/companies/${id}`)}
        />
      )}
    </>
  );
}

function NewCompanyModal({ onClose, onSaved }: { onClose: () => void; onSaved: (id: number) => void }) {
  const [plans, setPlans] = useState<Plan[]>([]);
  const [f, setF] = useState({
    name: "",
    owner_name: "",
    phone: "",
    email: "",
    address: "",
    plan_id: "",
    trial_days: "14",
    admin_username: "",
    admin_password: "",
    notes: "",
  });
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    api.get<Plan[]>("/super/plans").then((r) => {
      const active = r.data.filter((p) => p.is_active);
      setPlans(active);
      if (active.length) setF((x) => ({ ...x, plan_id: x.plan_id || String(active[0].id) }));
    });
  }, []);

  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const { data } = await api.post<SuperCompany>("/super/companies", {
        ...f,
        plan_id: f.plan_id ? Number(f.plan_id) : null,
        trial_days: Number(f.trial_days || 0),
        owner_name: f.owner_name || null,
        phone: f.phone || null,
        email: f.email || null,
        address: f.address || null,
        notes: f.notes || null,
      });
      onSaved(data.id);
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title="New company" onClose={onClose} wide>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid">
          <label className="field">
            Business name *
            <input value={f.name} onChange={set("name")} required autoFocus placeholder="Business name" />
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
          Address (printed on receipts)
          <input value={f.address} onChange={set("address")} placeholder="e.g. Town, District" />
        </label>

        <h3 style={{ marginTop: 20 }}>Plan</h3>
        <div className="form-grid">
          <label className="field">
            Plan
            <select value={f.plan_id} onChange={set("plan_id")}>
              {plans.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name} — {money(p.price_monthly)}/month
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            Free trial days
            <input type="number" min={0} max={365} value={f.trial_days} onChange={set("trial_days")} />
          </label>
        </div>

        <h3 style={{ marginTop: 20 }}>Admin login for this company</h3>
        <div className="form-grid">
          <label className="field">
            Username *
            <input
              value={f.admin_username}
              onChange={(e) => setF({ ...f, admin_username: e.target.value.trim() })}
              required
              minLength={3}
              pattern="[A-Za-z0-9_.\-]+"
              title="Letters, numbers, _ . - only"
            />
          </label>
          <label className="field">
            Password *
            <input value={f.admin_password} onChange={set("admin_password")} required minLength={6} autoComplete="new-password" />
          </label>
        </div>
        <div className="hint" style={{ marginTop: 6 }}>
          Give these to the client. They log in to the same website and mobile app.
        </div>

        <label className="field" style={{ marginTop: 12 }}>
          Notes (only you see this)
          <input value={f.notes} onChange={set("notes")} />
        </label>

        <div className="actions" style={{ marginTop: 18 }}>
          <button type="submit" disabled={busy}>
            {busy ? "Creating…" : "Create company"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}
