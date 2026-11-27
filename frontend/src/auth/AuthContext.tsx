import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from "react";
import { api, ROLE_KEY, SUPER_KEY, TOKEN_KEY, USER_KEY } from "../api/client";
import type { Role, Subscription } from "../types";

interface LoginOut {
  access_token: string;
  username: string;
  role: Role;
  company_name?: string | null;
}

interface AuthState {
  username: string | null;
  role: Role | null;
  isAuthed: boolean;
  isAdmin: boolean;
  isSuper: boolean;
  companyName: string | null;
  subscription: Subscription | null;
  /** a super admin is looking at a company through "Login as" */
  impersonating: boolean;
  login: (username: string, password: string) => Promise<void>;
  logout: () => void;
  refresh: () => Promise<void>;
  loginAs: (companyId: number) => Promise<void>;
  backToSuper: () => void;
}

const AuthContext = createContext<AuthState | null>(null);

const save = (d: LoginOut) => {
  localStorage.setItem(TOKEN_KEY, d.access_token);
  localStorage.setItem(USER_KEY, d.username);
  localStorage.setItem(ROLE_KEY, d.role);
};

export function AuthProvider({ children }: { children: ReactNode }) {
  const [username, setUsername] = useState<string | null>(() =>
    localStorage.getItem(TOKEN_KEY) ? localStorage.getItem(USER_KEY) : null,
  );
  const [role, setRole] = useState<Role | null>(() => localStorage.getItem(ROLE_KEY) as Role | null);
  const [companyName, setCompanyName] = useState<string | null>(null);
  const [subscription, setSubscription] = useState<Subscription | null>(null);

  const refresh = useCallback(async () => {
    const { data } = await api.get<{ role: Role; company_name: string | null; subscription: Subscription | null }>(
      "/auth/me",
    );
    localStorage.setItem(ROLE_KEY, data.role);
    setRole(data.role);
    setCompanyName(data.company_name);
    setSubscription(data.subscription);
  }, []);

  // role, company and plan status always come fresh from the server
  useEffect(() => {
    if (username) refresh().catch(() => {});
  }, [username, refresh]);

  const login = async (u: string, p: string) => {
    const { data } = await api.post<LoginOut>("/auth/login", { username: u, password: p });
    localStorage.removeItem(SUPER_KEY);
    save(data);
    setUsername(data.username);
    setRole(data.role);
  };

  const logout = () => {
    for (const k of [TOKEN_KEY, USER_KEY, ROLE_KEY, SUPER_KEY]) localStorage.removeItem(k);
    setUsername(null);
    setRole(null);
    setCompanyName(null);
    setSubscription(null);
  };

  const loginAs = async (companyId: number) => {
    const { data } = await api.post<LoginOut>(`/super/companies/${companyId}/login-as`);
    localStorage.setItem(
      SUPER_KEY,
      JSON.stringify({ access_token: localStorage.getItem(TOKEN_KEY), username, role }),
    );
    save(data);
    window.location.href = "/"; // fresh start so no super admin screens stay cached
  };

  const backToSuper = () => {
    const raw = localStorage.getItem(SUPER_KEY);
    localStorage.removeItem(SUPER_KEY);
    if (raw) save(JSON.parse(raw));
    else logout();
    window.location.href = "/super";
  };

  return (
    <AuthContext.Provider
      value={{
        username,
        role,
        isAuthed: !!username,
        isAdmin: role === "admin",
        isSuper: role === "superadmin",
        companyName,
        subscription,
        impersonating: !!localStorage.getItem(SUPER_KEY),
        login,
        logout,
        refresh,
        loginAs,
        backToSuper,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be inside AuthProvider");
  return ctx;
}
