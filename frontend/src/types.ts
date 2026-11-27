// Backend returns Decimal as string or number — always wrap with Number() / money().
export type Num = number | string;

export interface Group {
  id: number;
  name: string;
  chit_value: Num;
  duration_months: number;
  monthly_amount: Num;
  commission_pct?: Num;
  commission_amount?: Num;
  start_date: string;
  status: "active" | "closed";
  created_at: string;
  enrolled_count: number;
  current_month: number;
  total_collected: Num;
  total_due: Num;
  /** installment per month ("1".."N"): auction share where one is recorded, else monthly_amount */
  month_amounts?: Record<string, Num>;
}

export type IdDocType = "aadhaar" | "pan" | "voter_id" | "driving_licence" | "passport" | "ration_card";

export interface Member {
  id: number;
  member_code: string | null;
  name: string;
  name_ta: string | null;
  phone: string;
  address: string | null;
  id_doc_type: IdDocType | null;
  id_doc_number: string | null;
  id_doc_file: string | null;
  photo_file: string | null;
  cheque_leaf: boolean;
  cheque_no: string | null;
  referred_by: string | null;
  is_self?: boolean;
  created_at: string;
  tickets: number;
  total_due: Num;
}

export interface Enrollment {
  id: number;
  group_id: number;
  group_name: string;
  member_id: number;
  member_name: string;
  member_referred_by?: string | null;
  member_phone: string;
  ticket_no: number;
  joined_on: string;
  monthly_amount: Num;
  months_elapsed: number;
  expected: Num;
  total_paid: Num;
  due: Num;
  advance: Num;
  current_month_paid: Num;
  current_month_balance: Num;
  current_month_amount?: Num;
  auction_id?: number | null;
  auction_month?: number | null;
  auction_amount?: Num | null;
  auction_date?: string | null;
  auction_commission?: Num | null;
  auction_installment?: Num | null;
  auction_paid_before?: Num | null;
  auction_deduction?: Num | null;
  auction_payout?: Num | null;
}

export type PayMode = "cash" | "upi" | "bank" | "cheque" | "auction";

export interface Payment {
  id: number;
  enrollment_id: number;
  month_no: number;
  amount: Num;
  paid_on: string;
  mode: PayMode;
  receipt_no: string | null;
  batch_no?: string | null;
  note: string | null;
  group_id: number;
  group_name: string;
  member_id: number;
  member_name: string;
  member_referred_by?: string | null;
  member_phone: string;
  ticket_no: number;
}

export interface Dashboard {
  total_groups: number;
  active_groups: number;
  total_members: number;
  collected_today: Num;
  collected_this_month: Num;
  total_due: Num;
  recent_payments: Payment[];
}

export interface LedgerRow {
  enrollment_id: number;
  ticket_no: number;
  member_id: number;
  member_name: string;
  member_referred_by?: string | null;
  member_phone: string;
  months: Record<string, Num>;
  months_elapsed: number;
  expected: Num;
  total_paid: Num;
  due: Num;
  advance: Num;
  auction_month?: number | null;
  auction_amount?: Num | null;
}

export interface Ledger {
  group: Group;
  months: number[];
  current_month: number;
  rows: LedgerRow[];
  month_totals: Record<string, Num>;
}

export interface MonthRow {
  month_no: number;
  amount: Num;
  paid: Num;
  balance: Num;
  is_auction_month: boolean;
  won_here: boolean;
}

export type StatementTicket = Enrollment & {
  payments: Payment[];
  group_start_date?: string;
  duration_months?: number;
  month_rows?: MonthRow[];
};

export interface Statement {
  member: Member;
  tickets: StatementTicket[];
  total_paid: Num;
  total_due: Num;
}

export interface DuesReport {
  items: Enrollment[];
  total_due: Num;
}

export interface CollectionsReport {
  from_date: string;
  to_date: string;
  count: number;
  total: Num;
  by_mode: Record<string, Num>;
  by_group: Record<string, Num>;
  by_day: Record<string, Num>;
  payments: Payment[];
}

export interface Auction {
  id: number;
  group_id: number;
  group_name: string;
  chit_value: Num;
  enrollment_id: number;
  ticket_no: number;
  member_id: number;
  member_name: string;
  member_name_ta?: string | null;
  member_referred_by?: string | null;
  member_phone: string;
  month_no: number;
  amount: Num;
  commission: Num;
  total_amount: Num;
  installment: Num;
  winner_deduction: Num;
  payout: Num;
  discount: Num;
  auction_date: string;
  note: string | null;
}

export type Role = "superadmin" | "admin" | "agent";

export interface AppUser {
  id: number;
  username: string;
  role: Role;
}

export interface AgentDue {
  enrollment_id: number;
  member_name: string;
  member_referred_by?: string | null;
  member_phone: string;
  group_name: string;
  ticket_no: number;
  monthly_amount: Num;
  months_elapsed: number;
  current_month_balance: Num;
  due: Num;
}

export interface FundHistory {
  kind: "add" | "withdraw" | "commission" | "own_installment";
  id: number;
  date: string;
  amount: Num;
  title: string;
  detail: string;
  group_id?: number;
}

export interface FundSummary {
  balance: Num;
  added: Num;
  withdrawn: Num;
  commission: Num;
  commission_pending?: Num;
  own_paid: Num;
  self_member: { id: number; name: string; member_code: string | null } | null;
  history: FundHistory[];
}

// ---------- Subscription (SaaS) ----------
export type SubStatus = "trial" | "active" | "grace" | "expired" | "suspended";

export interface Subscription {
  status: SubStatus;
  valid_until: string;
  days_left: number;
  grace_days: number;
  read_only: boolean;
}

export interface Plan {
  id: number;
  name: string;
  price_monthly: Num;
  price_yearly: Num;
  max_groups: number | null;
  max_members: number | null;
  max_agents: number | null;
  is_active: boolean;
  companies?: number;
}

export interface Usage {
  groups: number;
  members: number;
  agents: number;
}

export interface SubPayment {
  id: number;
  company_id?: number;
  company_name?: string;
  plan_name: string | null;
  amount: Num;
  months: number;
  period_from: string;
  period_to: string;
  paid_on: string;
  mode: string;
  note?: string | null;
}

export interface CompanyProfile {
  id: number;
  name: string;
  owner_name: string | null;
  phone: string | null;
  email: string | null;
  address: string | null;
  plan: Plan | null;
  subscription: Subscription;
  usage: Usage;
  payments?: SubPayment[];
}

export interface SuperCompany extends CompanyProfile {
  notes: string | null;
  status: "active" | "suspended";
  total_paid: Num;
  created_at: string;
  users?: AppUser[];
}

export interface SuperDashboard {
  total_companies: number;
  counts: Record<SubStatus, number>;
  revenue_this_month: Num;
  revenue_this_year: Num;
  revenue_total: Num;
  total_members: number;
  total_groups: number;
  expiring_soon: SuperCompany[];
  overdue: SuperCompany[];
  recent_payments: SubPayment[];
}
