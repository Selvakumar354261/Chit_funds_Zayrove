import { Link } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { fmtDate } from "../utils/format";
import Icon from "./Icon";

const TRIAL_WARN_DAYS = 7;

/** Top-of-page notice about the company's plan: trial ending, payment due, read-only. */
export default function SubscriptionBanner() {
  const { subscription: s, isAdmin, impersonating, backToSuper, companyName } = useAuth();

  return (
    <>
      {impersonating && (
        <div className="alert info sub-banner">
          <span>
            <Icon name="idcard" size={16} />
            Super admin view of <b>{companyName}</b>. Changes you make here are real.
          </span>
          <button className="small secondary" onClick={backToSuper}>
            Back to Super Admin
          </button>
        </div>
      )}
      {s && <PlanNotice s={s} isAdmin={isAdmin} />}
    </>
  );
}

function PlanNotice({ s, isAdmin }: { s: NonNullable<ReturnType<typeof useAuth>["subscription"]>; isAdmin: boolean }) {
  const planLink = isAdmin && (
    <Link to="/company" className="small">
      View plan →
    </Link>
  );
  const renew = "Please pay the renewal to continue.";

  if (s.status === "expired")
    return (
      <div className="alert error sub-banner">
        <span>
          <Icon name="alert" size={16} />
          <b>Subscription expired on {fmtDate(s.valid_until)}.</b> You can view your data, but adding or changing
          anything is locked. {renew}
        </span>
        {planLink}
      </div>
    );
  if (s.status === "grace") {
    const left = s.grace_days + s.days_left; // days_left is negative here
    return (
      <div className="alert warn sub-banner">
        <span>
          <Icon name="alert" size={16} />
          <b>Your plan ended on {fmtDate(s.valid_until)}.</b> The app will become read-only in {left}{" "}
          {left === 1 ? "day" : "days"}. {renew}
        </span>
        {planLink}
      </div>
    );
  }
  if (s.days_left <= TRIAL_WARN_DAYS && (s.status === "trial" || s.status === "active"))
    return (
      <div className={`alert ${s.status === "trial" ? "info" : "warn"} sub-banner`}>
        <span>
          <Icon name="calendar" size={16} />
          {s.status === "trial" ? "Free trial" : "Your plan"} ends{" "}
          {s.days_left === 0 ? "today" : `in ${s.days_left} ${s.days_left === 1 ? "day" : "days"}`} (
          {fmtDate(s.valid_until)}).
        </span>
        {planLink}
      </div>
    );
  return null;
}
