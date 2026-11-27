import { useEffect, useState, type FormEvent } from "react";
import { api, errMsg } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { SUPPORT_PHONE, VENDOR_NAME } from "../brand";
import { StatusBadge, UsageBars, limitText, planPrice, validityText } from "../components/PlanBits";
import type { CompanyProfile } from "../types";
import { fmtDate, modeLabel, money } from "../utils/format";

/** Company admin: business details (printed on receipts) and the subscription plan. */
export default function CompanyPlan() {
  const { refresh } = useAuth();
  const [c, setC] = useState<CompanyProfile | null>(null);
  const [form, setForm] = useState({ name: "", owner_name: "", phone: "", email: "", address: "" });
  const [msg, setMsg] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);

  const load = () =>
    api.get<CompanyProfile>("/company").then(({ data }) => {
      setC(data);
      setForm({
        name: data.name,
        owner_name: data.owner_name ?? "",
        phone: data.phone ?? "",
        email: data.email ?? "",
        address: data.address ?? "",
      });
    });
  useEffect(() => {
    load();
  }, []);

  const save = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setMsg(null);
    try {
      await api.put("/company", form);
      await Promise.all([load(), refresh()]);
      setMsg({ ok: true, text: "Saved. Receipts will show these details." });
    } catch (err) {
      setMsg({ ok: false, text: errMsg(err) });
    } finally {
      setBusy(false);
    }
  };

  if (!c) return <p className="sub">Loading…</p>;
  const s = c.subscription;
  const set = (k: keyof typeof form) => (e: { target: { value: string } }) => setForm({ ...form, [k]: e.target.value });

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Company & Plan</h1>
          <div className="sub">Your business details and subscription</div>
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="section-head" style={{ marginTop: 0 }}>
            <h2 style={{ margin: 0 }}>{c.plan ? `${c.plan.name} plan` : "No plan yet"}</h2>
            <StatusBadge status={s.status} />
          </div>
          <div className="sub">{validityText(s)}</div>
          {c.plan && <div className="sub" style={{ marginTop: 4 }}>{planPrice(c.plan)}</div>}
          <h3 style={{ marginTop: 22 }}>Usage</h3>
          <UsageBars usage={c.usage} plan={c.plan} />
          {c.plan && (
            <div className="hint" style={{ marginTop: 8 }}>
              Plan limits: {limitText(c.plan.max_groups)} groups · {limitText(c.plan.max_members)} members ·{" "}
              {limitText(c.plan.max_agents)} agents
            </div>
          )}
          <div className="alert info" style={{ marginTop: 18, marginBottom: 0 }}>
            To renew or upgrade, pay {VENDOR_NAME}
            {SUPPORT_PHONE ? (
              <>
                {" "}
                (call / UPI <b>{SUPPORT_PHONE}</b>)
              </>
            ) : null}
            . Your plan is extended as soon as the payment is entered.
          </div>
        </div>

        <form className="card" onSubmit={save}>
          <h2 style={{ marginTop: 0 }}>Business details</h2>
          <div className="sub" style={{ marginBottom: 14 }}>
            Name and address are printed on every receipt.
          </div>
          {msg && <div className={`alert ${msg.ok ? "success" : "error"}`}>{msg.text}</div>}
          <label className="field">
            Business name
            <input value={form.name} onChange={set("name")} required maxLength={150} />
          </label>
          <label className="field" style={{ marginTop: 12 }}>
            Address / receipt second line
            <input value={form.address} onChange={set("address")} placeholder="e.g. Town, District" />
          </label>
          <div className="form-grid" style={{ marginTop: 12 }}>
            <label className="field">
              Owner name
              <input value={form.owner_name} onChange={set("owner_name")} />
            </label>
            <label className="field">
              Phone
              <input value={form.phone} onChange={set("phone")} maxLength={15} />
            </label>
          </div>
          <label className="field" style={{ marginTop: 12 }}>
            Email
            <input type="email" value={form.email} onChange={set("email")} />
          </label>
          <div className="actions" style={{ marginTop: 18 }}>
            <button type="submit" disabled={busy || s.read_only}>
              {busy ? "Saving…" : "Save"}
            </button>
          </div>
        </form>
      </div>

      <h2 className="section-head">Payment history</h2>
      <div className="card table-wrap">
        {!c.payments?.length ? (
          <div className="empty">No payments yet{s.status === "trial" ? " — you are on the free trial" : ""}.</div>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Paid on</th>
                <th>Plan</th>
                <th>Period</th>
                <th>Mode</th>
                <th className="num">Amount</th>
              </tr>
            </thead>
            <tbody>
              {c.payments.map((p) => (
                <tr key={p.id}>
                  <td>{fmtDate(p.paid_on)}</td>
                  <td>{p.plan_name ?? "—"}</td>
                  <td>
                    {fmtDate(p.period_from)} – {fmtDate(p.period_to)}{" "}
                    <span className="hint">
                      ({p.months} {p.months === 1 ? "month" : "months"})
                    </span>
                  </td>
                  <td>{modeLabel[p.mode] ?? p.mode}</td>
                  <td className="num">{money(p.amount)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </>
  );
}
