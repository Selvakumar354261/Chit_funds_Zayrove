import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api } from "../api/client";
import type { CollectionsReport, DuesReport, Group } from "../types";
import { fmtDate, modeLabel, money, monthStart, n, today, withRef } from "../utils/format";

type Tab = "dues" | "collections";

export default function Reports() {
  const [tab, setTab] = useState<Tab>("dues");
  const [groups, setGroups] = useState<Group[]>([]);
  const [groupId, setGroupId] = useState<number | "">("");

  useEffect(() => {
    api.get<Group[]>("/groups").then((r) => setGroups(r.data));
  }, []);

  return (
    <>
      <div className="page-head">
        <h1>Reports</h1>
        <div className="actions no-print">
          <select value={groupId} onChange={(e) => setGroupId(e.target.value ? Number(e.target.value) : "")}>
            <option value="">All groups</option>
            {groups.map((g) => (
              <option key={g.id} value={g.id}>
                {g.name}
              </option>
            ))}
          </select>
          <button className="secondary" onClick={() => window.print()}>
            Print
          </button>
        </div>
      </div>

      <div className="tabs no-print">
        <button className={tab === "dues" ? "on" : ""} onClick={() => setTab("dues")}>
          Pending dues
        </button>
        <button className={tab === "collections" ? "on" : ""} onClick={() => setTab("collections")}>
          Collections
        </button>
      </div>

      {tab === "dues" ? <Dues groupId={groupId} /> : <Collections groupId={groupId} />}
    </>
  );
}

function Dues({ groupId }: { groupId: number | "" }) {
  const [r, setR] = useState<DuesReport | null>(null);

  useEffect(() => {
    api.get<DuesReport>("/reports/dues", { params: groupId ? { group_id: groupId } : {} }).then((x) => setR(x.data));
  }, [groupId]);

  if (!r) return <p className="sub">Loading…</p>;

  return (
    <>
      <div className="stats">
        <div className="stat warn">
          <div className="label">Total pending</div>
          <div className="value">{money(r.total_due)}</div>
        </div>
        <div className="stat">
          <div className="label">Tickets with dues</div>
          <div className="value">{r.items.length}</div>
        </div>
      </div>
      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>Member</th>
              <th>Phone</th>
              <th>Group / Ticket</th>
              <th className="num">Monthly</th>
              <th className="num">Expected</th>
              <th className="num">Paid</th>
              <th className="num">Due</th>
              <th className="num">Months due</th>
            </tr>
          </thead>
          <tbody>
            {r.items.length === 0 && (
              <tr>
                <td colSpan={8} className="empty">
                  No pending dues 🎉
                </td>
              </tr>
            )}
            {r.items.map((e) => (
              <tr key={e.id}>
                <td>
                  <Link to={`/members/${e.member_id}`}>{withRef(e.member_name, e.member_referred_by)}</Link>
                </td>
                <td>
                  <a href={`tel:${e.member_phone}`}>{e.member_phone}</a>
                </td>
                <td>
                  <Link to={`/groups/${e.group_id}`}>{e.group_name}</Link> #{e.ticket_no}
                </td>
                <td className="num">{money(e.monthly_amount)}</td>
                <td className="num">{money(e.expected)}</td>
                <td className="num">{money(e.total_paid)}</td>
                <td className="num due">{money(e.due)}</td>
                <td className="num">{(n(e.due) / n(e.monthly_amount)).toFixed(1)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function Collections({ groupId }: { groupId: number | "" }) {
  const [from, setFrom] = useState(monthStart());
  const [to, setTo] = useState(today());
  const [r, setR] = useState<CollectionsReport | null>(null);

  useEffect(() => {
    api
      .get<CollectionsReport>("/reports/collections", {
        params: { from_date: from, to_date: to, ...(groupId ? { group_id: groupId } : {}) },
      })
      .then((x) => setR(x.data));
  }, [from, to, groupId]);

  return (
    <>
      <div className="toolbar">
        <label className="field">
          From
          <input type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
        </label>
        <label className="field">
          To
          <input type="date" value={to} onChange={(e) => setTo(e.target.value)} />
        </label>
      </div>

      {!r ? (
        <p className="sub">Loading…</p>
      ) : (
        <>
          <div className="stats">
            <div className="stat good">
              <div className="label">Total collected</div>
              <div className="value">{money(r.total)}</div>
            </div>
            <div className="stat">
              <div className="label">Receipts</div>
              <div className="value">{r.count}</div>
            </div>
            {Object.entries(r.by_mode).map(([mode, amt]) => (
              <div className="stat" key={mode}>
                <div className="label">{modeLabel[mode] ?? mode}</div>
                <div className="value">{money(amt)}</div>
              </div>
            ))}
          </div>

          <div className="grid-2">
            <div className="card table-wrap">
              <h2>Day-wise</h2>
              <table>
                <tbody>
                  {Object.entries(r.by_day).map(([d, amt]) => (
                    <tr key={d}>
                      <td>{fmtDate(d)}</td>
                      <td className="num">{money(amt)}</td>
                    </tr>
                  ))}
                  {r.count === 0 && (
                    <tr>
                      <td className="empty">No collections</td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
            <div className="card table-wrap">
              <h2>Group-wise</h2>
              <table>
                <tbody>
                  {Object.entries(r.by_group).map(([g, amt]) => (
                    <tr key={g}>
                      <td>{g}</td>
                      <td className="num">{money(amt)}</td>
                    </tr>
                  ))}
                  {r.count === 0 && (
                    <tr>
                      <td className="empty">No collections</td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>

          <div className="card table-wrap">
            <h2>All receipts</h2>
            <table>
              <thead>
                <tr>
                  <th>Receipt</th>
                  <th>Date</th>
                  <th>Member</th>
                  <th>Group / Ticket</th>
                  <th>Month</th>
                  <th>Mode</th>
                  <th className="num">Amount</th>
                </tr>
              </thead>
              <tbody>
                {r.payments.map((p) => (
                  <tr key={p.id}>
                    <td>{p.receipt_no}</td>
                    <td>{fmtDate(p.paid_on)}</td>
                    <td>{withRef(p.member_name, p.member_referred_by)}</td>
                    <td>
                      {p.group_name} #{p.ticket_no}
                    </td>
                    <td>M{p.month_no}</td>
                    <td>{modeLabel[p.mode]}</td>
                    <td className="num">{money(p.amount)}</td>
                  </tr>
                ))}
              </tbody>
              {r.count > 0 && (
                <tfoot>
                  <tr>
                    <td colSpan={6}>Total</td>
                    <td className="num">{money(r.total)}</td>
                  </tr>
                </tfoot>
              )}
            </table>
          </div>
        </>
      )}
    </>
  );
}
