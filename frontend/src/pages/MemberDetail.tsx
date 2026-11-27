import { useEffect, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { api, errMsg } from "../api/client";
import type { StatementTicket, Statement } from "../types";
import { MemberAvatar, openMemberFile } from "../components/MemberFiles";
import Icon from "../components/Icon";
import MemberModal from "../components/MemberModal";
import { fmtDate, idDocLabel, modeLabel, money, monthLabel, n, withRef } from "../utils/format";

export default function MemberDetail() {
  const { id } = useParams();
  const nav = useNavigate();
  const [s, setS] = useState<Statement | null>(null);
  const [editing, setEditing] = useState(false);
  const [error, setError] = useState("");

  const load = () => api.get<Statement>(`/reports/members/${id}/statement`).then((r) => setS(r.data));
  useEffect(() => {
    load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [id]);

  if (!s) return <p className="sub">Loading…</p>;
  const m = s.member;

  const del = async () => {
    if (!confirm(`Delete ${m.name}?`)) return;
    try {
      await api.delete(`/members/${m.id}`);
      nav("/members");
    } catch (err) {
      setError(errMsg(err));
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <Link to="/members" className="back-link">
            ← All members
          </Link>
          <h1 style={{ marginTop: 4 }}>Customer profile</h1>
        </div>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="card profile">
        <div className="profile-head">
          <MemberAvatar memberId={m.id} name={m.name} photo={m.photo_file} size="xl" />
          <div className="profile-id">
            <div className="profile-title">
              <h1>{withRef(m.name, m.referred_by)}</h1>
              {m.member_code && (
                <span className="profile-code" title="Customer ID">
                  <span className="profile-code-label">Customer ID</span>
                  {m.member_code}
                </span>
              )}
            </div>
            {m.name_ta && <div className="sub" style={{ marginTop: 2 }}>{m.name_ta}</div>}
            <div className="profile-meta">
              <a className="pchip" href={`tel:${m.phone}`}>
                <Icon name="phone" size={13} />
                {m.phone}
              </a>
              <span className="pchip">
                <Icon name="calendar" size={13} />
                Member since {fmtDate(m.created_at.slice(0, 10))}
              </span>
            </div>
          </div>
          <div className="actions no-print">
            <button className="secondary" onClick={() => window.print()}>
              Print statement
            </button>
            <button className="secondary" onClick={() => setEditing(true)}>
              Edit
            </button>
            <button className="danger" onClick={del}>
              Delete
            </button>
          </div>
        </div>

        <div className="profile-grid">
          <div className="profile-item">
            <span className="profile-icon">
              <Icon name="idcard" />
            </span>
            <div>
              <div className="label">ID document</div>
              <div className="value">
                {m.id_doc_type ? (
                  <>
                    <span>
                      {idDocLabel[m.id_doc_type]} · {m.id_doc_number}
                    </span>
                    {m.id_doc_file ? (
                      <button className="small secondary no-print" onClick={() => openMemberFile(m.id, "id_doc")}>
                        View copy
                      </button>
                    ) : (
                      <span className="pchip warn">No copy</span>
                    )}
                  </>
                ) : (
                  <span className="pchip warn">Missing</span>
                )}
              </div>
            </div>
          </div>
          <div className="profile-item">
            <span className="profile-icon">
              <Icon name="cheque" />
            </span>
            <div>
              <div className="label">Cheque leaf</div>
              <div className="value">
                {m.cheque_leaf ? (
                  <span className="pchip ok">Collected{m.cheque_no ? ` · #${m.cheque_no}` : ""}</span>
                ) : (
                  <span className="pchip">Not collected</span>
                )}
              </div>
            </div>
          </div>
          <div className="profile-item">
            <span className="profile-icon">
              <Icon name="pin" />
            </span>
            <div>
              <div className="label">Address</div>
              <div className="value plain">{m.address || "—"}</div>
            </div>
          </div>
        </div>
      </div>

      <div className="stats">
        <div className="stat">
          <div className="label">Tickets</div>
          <div className="value">{m.tickets}</div>
        </div>
        <div className="stat good">
          <div className="label">Total paid</div>
          <div className="value">{money(s.total_paid)}</div>
        </div>
        <div className="stat warn">
          <div className="label">Total due</div>
          <div className="value">{money(s.total_due)}</div>
        </div>
      </div>

      {s.tickets.length === 0 && <div className="card empty">Not part of any chit group yet.</div>}

      {s.tickets.map((t) => (
        <div className="card" key={t.id}>
          <div className="ticket-head">
            <div className="ticket-title">
              <Link to={`/groups/${t.group_id}`}>{t.group_name}</Link>
              <span className="ticket-no">Ticket #{t.ticket_no}</span>
              {!t.auction_month && <span className="pchip">Chit not taken yet</span>}
            </div>
            {n(t.due) > 0 ? (
              <span className="status-pill due">Due {money(t.due)}</span>
            ) : (
              <span className="status-pill ok">No dues</span>
            )}
          </div>

          <div className="ticket-kpis">
            <div>
              <span>Running month</span>
              <b>
                M{t.months_elapsed}
                {t.duration_months ? <small> of {t.duration_months}</small> : null}
              </b>
            </div>
            <div>
              <span>Total to pay so far</span>
              <b>{money(t.expected)}</b>
            </div>
            <div>
              <span>Total paid</span>
              <b className="paid">{money(t.total_paid)}</b>
            </div>
            <div>
              <span>{n(t.advance) > 0 ? "Paid extra (advance)" : "Balance to pay"}</span>
              <b className={n(t.due) > 0 ? "due" : "paid"}>{money(n(t.advance) > 0 ? t.advance : t.due)}</b>
            </div>
          </div>

          {t.auction_month ? <AuctionBreakdown t={t} name={m.name} /> : null}

          {t.month_rows && t.month_rows.length > 0 && <MonthTable t={t} />}

          <div className="ticket-section">Payments (receipts)</div>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Receipt</th>
                  <th>Date</th>
                  <th>Month</th>
                  <th>Mode</th>
                  <th>Note</th>
                  <th className="num">Amount</th>
                </tr>
              </thead>
              <tbody>
                {t.payments.length === 0 && (
                  <tr>
                    <td colSpan={6} className="empty">
                      No payments
                    </td>
                  </tr>
                )}
                {t.payments.map((p) => (
                  <tr key={p.id} className={p.mode === "auction" ? "row-auction" : undefined}>
                    <td>
                      <Link to={`/receipt/${p.id}`}>{p.receipt_no}</Link>
                    </td>
                    <td>{fmtDate(p.paid_on)}</td>
                    <td>M{p.month_no}</td>
                    <td>{modeLabel[p.mode]}</td>
                    <td>{p.note || ""}</td>
                    <td className="num">{money(p.amount)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      ))}

      {editing && (
        <MemberModal
          member={m}
          onClose={() => setEditing(false)}
          onSaved={() => {
            setEditing(false);
            load();
          }}
        />
      )}
    </>
  );
}

/** How the winner's auction was settled, as plain numbered steps. */
function AuctionBreakdown({ t, name }: { t: StatementTicket; name: string }) {
  const m = t.auction_month!;
  const amount = n(t.auction_amount);
  const comm = n(t.auction_commission);
  const inst = n(t.auction_installment);
  const total = amount + comm;
  const members = inst ? Math.round(total / inst) : 0;
  const paidBefore = n(t.auction_paid_before);
  const cut = n(t.auction_deduction);
  const payout = n(t.auction_payout);
  return (
    <div className="auction-panel">
      <div className="auction-panel-head">
        <div>
          <b>
            {name} took the chit in month {m} for {money(amount)}
          </b>
          <div className="sub">
            Auction on {t.auction_date ? fmtDate(t.auction_date) : "—"} · {name} received <b>{money(payout)}</b>
          </div>
        </div>
      </div>
      <ol className="steps">
        <li>
          <div className="step-text">
            <b>Auction</b>
            <span>
              {name} took the chit for {money(amount)}.
            </span>
          </div>
          <div className="step-amount">{money(amount)}</div>
        </li>
        <li>
          <div className="step-text">
            <b>Month {m} installment for everyone</b>
            <span>
              {money(amount)} + {money(comm)} commission = {money(total)}, divided by {members} members.
            </span>
          </div>
          <div className="step-amount ok">{money(inst)} each</div>
        </li>
        <li>
          <div className="step-text">
            <b>{name}'s own month {m} installment</b>
            <span>
              {name} also has to pay {money(inst)} for month {m}.{" "}
              {paidBefore > 0 ? (
                <>
                  Already paid {money(paidBefore)}, so the balance {money(cut)} was cut from the chit money.
                </>
              ) : (
                <>Nothing was paid before, so the full {money(cut)} was cut from the chit money.</>
              )}
            </span>
          </div>
          <div className="step-amount minus">− {money(cut)}</div>
        </li>
        <li className="final">
          <div className="step-text">
            <b>Money given to {name}</b>
            <span>
              {money(amount)} − {money(cut)}
            </span>
          </div>
          <div className="step-amount big">{money(payout)}</div>
        </li>
      </ol>
    </div>
  );
}

/** Month by month: what had to be paid, what was paid, what is left. */
function MonthTable({ t }: { t: StatementTicket }) {
  const rows = t.month_rows ?? [];
  return (
    <>
      <div className="ticket-section">Month by month</div>
      <div className="table-wrap month-table">
        <table>
          <thead>
            <tr>
              <th>Month</th>
              <th className="num">To pay</th>
              <th className="num">Paid</th>
              <th className="num">Balance</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => {
              const amt = n(r.amount);
              const paid = n(r.paid);
              const extra = paid - amt;
              const future = r.month_no > t.months_elapsed;
              const status = future
                ? { cls: "adv", text: paid > 0 ? "Paid in advance" : "Not started" }
                : extra > 0
                  ? { cls: "ok", text: `Paid · ${money(extra)} extra` }
                  : n(r.balance) <= 0
                    ? { cls: "ok", text: "Paid" }
                    : paid > 0
                      ? { cls: "warn", text: "Part paid" }
                      : { cls: "due", text: "Not paid" };
              return (
                <tr key={r.month_no} className={r.won_here ? "row-auction" : undefined}>
                  <td>
                    <b>M{r.month_no}</b>{" "}
                    {t.group_start_date && <span className="hint">{monthLabel(t.group_start_date, r.month_no)}</span>}
                    {r.won_here ? (
                      <span className="won-tag" style={{ marginLeft: 8 }}>TOOK CHIT</span>
                    ) : r.is_auction_month ? (
                      <span className="hint" style={{ marginLeft: 8 }}>
                        (auction month)
                      </span>
                    ) : null}
                  </td>
                  <td className="num">{money(amt)}</td>
                  <td className="num">{money(paid)}</td>
                  <td className={`num ${n(r.balance) > 0 && !future ? "due" : ""}`}>
                    {n(r.balance) > 0 ? (
                      future ? (
                        <span className="hint">{money(r.balance)} later</span>
                      ) : (
                        money(r.balance)
                      )
                    ) : (
                      "—"
                    )}
                  </td>
                  <td>
                    <span className={`pchip ${status.cls}`}>
                      {status.text}
                    </span>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </>
  );
}
