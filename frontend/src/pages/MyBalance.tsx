import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api, errMsg } from "../api/client";
import FundEntryModal from "../components/FundEntryModal";
import type { FundHistory, FundSummary } from "../types";
import { fmtDate, money, n } from "../utils/format";

const kindLabel: Record<FundHistory["kind"], string> = {
  add: "Added",
  withdraw: "Taken out",
  commission: "Commission",
  own_installment: "My installment",
};

/** My Balance: money I added + auction commission − my own installments. */
export default function MyBalance() {
  const [f, setF] = useState<FundSummary | null>(null);
  const [modal, setModal] = useState<"add" | "withdraw" | null>(null);
  const [error, setError] = useState("");

  const load = () => api.get<FundSummary>("/fund").then((r) => setF(r.data));
  useEffect(() => {
    load();
  }, []);

  if (!f) return <p className="sub">Loading…</p>;

  const del = async (h: FundHistory) => {
    if (!confirm(`Delete this entry of ${money(Math.abs(n(h.amount)))}?`)) return;
    try {
      await api.delete(`/fund/entries/${h.id}`);
      load();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>My Balance</h1>
          <div className="sub">Money I added + commission earned − my own installments</div>
        </div>
        <div className="actions">
          <button onClick={() => setModal("add")}>+ Add money</button>
          <button className="secondary" onClick={() => setModal("withdraw")}>
            − Take out
          </button>
        </div>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="card balance-hero">
        <div>
          <div className="label">Current balance</div>
          <div className={`bal ${n(f.balance) < 0 ? "due" : ""}`}>{money(f.balance)}</div>
        </div>
        <div className="bal-sum">
          <div>
            <span>Money added</span>
            <b className="paid">+ {money(f.added)}</b>
          </div>
          <div>
            <span>Commission earned</span>
            <b className="paid">+ {money(f.commission)}</b>
            {n(f.commission_pending) > 0 && (
              <small className="hint">{money(f.commission_pending)} more as members pay in full</small>
            )}
          </div>
          <div>
            <span>My installments paid</span>
            <b className="due">− {money(f.own_paid)}</b>
          </div>
          <div>
            <span>Money taken out</span>
            <b className="due">− {money(f.withdrawn)}</b>
          </div>
          <div className="bal-total">
            <span>Balance</span>
            <b>{money(f.balance)}</b>
          </div>
        </div>
      </div>

      {!f.self_member && (
        <div className="alert" style={{ marginBottom: 18 }}>
          To take your own group installments out of this balance, open your customer record (or add yourself as a
          customer) and tick <b>This is me (admin)</b>.
        </div>
      )}
      {f.self_member && (
        <p className="sub" style={{ marginTop: -6, marginBottom: 14 }}>
          Your customer record:{" "}
          <Link to={`/members/${f.self_member.id}`}>
            {f.self_member.name} ({f.self_member.member_code})
          </Link>{" "}
          — installments paid on its tickets are taken from this balance.
        </p>
      )}

      <div className="card">
        <h2 style={{ marginTop: 0 }}>History</h2>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Type</th>
                <th>Details</th>
                <th className="num">Amount</th>
                <th></th>
              </tr>
            </thead>
            <tbody>
              {f.history.length === 0 && (
                <tr>
                  <td colSpan={5} className="empty">
                    Nothing yet. Add your opening balance with “+ Add money”.
                  </td>
                </tr>
              )}
              {f.history.map((h) => (
                <tr key={`${h.kind}-${h.id}`}>
                  <td>{fmtDate(h.date)}</td>
                  <td>
                    <span className={`pchip ${n(h.amount) >= 0 ? "ok" : "due"}`}>{kindLabel[h.kind]}</span>
                  </td>
                  <td style={{ whiteSpace: "normal" }}>
                    <b>{h.title}</b>
                    {h.detail && <div className="hint">{h.detail}</div>}
                  </td>
                  <td className={`num ${n(h.amount) >= 0 ? "paid" : "due"}`}>
                    <b>
                      {n(h.amount) >= 0 ? "+ " : "− "}
                      {money(Math.abs(n(h.amount)))}
                    </b>
                  </td>
                  <td>
                    {(h.kind === "add" || h.kind === "withdraw") && (
                      <button className="small secondary" onClick={() => del(h)}>
                        Delete
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {modal && (
        <FundEntryModal
          kind={modal}
          onClose={() => setModal(null)}
          onSaved={() => {
            setModal(null);
            load();
          }}
        />
      )}
    </>
  );
}
