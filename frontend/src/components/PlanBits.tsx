import type { Plan, SubStatus, Subscription, Usage } from "../types";
import { fmtDate, money } from "../utils/format";

export const statusLabel: Record<SubStatus, string> = {
  trial: "Free trial",
  active: "Active",
  grace: "Payment due",
  expired: "Expired",
  suspended: "Suspended",
};

export function StatusBadge({ status }: { status: SubStatus }) {
  return <span className={`badge ${status}`}>{statusLabel[status]}</span>;
}

/** "Ends 12 Dec 2026 · 14 days left" / "Ended 3 days ago" */
export function validityText(s: Subscription) {
  if (s.days_left >= 0) return `Till ${fmtDate(s.valid_until)} · ${s.days_left} ${s.days_left === 1 ? "day" : "days"} left`;
  const ago = -s.days_left;
  return `Ended ${fmtDate(s.valid_until)} · ${ago} ${ago === 1 ? "day" : "days"} ago`;
}

export const limitText = (v: number | null) => (v == null ? "Unlimited" : String(v));

export function planPrice(p: Plan) {
  return `${money(p.price_monthly)}/month · ${money(p.price_yearly)}/year`;
}

const rows: { key: keyof Usage; label: string; limit: keyof Plan }[] = [
  { key: "groups", label: "Active groups", limit: "max_groups" },
  { key: "members", label: "Members", limit: "max_members" },
  { key: "agents", label: "Agent logins", limit: "max_agents" },
];

export function UsageBars({ usage, plan }: { usage: Usage; plan: Plan | null }) {
  return (
    <div>
      {rows.map((r) => {
        const limit = plan ? (plan[r.limit] as number | null) : null;
        const used = usage[r.key];
        const pct = limit ? Math.min(100, (used / limit) * 100) : used ? 8 : 0;
        return (
          <div className="usage-row" key={r.key}>
            <span className="sub">{r.label}</span>
            <div className="bar-track">
              <div className={`bar-fill ${limit && used >= limit ? "full" : ""}`} style={{ width: `${pct}%` }} />
            </div>
            <b>
              {used} / {limit == null ? "∞" : limit}
            </b>
          </div>
        );
      })}
    </div>
  );
}
