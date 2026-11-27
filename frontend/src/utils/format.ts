import type { Num } from "../types";

const inr = new Intl.NumberFormat("en-IN", {
  style: "currency",
  currency: "INR",
  maximumFractionDigits: 2,
  minimumFractionDigits: 0,
});

export const money = (v: Num | null | undefined) => inr.format(Number(v ?? 0));

export const n = (v: Num | null | undefined) => Number(v ?? 0);

export const fmtDate = (iso: string) =>
  new Date(iso + (iso.length === 10 ? "T00:00:00" : "")).toLocaleDateString("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
  });

export const today = () => {
  const d = new Date();
  const off = d.getTimezoneOffset() * 60000;
  return new Date(d.getTime() - off).toISOString().slice(0, 10);
};

export const monthStart = () => today().slice(0, 8) + "01";

/** Label for chit month N given start date, e.g. "M3 · Oct 26" */
export const monthLabel = (startIso: string, monthNo: number) => {
  const d = new Date(startIso + "T00:00:00");
  d.setMonth(d.getMonth() + monthNo - 1);
  return d.toLocaleDateString("en-IN", { month: "short", year: "2-digit" });
};

export const idDocLabel: Record<string, string> = {
  aadhaar: "Aadhaar",
  pan: "PAN",
  voter_id: "Voter ID",
  driving_licence: "Driving licence",
  passport: "Passport",
  ration_card: "Ration card",
};

export const modeLabel: Record<string, string> = {
  cash: "Cash",
  upi: "UPI",
  bank: "Bank",
  cheque: "Cheque",
  auction: "Auction adjust",
};

/** Installment for month m of a group (lower in an auctioned month). */
export const monthAmount = (g: { monthly_amount: Num; month_amounts?: Record<string, Num> }, m: number) =>
  Number(g.month_amounts?.[String(m)] ?? g.monthly_amount);

/** Customer name with the referrer in brackets, e.g. "Ravi (Kumar)" */
export const withRef = (name: string, referredBy?: string | null) =>
  referredBy?.trim() ? `${name} (${referredBy.trim()})` : name;
