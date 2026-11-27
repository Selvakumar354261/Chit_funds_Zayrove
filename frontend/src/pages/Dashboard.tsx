import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api } from "../api/client";
import FundEntryModal from "../components/FundEntryModal";
import type { Dashboard as D, DuesReport, FundSummary, Group } from "../types";
import { fmtDate, modeLabel, money, withRef } from "../utils/format";
import { isSectionVisible } from "../components/Layout";

const SEG_COLORS = ["#6d6df5", "#60a5fa", "#5eead4", "#8b8bff", "#38bdf8", "#a78bfa"];
const pct = (part: number, whole: number) => (whole > 0 ? (part / whole) * 100 : 0);

/* Decorative wave used as card artwork (not a data series). */
function Wave({ id, from, to, area = true }: { id: string; from: string; to: string; area?: boolean }) {
  const d = "M0 70 C 40 20, 80 20, 120 55 S 200 95, 240 50 S 300 10, 320 30";
  return (
    <svg className="kpi-viz" viewBox="0 0 320 92" preserveAspectRatio="none" aria-hidden="true">
      <defs>
        <linearGradient id={`${id}-f`} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor={to} stopOpacity=".55" />
          <stop offset="1" stopColor={to} stopOpacity="0" />
        </linearGradient>
        <linearGradient id={`${id}-s`} x1="0" y1="0" x2="1" y2="0">
          {/* style (not attribute) so CSS variables like var(--wave-hi) resolve */}
          <stop offset="0" style={{ stopColor: from }} />
          <stop offset="1" style={{ stopColor: to }} />
        </linearGradient>
      </defs>
      {area && <path d={`${d} L320 92 L0 92 Z`} fill={`url(#${id}-f)`} />}
      <path d={d} fill="none" stroke={`url(#${id}-s)`} strokeWidth="2.5" strokeDasharray={area ? undefined : "1 7"} strokeLinecap="round" />
    </svg>
  );
}

function Donut({ values, total }: { values: number[]; total: number }) {
  const r = 40;
  const c = 2 * Math.PI * r;
  const gap = values.filter((v) => v > 0).length > 1 ? 1.2 : 0;
  let offset = 0;
  return (
    <svg viewBox="0 0 100 100" aria-hidden="true">
      <circle cx="50" cy="50" r={r} fill="none" stroke="rgba(148,163,214,.12)" strokeWidth="13" />
      {total > 0 &&
        values.map((v, i) => {
          const len = (v / total) * c;
          const seg = (
            <circle
              key={i}
              cx="50"
              cy="50"
              r={r}
              fill="none"
              stroke={SEG_COLORS[i % SEG_COLORS.length]}
              strokeWidth="13"
              strokeDasharray={`${Math.max(len - gap, 0)} ${c}`}
              strokeDashoffset={-offset}
            />
          );
          offset += len;
          return seg;
        })}
    </svg>
  );
}

