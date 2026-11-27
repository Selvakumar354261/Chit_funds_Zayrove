import { useEffect, useState } from "react";
import { useParams } from "react-router-dom";
import { api } from "../api/client";
import type { CompanyProfile, Payment } from "../types";
import { fmtDate, modeLabel, money, withRef } from "../utils/format";


export default function Receipt() {
  const { id } = useParams();
  // one collection may be split over several months (rows sharing a batch_no)
  const [all, setAll] = useState<Payment[] | null>(null);
  // business name / address come from the company's own settings (Company & Plan page)
  const [company, setCompany] = useState<CompanyProfile | null>(null);

  useEffect(() => {
    api.get<CompanyProfile>("/company").then((r) => setCompany(r.data));
    api.get<Payment>(`/payments/${id}`).then(async (r) => {
      if (!r.data.batch_no) return setAll([r.data]);
      setAll((await api.get<Payment[]>(`/payments/batch/${r.data.batch_no}`)).data);
    });
  }, [id]);

  if (!all || !company) return <p className="sub">Loading…</p>;
  const p = all[0];
  const total = all.reduce((s, x) => s + Number(x.amount), 0);

  return (
    <>
      <div className="actions no-print" style={{ justifyContent: "center", marginTop: 12 }}>
        <button onClick={() => window.print()}>Print</button>
        <button className="secondary" onClick={() => window.history.back()}>
          Back
        </button>
      </div>
      <div className="receipt">
        <img className="receipt-logo" src="/logo.png" alt="" />
        <h2>{company.name}</h2>
        {company.address && <div className="center">{company.address}</div>}
        {company.phone && <div className="center">Ph: {company.phone}</div>}
        <div className="center" style={{ marginTop: 10, fontWeight: 600 }}>
          PAYMENT RECEIPT
        </div>
        <hr />
        <table>
          <tbody>
            <tr>
              <td>Receipt No</td>
              <td className="num">
                <b>{p.batch_no ?? p.receipt_no}</b>
              </td>
            </tr>
            <tr>
              <td>Date</td>
              <td className="num">{fmtDate(p.paid_on)}</td>
            </tr>
            <tr>
              <td>Member</td>
              <td className="num">{withRef(p.member_name, p.member_referred_by)}</td>
            </tr>
            <tr>
              <td>Phone</td>
              <td className="num">{p.member_phone}</td>
            </tr>
            <tr>
              <td>Group</td>
              <td className="num">{p.group_name}</td>
            </tr>
            <tr>
              <td>Ticket No</td>
              <td className="num">#{p.ticket_no}</td>
            </tr>
            {all.map((x) => (
              <tr key={x.id}>
                <td>Installment</td>
                <td className="num">
                  Month {x.month_no}
                  {all.length > 1 && <> · {money(x.amount)}</>}
                </td>
              </tr>
            ))}
            <tr>
              <td>Mode</td>
              <td className="num">{modeLabel[p.mode]}</td>
            </tr>
            {p.note && (
              <tr>
                <td>Note</td>
                <td className="num">{p.note}</td>
              </tr>
            )}
          </tbody>
        </table>
        <div className="amount">{money(total)}</div>
        <hr />
        <div style={{ display: "flex", justifyContent: "space-between", marginTop: 40 }}>
          <span className="sub">Member signature</span>
          <span className="sub">Authorised signature</span>
        </div>
      </div>
    </>
  );
}
