import { useEffect, useState } from "react";
import { api, errMsg } from "../api/client";
import type { AgentDue, Num } from "../types";
import { money, n, withRef } from "../utils/format";

/** The only page an agent sees: how much each customer has to pay. */
export default function AgentDues() {
  const [q, setQ] = useState("");
  const [items, setItems] = useState<AgentDue[] | null>(null);
  const [total, setTotal] = useState<Num>(0);
  const [onlyDue, setOnlyDue] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    const t = setTimeout(() => {
      api
        .get<{ items: AgentDue[]; total_due: Num }>("/agent/dues", { params: q ? { q } : {} })
        .then((r) => {
          setItems(r.data.items);
          setTotal(r.data.total_due);
          setError("");
        })
        .catch((err) => setError(errMsg(err)));
    }, 250);
    return () => clearTimeout(t);
  }, [q]);

  const shown = (items ?? []).filter((i) => !onlyDue || n(i.due) > 0);

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Customer Dues</h1>
          <div className="sub">Amount each customer has to pay, as of today</div>
        </div>
      </div>

      <div className="stats">
        <div className="stat warn">
          <div className="label">Total to collect</div>
          <div className="value">{money(total)}</div>
        </div>
        <div className="stat">
          <div className="label">Customers with dues</div>
          <div className="value">{(items ?? []).filter((i) => n(i.due) > 0).length}</div>
        </div>
      </div>

      <div className="toolbar">
        <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, phone or group" />
        <label className="check">
          <input type="checkbox" checked={onlyDue} onChange={(e) => setOnlyDue(e.target.checked)} />
          Only customers with dues
        </label>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>Customer</th>
              <th>Phone</th>
              <th>Group · Ticket</th>
              <th className="num">This month</th>
              <th className="num">Total to pay</th>
            </tr>
          </thead>
          <tbody>
            {items === null && (
              <tr>
                <td colSpan={5} className="empty">
                  Loading…
                </td>
              </tr>
            )}
            {items !== null && shown.length === 0 && (
              <tr>
                <td colSpan={5} className="empty">
                  No dues
                </td>
              </tr>
            )}
            {shown.map((i) => (
              <tr key={i.enrollment_id}>
                <td>
                  <b>{withRef(i.member_name, i.member_referred_by)}</b>
                </td>
                <td>
                  <a href={`tel:${i.member_phone}`}>{i.member_phone}</a>
                </td>
                <td>
                  {i.group_name} · #{i.ticket_no}
                </td>
                <td className="num">{n(i.current_month_balance) ? money(i.current_month_balance) : "—"}</td>
                <td className="num">
                  {n(i.due) > 0 ? <span className="due">{money(i.due)}</span> : <span className="paid">Nil</span>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
