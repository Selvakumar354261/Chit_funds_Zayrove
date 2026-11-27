import { useEffect, useState, type FormEvent } from "react";
import { api, errMsg } from "../../api/client";
import Modal from "../../components/Modal";
import { limitText } from "../../components/PlanBits";
import type { Plan } from "../../types";
import { money } from "../../utils/format";

export default function SuperPlans() {
  const [plans, setPlans] = useState<Plan[] | null>(null);
  const [editing, setEditing] = useState<Plan | "new" | null>(null);
  const [error, setError] = useState("");

  const load = () => api.get<Plan[]>("/super/plans").then((r) => setPlans(r.data));
  useEffect(() => {
    load();
  }, []);

  const del = async (p: Plan) => {
    if (!confirm(`Delete plan "${p.name}"?`)) return;
    setError("");
    try {
      await api.delete(`/super/plans/${p.id}`);
      load();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Plans</h1>
          <div className="sub">Prices and limits. Empty limit = unlimited.</div>
        </div>
        <button onClick={() => setEditing("new")}>+ New plan</button>
      </div>
      {error && <div className="alert error">{error}</div>}

      {!plans ? (
        <p className="sub">Loading…</p>
      ) : (
        <div className="plan-cards">
          {plans.map((p) => (
            <div key={p.id} className={`card plan-card ${p.is_active ? "" : "off"}`}>
              <h3>
                {p.name} {!p.is_active && <span className="badge closed">Not available</span>}
              </h3>
              <div className="price">
                {money(p.price_monthly)}
                <span className="sub"> /month</span>
              </div>
              <div className="sub">{money(p.price_yearly)} /year</div>
              <ul>
                <li>{limitText(p.max_groups)} active groups</li>
                <li>{limitText(p.max_members)} members</li>
                <li>{limitText(p.max_agents)} agent logins</li>
              </ul>
              <div className="hint">
                {p.companies ?? 0} {p.companies === 1 ? "company" : "companies"} on this plan
              </div>
              <div className="actions" style={{ marginTop: 14 }}>
                <button className="small secondary" onClick={() => setEditing(p)}>
                  Edit
                </button>
                {!p.companies && (
                  <button className="small danger" onClick={() => del(p)}>
                    Delete
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      {editing && (
        <PlanModal
          plan={editing === "new" ? null : editing}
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

const num = (v: number | null | undefined) => (v == null ? "" : String(v));

function PlanModal({ plan, onClose, onSaved }: { plan: Plan | null; onClose: () => void; onSaved: () => void }) {
  const [f, setF] = useState({
    name: plan?.name ?? "",
    price_monthly: plan ? String(Number(plan.price_monthly)) : "",
    price_yearly: plan ? String(Number(plan.price_yearly)) : "",
    max_groups: num(plan?.max_groups),
    max_members: num(plan?.max_members),
    max_agents: num(plan?.max_agents),
    is_active: plan?.is_active ?? true,
  });
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  const limit = (v: string) => (v.trim() === "" ? null : Number(v));

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    const body = {
      name: f.name,
      price_monthly: Number(f.price_monthly || 0),
      price_yearly: Number(f.price_yearly || 0),
      max_groups: limit(f.max_groups),
      max_members: limit(f.max_members),
      max_agents: limit(f.max_agents),
      is_active: f.is_active,
    };
    try {
      if (plan) await api.put(`/super/plans/${plan.id}`, body);
      else await api.post("/super/plans", body);
      onSaved();
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={plan ? `Edit plan · ${plan.name}` : "New plan"} onClose={onClose}>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <label className="field">
          Plan name
          <input value={f.name} onChange={set("name")} required autoFocus={!plan} />
        </label>
        <div className="form-grid" style={{ marginTop: 12 }}>
          <label className="field">
            Price per month (₹)
            <input type="number" min={0} step="1" value={f.price_monthly} onChange={set("price_monthly")} required />
          </label>
          <label className="field">
            Price per year (₹)
            <input type="number" min={0} step="1" value={f.price_yearly} onChange={set("price_yearly")} required />
          </label>
          <label className="field">
            Max active groups
            <input type="number" min={1} value={f.max_groups} onChange={set("max_groups")} placeholder="Unlimited" />
          </label>
          <label className="field">
            Max members
            <input type="number" min={1} value={f.max_members} onChange={set("max_members")} placeholder="Unlimited" />
          </label>
          <label className="field">
            Max agent logins
            <input type="number" min={0} value={f.max_agents} onChange={set("max_agents")} placeholder="Unlimited" />
          </label>
        </div>
        <label className="check" style={{ marginTop: 14 }}>
          <input type="checkbox" checked={f.is_active} onChange={(e) => setF({ ...f, is_active: e.target.checked })} />
          Available for new companies
        </label>
        <div className="hint" style={{ marginTop: 6 }}>
          Changing limits applies to every company on this plan straight away.
        </div>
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
