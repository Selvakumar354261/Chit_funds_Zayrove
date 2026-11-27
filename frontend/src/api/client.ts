import axios, { AxiosError } from "axios";

export const TOKEN_KEY = "chit_token";
export const USER_KEY = "chit_user";
export const ROLE_KEY = "chit_role";
// while a super admin has opened a company ("Login as"), their own login is kept here
export const SUPER_KEY = "chit_super";

export const api = axios.create({
  baseURL: import.meta.env.VITE_API_URL || "/api",
});

api.interceptors.request.use((config) => {
  const token = localStorage.getItem(TOKEN_KEY);
  if (token) config.headers.Authorization = `Bearer ${token}`;
  return config;
});

api.interceptors.response.use(
  (res) => res,
  (err: AxiosError) => {
    if (err.response?.status === 401 && !err.config?.url?.includes("/auth/login")) {
      localStorage.removeItem(TOKEN_KEY);
      localStorage.removeItem(USER_KEY);
      localStorage.removeItem(ROLE_KEY);
      localStorage.removeItem(SUPER_KEY);
      window.location.href = "/login";
    }
    return Promise.reject(err);
  },
);

/** Pull a readable message out of a FastAPI error. */
export function errMsg(err: unknown): string {
  const e = err as AxiosError<{ detail?: unknown }>;
  const detail = e.response?.data?.detail;
  if (typeof detail === "string") return detail;
  if (Array.isArray(detail) && detail.length) {
    const d = detail[0] as { loc?: string[]; msg?: string };
    const msg = (d.msg ?? "invalid").replace(/^Value error, /, "");
    const field = d.loc?.slice(-1)[0];
    return field && field !== "body" ? `${field}: ${msg}` : msg;
  }
  return e.message || "Something went wrong";
}
