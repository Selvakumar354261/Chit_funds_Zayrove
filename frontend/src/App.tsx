import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { AuthProvider, useAuth } from "./auth/AuthContext";
import Layout from "./components/Layout";
import SuperLayout from "./components/SuperLayout";
import CompanyPlan from "./pages/CompanyPlan";
import Dashboard from "./pages/Dashboard";
import GroupDetail from "./pages/GroupDetail";
import Groups from "./pages/Groups";
import AgentDues from "./pages/AgentDues";
import Login from "./pages/Login";
import MemberDetail from "./pages/MemberDetail";
import Members from "./pages/Members";
import MyBalance from "./pages/MyBalance";
import Payments from "./pages/Payments";
import Receipt from "./pages/Receipt";
import Reports from "./pages/Reports";
import Users from "./pages/Users";
import SuperCompanies from "./pages/super/SuperCompanies";
import SuperCompanyDetail from "./pages/super/SuperCompanyDetail";
import SuperDashboard from "./pages/super/SuperDashboard";
import SuperPlans from "./pages/super/SuperPlans";

function ReceiptRoute() {
  const { isAuthed, role } = useAuth();
  if (!isAuthed) return <Navigate to="/login" replace />;
  if (role === "superadmin") return <Navigate to="/super" replace />;
  return role === "agent" ? <Navigate to="/agent" replace /> : <Receipt />;
}

export default function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/login" element={<Login />} />
          <Route path="/receipt/:id" element={<ReceiptRoute />} />
          <Route element={<Layout />}>
            <Route index element={<Dashboard />} />
            <Route path="groups" element={<Groups />} />
            <Route path="groups/:id" element={<GroupDetail />} />
            <Route path="members" element={<Members />} />
            <Route path="members/:id" element={<MemberDetail />} />
            <Route path="payments" element={<Payments />} />
            <Route path="reports" element={<Reports />} />
            <Route path="users" element={<Users />} />
            <Route path="balance" element={<MyBalance />} />
            <Route path="company" element={<CompanyPlan />} />
            <Route path="agent" element={<AgentDues />} />
          </Route>
          <Route path="super" element={<SuperLayout />}>
            <Route index element={<SuperDashboard />} />
            <Route path="companies" element={<SuperCompanies />} />
            <Route path="companies/:id" element={<SuperCompanyDetail />} />
            <Route path="plans" element={<SuperPlans />} />
          </Route>
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
}
