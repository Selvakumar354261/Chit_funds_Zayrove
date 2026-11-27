import { useState, type FormEvent } from "react";
import { api, errMsg } from "../api/client";
import { today } from "../utils/format";
import Modal from "./Modal";

/** Add money to (or take money out of) My Balance by hand. */
export default function FundEntryModal({
  kind,
  onClose,
  onSaved,
}: {
  kind: "add" | "withdraw";
  onClose: () => void;
  onSaved: () => void;
}) {
  const [amount, setAmount] = useState("");
  const [date, setDate] = useState(today());
  const [note, setNote] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await api.post("/fund/entries", { kind, amount: Number(amount), entry_date: date, note: note || null });
      onSaved();
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={kind === "add" ? "Add money to My Balance" : "Take money out of My Balance"} onClose={onClose}>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid cols-2-1">
          <label className="field">
            Amount (₹)
            <input type="number" min="1" step="0.01" value={amount} onChange={(e) => setAmount(e.target.value)} required autoFocus />
          </label>
          <label className="field">
            Date
            <input type="date" value={date} max={today()} onChange={(e) => setDate(e.target.value)} required />
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          <span>
            Note <span className="hint">optional</span>
          </span>
          <input
            value={note}
            onChange={(e) => setNote(e.target.value)}
            placeholder={kind === "add" ? "e.g. Opening balance, cash in hand" : "e.g. Paid rent, bank deposit"}
          />
        </label>
        <div className="actions" style={{ marginTop: 18 }}>
          <button type="submit" disabled={busy} className={kind === "withdraw" ? "danger" : undefined}>
            {busy ? "Saving…" : kind === "add" ? "Add money" : "Take out"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}
