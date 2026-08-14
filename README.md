# AutoParts POS & Inventory Backoffice

Multi-branch point-of-sale and inventory system for a car spare-parts business
(two shops + one central warehouse). Backoffice only — no customer storefront.

## Stack
Next.js 15 (App Router, Server Actions) · TypeScript · Tailwind + shadcn/ui ·
Supabase (Postgres, Auth, RLS, Realtime) · TanStack Query/Table · Recharts ·
React Hook Form + Zod · Sonner · Vercel.

## Status
**Phase 1 delivered:** full database layer (schema, RLS, business functions)
and the Next.js app skeleton (auth, middleware, layout, login, dashboard shell).
Tested end-to-end against a real Postgres 16 instance — sales deduction,
oversell guard, transfers, and returns all verified.

Remaining phases (POS, Products, Inventory, Sales, Dashboard, Purchases,
Reports, Settings) build on this foundation.

## Setup

### 1. Supabase project
1. Create a project at supabase.com.
2. In the SQL editor, run the migrations **in order**:
   - `supabase/migrations/0001_schema.sql`
   - `supabase/migrations/0002_rls.sql`
   - `supabase/migrations/0003_functions.sql`
3. Create your first user under Authentication → Users.
4. Edit `0004_seed.sql`, paste that user's UUID into `v_owner_user`, and run it.

### 2. App
```bash
cp .env.example .env.local   # fill in URL + anon key from Supabase → API settings
npm install
npm run dev
```
Open http://localhost:3000 and sign in with the user you created.

### 3. Deploy (Vercel)
Import the repo, set `NEXT_PUBLIC_SUPABASE_URL` and
`NEXT_PUBLIC_SUPABASE_ANON_KEY` in project env vars, deploy.

## Database functions (call via `supabase.rpc(...)`)
- `create_sale` — validates access, locks stock, prevents overselling,
  computes totals server-side, generates per-branch invoice numbers
  (e.g. `SHO-000001`), writes sale + items + movements atomically.
- `create_transfer` / `receive_transfer` — two-phase warehouse→shop stock move.
- `receive_purchase_order` — receives PO stock into its branch.
- `process_return` — restocks returned items, marks sale refunded.
- `adjust_stock` — manual correction / stocktake with audit trail.
- `open_cash_register` / `close_cash_register` — cash sessions with
  expected-vs-actual reconciliation.

All are `SECURITY DEFINER` and re-validate org + role + branch access internally.

## Security model
RLS on every table, scoped by `get_org_id()`. Cashiers see only their branch;
managers and owners see all branches. Direct stock writes are locked down —
quantity changes flow through the functions above so movements and audit
entries stay consistent. `stock_levels.quantity` can never go negative
(enforced by both a CHECK constraint and in-function guards).
