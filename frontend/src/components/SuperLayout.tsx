import { NavLink, Navigate, Outlet } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { PRODUCT_NAME, VENDOR_NAME } from "../brand";
import Icon from "./Icon";
import ThemeToggle from "./ThemeToggle";

const links = [
  { to: "/super", label: "Dashboard", icon: "dashboard", end: true },
  { to: "/super/companies", label: "Companies", icon: "groups" },
  { to: "/super/plans", label: "Plans", icon: "wallet" },
];

/** Shell for the super admin (the software owner): companies, plans, subscription money. */
export default function SuperLayout() {
  const { isAuthed, username, role, logout } = useAuth();
  if (!isAuthed) return <Navigate to="/login" replace />;
  if (!role) return <p className="sub" style={{ padding: 24 }}>Loading…</p>;
  if (role !== "superadmin") return <Navigate to="/" replace />;

  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="brand">
          <img className="brand-logo" src="/logo.png" alt="" />
          <span>
            {PRODUCT_NAME}
            <small className="super-tag">SUPER ADMIN</small>
          </span>
        </div>
        <div className="nav-title">MENU</div>
        <nav className="nav">
          {links.map((l) => (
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
              <div className="user-role">Super Admin</div>
            </div>
          </div>
          <div className="powered-by">
            <b>{VENDOR_NAME}</b>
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
        <Outlet />
      </main>
    </div>
  );
}