export default function Dashboard() {
  const [d, setD] = useState<D | null>(null);
  const [groups, setGroups] = useState<Group[]>([]);
  const [fund, setFund] = useState<FundSummary | null>(null);
  const [dues, setDues] = useState<DuesReport | null>(null);
  const [fundModal, setFundModal] = useState(false);
  const loadFund = () => api.get<FundSummary>("/fund").then((r) => setFund(r.data));

  useEffect(() => {
    loadFund();
    api.get<DuesReport>("/reports/dues").then((r) => setDues(r.data));
    api.get<D>("/reports/dashboard").then((r) => setD(r.data));
    api.get<Group[]>("/groups").then((r) => setGroups(r.data));
  }, []);

  if (!d) return <p className="sub">Loading…</p>;

  const active = groups.filter((g) => g.status === "active");
  const collected = groups.reduce((s, g) => s + Number(g.total_collected), 0);
  const due = Number(d.total_due);
  const rate = pct(collected, collected + due);
  const chitTotal = groups.reduce((s, g) => s + Number(g.chit_value), 0);


  return (
    <>
      <div className="page-head">
        <div>
          <h1>Overview</h1>
          <div className="sub">{fmtDate(new Date().toISOString().slice(0, 10))}</div>
        </div>
        {isSectionVisible("/payments") && (
          <div className="actions">
            <Link className="btn" to="/payments">
              + Collect payment
            </Link>
          </div>
        )}
      </div>

      {fund && (
        <div className="card my-balance">
          <div className="mb-main">
            <div className="label">My Balance</div>
            <div className="mb-value">{money(fund.balance)}</div>
            <div className="actions">
              <button className="small" onClick={() => setFundModal(true)}>
                + Add money
              </button>
              <Link className="btn small secondary" to="/balance">
                View details
              </Link>
            </div>
          </div>
          <div className="mb-parts">
            <div>
              <span>Money added</span>
              <b className="paid">+ {money(Number(fund.added) - Number(fund.withdrawn))}</b>
            </div>
            <div>
              <span>Commission earned</span>
              <b className="paid">+ {money(fund.commission)}</b>
              {Number(fund.commission_pending) > 0 && (
                <small className="hint">{money(fund.commission_pending)} to come</small>
              )}
            </div>
            <div>
              <span>My installments paid</span>
              <b className="due">− {money(fund.own_paid)}</b>
            </div>
          </div>
        </div>
      )}
      {fundModal && (
        <FundEntryModal
          kind="add"
          onClose={() => setFundModal(false)}
          onSaved={() => {
            setFundModal(false);
            loadFund();
          }}
        />
      )}

      <div className="kpis">
        <div className="card kpi">
          <div className="label">
            This Month <span className="live">Live</span>
          </div>
          <div className="value">{money(d.collected_this_month)}</div>
          <div className="meta">
            <b>{money(d.collected_today)}</b> collected today
          </div>
          <Wave id="w1" from="#5b5bf0" to="#38bdf8" area={false} />
        </div>

        <div className="card kpi">
          <div className="label">
            Customer Dues
            <Link to="/reports" className="kpi-link">
              View all
            </Link>
          </div>
          {(() => {
            // one line per customer (their tickets added together), most owed first
            const byMember = new Map<number, { name: string; amount: number }>();
            (dues?.items ?? []).forEach((e) => {
              const cur = byMember.get(e.member_id) ?? { name: withRef(e.member_name, e.member_referred_by), amount: 0 };
              cur.amount += Number(e.due);
              byMember.set(e.member_id, cur);
            });
            const list = [...byMember.entries()].sort((x, y) => y[1].amount - x[1].amount);
            if (!dues) return <div className="meta">Loading…</div>;
            if (list.length === 0) return <div className="due-empty">Everyone has paid</div>;
            return (
              <>
                <div className="due-list">
                  {list.slice(0, 3).map(([id, x]) => (
                    <Link key={id} to={`/members/${id}`} className="due-row">
                      <span className="due-name">{x.name}</span>
                      <b>{money(x.amount)}</b>
                    </Link>
                  ))}
                </div>
                <div className="meta" style={{ marginBottom: 18 }}>
                  {list.length > 3 ? `+${list.length - 3} more · ` : ""}
                  <b className="bad">{list.length}</b> customer{list.length > 1 ? "s" : ""} to pay {money(dues.total_due)}
                </div>
              </>
            );
          })()}
        </div>

        <div className="card kpi">
          <div className="label">Active Groups</div>
          <div className="value">{d.active_groups}</div>
          <div className="meta">
            <b>{d.total_groups}</b> groups in total
          </div>
          <Wave id="w2" from="#34d399" to="#34d399" />
        </div>

        <div className="card kpi">
          <div className="label">Pending Dues</div>
          <div className="value">{money(d.total_due)}</div>
          <div className="meta">
            <b className={rate < 50 ? "bad" : ""}>{rate.toFixed(1)}%</b> collection rate
          </div>
          <Wave id="w3" from="var(--wave-hi)" to="var(--brand)" area={false} />
        </div>
      </div>

      <div className="dash-row">
        <div className="card">
          <div className="page-head" style={{ marginBottom: 18 }}>
            <h2 style={{ margin: 0 }}>Chit Value by Group</h2>
            <span className="chip">{active.length} active</span>
          </div>
          <div className="donut-wrap">
            <div className="donut">
              <Donut values={groups.map((g) => Number(g.chit_value))} total={chitTotal} />
              <div className="donut-center">
                <b>{money(chitTotal)}</b>
                <span>Total Chit Value</span>
              </div>
            </div>
            <div className="legend">
              {groups.length === 0 && <span className="sub">No groups yet</span>}
              {groups.map((g, i) => (
                <div className="legend-row" key={g.id}>
                  <i style={{ background: SEG_COLORS[i % SEG_COLORS.length] }} />
                  <span className="nm">{g.name}</span>
                  <span className="pct">{pct(Number(g.chit_value), chitTotal).toFixed(1)}%</span>
                  <span className="amt">{money(g.chit_value)}</span>
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="card">
          <div className="page-head" style={{ marginBottom: 18 }}>
            <h2 style={{ margin: 0 }}>Group Collection Progress</h2>
            <span className="chip">Collected / Due</span>
          </div>
          <div className="bars">
            {active.length === 0 && <span className="sub">No active groups</span>}
            {active.map((g) => {
              const c = Number(g.total_collected);
              const p = pct(c, c + Number(g.total_due));
              return (
                <div className="bar-row" key={g.id}>
                  <Link className="nm" to={`/groups/${g.id}`} style={{ color: "inherit" }}>
                    {g.name} <span className="sub" style={{ fontSize: 12 }}>· M{g.current_month}/{g.duration_months}</span>
                  </Link>
                  <div className="bar-track">
                    <div className="bar-fill" style={{ width: `${Math.max(p, 1.5)}%` }} />
                  </div>
                  <span className="num">
                    {money(c)} / {money(c + Number(g.total_due))}
                  </span>
                </div>
              );
            })}
          </div>
          <div className="summary-pill">
            <span>Overall Collection Rate</span>
            <b>{rate.toFixed(1)}%</b>
          </div>
        </div>
      </div>

      <div className="card">
        <div className="page-head" style={{ marginBottom: 14 }}>
          <h2 style={{ margin: 0 }}>Recent Payments</h2>
          {isSectionVisible("/reports") && <Link className="btn secondary small" to="/reports">View all</Link>}
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Receipt</th>
                <th>Date</th>
                <th>Member</th>
                <th>Group</th>
                <th>Month</th>
                <th>Mode</th>
                <th className="num">Amount</th>
              </tr>
            </thead>
            <tbody>
              {d.recent_payments.length === 0 && (
                <tr>
                  <td colSpan={7} className="empty">
                    No payments yet
                  </td>
                </tr>
              )}
              {d.recent_payments.map((p) => (
                <tr key={p.id}>
                  <td>
                    <Link to={`/receipt/${p.id}`}>{p.receipt_no}</Link>
                  </td>
                  <td>{fmtDate(p.paid_on)}</td>
                  <td>
                    <Link to={`/members/${p.member_id}`}>{withRef(p.member_name, p.member_referred_by)}</Link>
                  </td>
                  <td>
                    <Link to={`/groups/${p.group_id}`}>{p.group_name}</Link> #{p.ticket_no}
                  </td>
                  <td>M{p.month_no}</td>
                  <td>{modeLabel[p.mode]}</td>
                  <td className="num">{money(p.amount)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
}
