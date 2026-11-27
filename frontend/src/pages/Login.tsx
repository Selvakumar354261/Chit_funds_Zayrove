import { useState, type FormEvent } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import { ROLE_KEY, errMsg } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { PRODUCT_NAME, VENDOR_NAME } from "../brand";
import ThemeToggle from "../components/ThemeToggle";

export default function Login() {
  const { login, isAuthed, role } = useAuth();
  const nav = useNavigate();
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  if (isAuthed) return <Navigate to={role === "superadmin" ? "/super" : "/"} replace />;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await login(username, password);
      nav(localStorage.getItem(ROLE_KEY) === "superadmin" ? "/super" : "/");
    } catch (err) {
      setError(errMsg(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="login-page">
      <ThemeToggle floating />
      <div className="login-card">
        <img className="login-logo" src="/logo.png" alt="" />
        <h1>{PRODUCT_NAME}</h1>
        <div className="sub">Welcome back! Please sign in to continue.</div>
        <form onSubmit={submit}>
          {error && <div className="alert error">{error}</div>}
          <label className="field">
            Username
            <input value={username} onChange={(e) => setUsername(e.target.value)} autoFocus required />
          </label>
          <label className="field">
            Password
            <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required />
          </label>
          <button type="submit" disabled={busy}>
            {busy ? "Signing in…" : "Login"}
          </button>
        </form>
        <div className="powered-by">
          Powered by <b>{VENDOR_NAME}</b>
        </div>
      </div>
    </div>
  );
}
