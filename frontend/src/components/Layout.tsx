import { NavLink, Navigate, Outlet, useLocation } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { VENDOR_NAME } from "../brand";
import Icon from "./Icon";
import SubscriptionBanner from "./SubscriptionBanner";
import ThemeToggle from "./ThemeToggle";

// hidden: kept out of the menu for now; set to false to bring a section back
const links = [
  { to: "/", label: "Dashboard", icon: "dashboard", end: true },
  { to: "/groups", label: "Chit Groups", icon: "groups", hidden: false },
  { to: "/members", label: "Members", icon: "members" },
  { to: "/payments", label: "Payments", icon: "payments", hidden: false },
  { to: "/reports", label: "Reports", icon: "reports", hidden: false },
  { to: "/balance", label: "My Balance", icon: "wallet" },
  { to: "/users", label: "Logins", icon: "members" },
  { to: "/company", label: "Company & Plan", icon: "idcard" },
];

// agents only see who has to pay how much
const agentLinks = [{ to: "/agent", label: "Customer Dues", icon: "payments", end: true, hidden: false }];

export const isSectionVisible = (to: string) => links.some((l) => l.to === to && !l.hidden);

export default function Layout() {
  const { isAuthed, username, role, logout, companyName } = useAuth();
  const { pathname } = useLocation();
  if (!isAuthed) return <Navigate to="/login" replace />;
  if (!role) return <p className="sub" style={{ padding: 24 }}>Loading…</p>;
  if (role === "superadmin") return <Navigate to="/super" replace />;
  const isAgent = role === "agent";
  if (isAgent && pathname !== "/agent") return <Navigate to="/agent" replace />;
  if (!isAgent && pathname === "/agent") return <Navigate to="/" replace />;
  const menu = isAgent ? agentLinks : links;

  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="brand">
          <img className="brand-logo" src="/logo.png" alt="" />
          <span>
            {companyName ?? "…"}
            <small>Chits</small>
          </span>
        </div>
        <div className="nav-title">MENU</div>
        <nav className="nav">
          {menu.filter((l) => !l.hidden).map((l) => (
            <NavLink key={l.to} to={l.to} end={l.end}>
              <Icon name={l.icon} />
              {l.label}
            </NavLink>
          ))}
        </nav>
        <div className="sidebar-foot">
          <div className="user">
            <span className="avatar">{username?.charAt(0).toUpperCase()}</span>
            <div>
              <div className="user-name">{username}</div>
              <div className="user-role">{isAgent ? "Agent" : "Administrator"}</div>
            </div>
          </div>
          <div className="powered-by">
            Powered by <b>{VENDOR_NAME}</b>
          </div>
        </div>
      </aside>
      <main className="main">
        <div className="topbar">
          <ThemeToggle />
          <button type="button" className="icon-btn logout-btn" onClick={logout} title="Logout" aria-label="Logout">
            <Icon name="logout" size={18} />
          </button>
        </div>
        <SubscriptionBanner />
        <Outlet />
      </main>
    </div>
  );
}
