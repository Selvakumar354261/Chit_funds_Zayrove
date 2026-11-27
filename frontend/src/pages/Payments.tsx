import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api, errMsg } from "../api/client";
import PaymentForm from "../components/PaymentForm";
import type { Payment } from "../types";
import { fmtDate, modeLabel, money, monthStart, n, today, withRef } from "../utils/format";

export default function Payments() {
  const [from, setFrom] = useState(monthStart());
  const [to, setTo] = useState(today());
  const [list, setList] = useState<Payment[]>([]);
  const [error, setError] = useState("");

  const load = () =>
    api
      .get<Payment[]>("/payments", { params: { from_date: from, to_date: to } })
      .then((r) => setList(r.data));

  useEffect(() => {
    load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [from, to]);

  const del = async (p: Payment) => {
    if (!confirm(`Delete receipt ${p.receipt_no} (${money(p.amount)})?`)) return;
    try {
      await api.delete(`/payments/${p.id}`);
      load();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  const total = list.reduce((s, p) => s + n(p.amount), 0);

  return (
    <>
      <div className="page-head">
        <h1>Payments</h1>
      </div>

      <div className="card">
        <h2>Collect payment</h2>
        <PaymentForm onSaved={load} />
      </div>

      <div className="card">
        <div className="page-head" style={{ marginBottom: 10 }}>
          <h2 style={{ margin: 0 }}>Payment history</h2>
          <div className="toolbar" style={{ margin: 0 }}>
            <label className="field">
              From
              <input type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
            </label>
            <label className="field">
              To
              <input type="date" value={to} onChange={(e) => setTo(e.target.value)} />
            </label>
          </div>
        </div>
        {error && <div className="alert error">{error}</div>}
        <div className="table-wrap">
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
                <th></th>
              </tr>
            </thead>
            <tbody>
              {list.length === 0 && (
                <tr>
                  <td colSpan={8} className="empty">
                    No payments in this period
                  </td>
                </tr>
              )}
              {list.map((p) => (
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
                  <td>
                    <button className="small danger" onClick={() => del(p)}>
                      Delete
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
            {list.length > 0 && (
              <tfoot>
                <tr>
                  <td colSpan={6}>Total ({list.length})</td>
                  <td className="num">{money(total)}</td>
                  <td></td>
                </tr>
              </tfoot>
            )}
          </table>
        </div>
      </div>
    </>
  );
}
