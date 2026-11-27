# Zayrove Chits

Subscription (SaaS) app for running chit groups. Many chit fund companies share one server, and each one sees only its own data.
React + TypeScript web app, Flutter mobile app, FastAPI + PostgreSQL backend.

## Who logs in

| Login | Where | What they do |
|---|---|---|
| **Super admin** (you, the software owner) | Website → `/super` | Add companies, set plans and prices, record the money a company pays you, suspend / activate a company, reset its passwords, "Login as" a company to help with support |
| **Company admin** | Website + mobile | Groups, members, payments, auctions, reports, My Balance, agent logins, business details on receipts (**Company & Plan**) |
| **Agent** | Website + mobile | Customer dues only |

Usernames are unique across all companies, so the login screen needs no company code.

## Subscription rules
- A new company gets a **free trial** (`TRIAL_DAYS`, default 14). You can change the trial length when you create the company.
- When the client pays you (UPI / cash / bank), open the company → **+ Record payment** (1, 3, 6 or 12 months…). Paying early adds the time after the current end date. Paying late starts from today.
- After the end date the company keeps full access for `GRACE_DAYS` (default 5) and sees a "payment due" banner. After that it is **read-only**: it can view its data but cannot add or change anything.
- **Suspended** companies cannot log in at all. A company can only be deleted after it is suspended, and deleting removes all its data.
- **Plans** set the price and the limits on active groups, members and agent logins (an empty limit means unlimited). Sample plans are created on the first start: Basic ₹499, Standard ₹999, Premium ₹1,999 a month. Edit them in **Plans**.
- No online payment gateway yet. Payments are entered by hand.

## Run locally

### 1. Database
Create a PostgreSQL database named `chitfund`.

### 2. Backend
```bash
cd backend
python -m venv venv
source venv/bin/activate            # Windows: venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env                # edit DATABASE_URL
python create_admin.py superadmin <password> superadmin
uvicorn app.main:app --reload --port 8000
```
API docs: http://localhost:8000/docs

### 3. Frontend
```bash
cd frontend
npm install
npm run dev
```
Open http://localhost:5173 and log in as the super admin. Then go to **Companies → + New company** to create your first client and its admin login.

## Deploy on Dokploy

1. Dokploy → **Create Service → Compose**. Connect the GitHub repo, branch `main`, compose path `docker-compose.dokploy.yml`.
2. **Environment** tab: paste the values from `.env.dokploy.example` (domain, `DB_PASSWORD`, `JWT_SECRET`, `SUPERADMIN_USERNAME` / `SUPERADMIN_PASSWORD`, and optionally `TRIAL_DAYS`, `GRACE_DAYS`, `SUPPORT_PHONE`).
3. **Deploy**. On the first start the super admin login is created from `SUPERADMIN_USERNAME` / `SUPERADMIN_PASSWORD`.
4. **Domains** tab: add your domain → service `zchits-web`, port `80`, HTTPS on (Let's Encrypt). Point the domain's DNS A record at the server IP.
5. Mobile app: build it with your server address: `flutter build apk --dart-define=API_URL=https://<your-domain>/api`. Without it the app says "Server address is not set".

Data lives in the `zchits_pgdata` and `zchits_uploads` volumes. Back them up (Dokploy → Volume backups, or `pg_dump`).

## Upgrading a single-company database
If the database already has data from the old single-company version, the first start moves all of it into one company named `LEGACY_COMPANY_NAME` (default "My Chit Fund"), on a free trial. Old logins keep working. Set its plan and dates from the super admin panel.

## Notes
- Tables are created automatically on first start (`Base.metadata.create_all`), and new columns are added in place in `backend/app/main.py`.
- Every company query is filtered by `company_id` (`Tenant` in `backend/app/auth.py`). New endpoints must take `t: Tenant = Depends(require_admin)` (or `require_company_user`) and filter by `t.company_id`.
- Each company's receipt shows its own business name and address, set on **Company & Plan**.
- Product name on the login screen: `frontend/src/brand.ts` and `mobile/lib/format.dart` (`productName`). Replace `frontend/public/logo.png` and `mobile/assets/logo.png` with your own logo.
- Delete rules: group with payments → close instead; member in a group → remove ticket first; ticket with payments can't be removed.
