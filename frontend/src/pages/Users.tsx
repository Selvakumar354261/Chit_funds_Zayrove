import { useEffect, useState, type FormEvent } from "react";
import { api, errMsg } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import Modal from "../components/Modal";
import type { AppUser, Role } from "../types";

const roleLabel: Record<Role, string> = { superadmin: "Super admin", admin: "Admin", agent: "Agent" };

/** Admin page to manage logins: admins see everything, agents see only customer dues. */
export default function Users() {
  const { username: me } = useAuth();
  const [users, setUsers] = useState<AppUser[]>([]);
  const [editing, setEditing] = useState<AppUser | "new" | null>(null);
  const [error, setError] = useState("");

  const load = () => api.get<AppUser[]>("/users").then((r) => setUsers(r.data));
  useEffect(() => {
    load();
  }, []);

  const del = async (u: AppUser) => {
    if (!confirm(`Delete login "${u.username}"?`)) return;
    try {
      await api.delete(`/users/${u.id}`);
      load();
    } catch (err) {
      setError(errMsg(err));
    }
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Logins</h1>
          <div className="sub">Admins see everything · Agents see only how much each customer has to pay</div>
        </div>
        <button onClick={() => setEditing("new")}>+ New login</button>
      </div>

      {error && <div className="alert error">{error}</div>}

      <div className="card table-wrap">
        <table>
          <thead>
            <tr>
              <th>Username</th>
              <th>Role</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {users.map((u) => (
              <tr key={u.id}>
                <td>
                  <b>{u.username}</b> {u.username === me && <span className="hint">(you)</span>}
                </td>
                <td>
                  <span className={`badge ${u.role === "admin" ? "active" : "closed"}`}>{roleLabel[u.role]}</span>
                </td>
                <td className="actions">
                  <button className="small secondary" onClick={() => setEditing(u)}>
                    Edit
                  </button>
                  {u.username !== me && (
                    <button className="small danger" onClick={() => del(u)}>
                      Delete
                    </button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {editing && (
        <UserModal
          user={editing === "new" ? null : editing}
          onClose={() => setEditing(null)}
          onSaved={() => {
            setEditing(null);
            load();
          }}
        />
      )}
    </>
  );
}

function UserModal({ user, onClose, onSaved }: { user: AppUser | null; onClose: () => void; onSaved: () => void }) {
  const [username, setUsername] = useState(user?.username ?? "");
  const [password, setPassword] = useState("");
  const [role, setRole] = useState<Role>(user?.role ?? "agent");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      if (user) await api.put(`/users/${user.id}`, { role, password: password || null });
      else await api.post("/users", { username, password, role });
      onSaved();
    } catch (err) {
      setError(errMsg(err));
      setBusy(false);
    }
  };

  return (
    <Modal title={user ? `Edit login · ${user.username}` : "New login"} onClose={onClose}>
      <form onSubmit={submit}>
        {error && <div className="alert error">{error}</div>}
        <div className="form-grid">
          <label className="field">
            Username
            <input
              value={username}
              onChange={(e) => setUsername(e.target.value.trim())}
              disabled={!!user}
              required
              autoFocus={!user}
            />
          </label>
          <label className="field">
            Role
            <select value={role} onChange={(e) => setRole(e.target.value as Role)}>
              <option value="agent">Agent — customer dues only</option>
              <option value="admin">Admin — full access</option>
            </select>
          </label>
        </div>
        <label className="field" style={{ marginTop: 12 }}>
          <span>
            {user ? "New password" : "Password"}{" "}
            <span className="hint">{user ? "leave empty to keep the current one" : "min 6 characters"}</span>
          </span>
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            minLength={6}
            required={!user}
            autoComplete="new-password"
          />
        </label>
        <div className="actions" style={{ marginTop: 18 }}>
          <button type="submit" disabled={busy}>
            {busy ? "Saving…" : "Save"}
          </button>
          <button type="button" className="secondary" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Modal>
  );
}
