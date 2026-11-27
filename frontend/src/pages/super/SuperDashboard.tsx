import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api } from "../../api/client";
import Icon from "../../components/Icon";
import { StatusBadge, validityText } from "../../components/PlanBits";
import type { SuperCompany, SuperDashboard as D } from "../../types";
import { fmtDate, money } from "../../utils/format";

export default function SuperDashboard() {
  const [d, setD] = useState<D | null>(null);
  useEffect(() => {
    api.get<D>("/super/dashboard").then((r) => setD(r.data));
  }, []);
  if (!d) return <p className="sub">Loading…</p>;

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Super Admin</h1>
          <div className="sub">All companies using the app, and the money they pay you</div>
        </div>
        <Link to="/super/companies?new=1">
          <button>+ New company</button>
        </Link>
      </div>

      <div className="stats">
        <Stat label="Companies" value={d.total_companies} icon="groups" />
        <Stat label="Paying (active)" value={d.counts.active} icon="check" tone="good" />
        <Stat label="On free trial" value={d.counts.trial} icon="calendar" />
        <Stat
          label="Payment due / expired"
          value={d.counts.grace + d.counts.expired}
          icon="alert"
          tone={d.counts.grace + d.counts.expired ? "warn" : undefined}
        />
      </div>
      <div className="stats">
        <Stat label="Revenue this month" value={money(d.revenue_this_month)} icon="wallet" tone="good" />
        <Stat label="Revenue this year" value={money(d.revenue_this_year)} icon="reports" />
        <Stat label="Total revenue" value={money(d.revenue_total)} icon="payments" />
        <Stat label="Members (all companies)" value={d.total_members} icon="members" />
      </div>

      <div className="grid-2">
        <CompanyList title="Ending in the next 7 days" items={d.expiring_soon} empty="Nobody's plan ends this week." />
        <CompanyList title="Payment due / expired" items={d.overdue} empty="Everyone has paid." />
      </div>

      <h2 className="section-head">Recent payments</h2>
      <div className="card table-wrap">
        {!d.recent_payments.length ? (
          <div className="empty">No payments entered yet.</div>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Paid on</th>
                <th>Company</th>
                <th>Plan</th>
                <th>Months</th>
                <th className="num">Amount</th>
              </tr>
            </thead>
            <tbody>
              {d.recent_payments.map((p) => (
                <tr key={p.id}>
                  <td>{fmtDate(p.paid_on)}</td>
                  <td>
                    <Link to={`/super/companies/${p.company_id}`}>{p.company_name}</Link>
                  </td>
                  <td>{p.plan_name}</td>
                  <td>{p.months}</td>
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

function Stat({ label, value, icon, tone }: { label: string; value: string | number; icon: string; tone?: "good" | "warn" }) {
  return (
    <div className={`stat ${tone ?? ""}`}>
      <div className="stat-icon">
        <Icon name={icon} />
      </div>
      <div className="label">{label}</div>
      <div className="value">{value}</div>
    </div>
  );
}

function CompanyList({ title, items, empty }: { title: string; items: SuperCompany[]; empty: string }) {
  return (
    <div className="card">
      <h2 style={{ marginTop: 0 }}>{title}</h2>
      {!items.length ? (
        <div className="empty" style={{ padding: 20 }}>
          {empty}
        </div>
      ) : (
        <div className="table-wrap">
          <table>
            <tbody>
              {items.map((c) => (
                <tr key={c.id}>
                  <td>
                    <Link to={`/super/companies/${c.id}`}>
                      <b>{c.name}</b>
                    </Link>
                    <div className="hint">{c.phone ?? c.owner_name ?? ""}</div>
                  </td>
                  <td>
                    <StatusBadge status={c.subscription.status} />
                    <div className="hint">{validityText(c.subscription)}</div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
