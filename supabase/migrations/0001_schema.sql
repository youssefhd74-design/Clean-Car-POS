-- =============================================================
-- 0001_schema.sql
-- Multi-branch Auto Parts POS & Inventory Backoffice
-- Core schema: tables, constraints, indexes
-- =============================================================

create extension if not exists "pgcrypto";

-- ---------- organizations ----------
create table organizations (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  created_at  timestamptz not null default now()
);

-- ---------- branches ----------
create table branches (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references organizations(id) on delete cascade,
  name       text not null,
  type       text not null check (type in ('shop','warehouse')),
  address    text,
  phone      text,
  is_active  boolean not null default true
);
create index idx_branches_org on branches(org_id);

-- ---------- profiles ----------
create table profiles (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid unique not null references auth.users(id) on delete cascade,
  org_id     uuid not null references organizations(id) on delete cascade,
  full_name  text,
  role       text not null check (role in ('owner','manager','cashier','inventory_manager')),
  branch_id  uuid references branches(id) on delete set null,
  is_active  boolean not null default true
);
create index idx_profiles_org    on profiles(org_id);
create index idx_profiles_branch on profiles(branch_id);

-- ---------- categories ----------
create table categories (
  id      uuid primary key default gen_random_uuid(),
  org_id  uuid not null references organizations(id) on delete cascade,
  name    text not null
);
create index idx_categories_org on categories(org_id);

-- ---------- suppliers ----------
create table suppliers (
  id       uuid primary key default gen_random_uuid(),
  org_id   uuid not null references organizations(id) on delete cascade,
  name     text not null,
  phone    text,
  email    text,
  address  text
);
create index idx_suppliers_org on suppliers(org_id);

-- ---------- customers ----------
create table customers (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references organizations(id) on delete cascade,
  name            text not null,
  phone           text,
  email           text,
  address         text,
  credit_limit    numeric(10,2) not null default 0,
  credit_balance  numeric(10,2) not null default 0
);
create index idx_customers_org on customers(org_id);

-- ---------- products ----------
create table products (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references organizations(id) on delete cascade,
  sku           text not null,
  barcode       text,
  name          text not null,
  description   text,
  category_id   uuid references categories(id) on delete set null,
  brand         text,
  oem           text,
  supplier_id   uuid references suppliers(id) on delete set null,
  cost_price    numeric(10,2) not null default 0,
  sale_price    numeric(10,2) not null default 0,
  tax_rate      numeric(5,2)  not null default 0,
  min_stock     int not null default 0,
  reorder_point int not null default 0,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  unique (org_id, sku)
);
-- barcode may be null, but must be unique per org when present
create unique index uq_products_org_barcode
  on products(org_id, barcode) where barcode is not null;
create index idx_products_org      on products(org_id);
create index idx_products_category on products(category_id);
create index idx_products_supplier on products(supplier_id);
create index idx_products_search   on products(org_id, sku, barcode, brand);

-- ---------- stock_levels ----------
create table stock_levels (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references organizations(id) on delete cascade,
  branch_id   uuid not null references branches(id) on delete cascade,
  product_id  uuid not null references products(id) on delete cascade,
  quantity    int  not null default 0 check (quantity >= 0),
  updated_at  timestamptz not null default now(),
  unique (branch_id, product_id)
);
create index idx_stock_levels_org     on stock_levels(org_id);
create index idx_stock_levels_product on stock_levels(product_id);
create index idx_stock_levels_branch  on stock_levels(branch_id);

-- ---------- stock_movements ----------
create table stock_movements (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references organizations(id) on delete cascade,
  branch_id      uuid not null references branches(id) on delete cascade,
  product_id     uuid not null references products(id) on delete cascade,
  type           text not null check (type in
                   ('purchase_receive','sale','sale_return',
                    'transfer_out','transfer_in','adjustment','stocktake')),
  quantity       int  not null,               -- signed: +in / -out
  reference_type text,
  reference_id   uuid,
  created_by     uuid references profiles(id) on delete set null,
  created_at     timestamptz not null default now()
);
create index idx_movements_org     on stock_movements(org_id);
create index idx_movements_product on stock_movements(product_id);
create index idx_movements_branch  on stock_movements(branch_id);
create index idx_movements_ref     on stock_movements(reference_type, reference_id);
create index idx_movements_created on stock_movements(created_at);

-- ---------- branch_counters (per-branch invoice / doc numbering) ----------
create table branch_counters (
  branch_id  uuid not null references branches(id) on delete cascade,
  scope      text not null,          -- 'invoice','po','transfer'
  seq        bigint not null default 0,
  primary key (branch_id, scope)
);

-- ---------- sales ----------
create table sales (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references organizations(id) on delete cascade,
  branch_id      uuid not null references branches(id) on delete cascade,
  invoice_no     text not null,
  customer_id    uuid references customers(id) on delete set null,
  cashier_id     uuid references profiles(id) on delete set null,
  subtotal       numeric(10,2) not null default 0,
  discount       numeric(10,2) not null default 0,
  tax            numeric(10,2) not null default 0,
  total          numeric(10,2) not null default 0,
  amount_paid    numeric(10,2) not null default 0,
  change         numeric(10,2) not null default 0,
  payment_method text not null check (payment_method in
                   ('cash','card','bank_transfer','credit')),
  status         text not null default 'completed'
                   check (status in ('completed','refunded','void')),
  created_at     timestamptz not null default now(),
  unique (org_id, invoice_no)
);
create index idx_sales_org     on sales(org_id);
create index idx_sales_branch  on sales(branch_id);
create index idx_sales_customer on sales(customer_id);
create index idx_sales_created on sales(created_at);

-- ---------- sale_items ----------
create table sale_items (
  id          uuid primary key default gen_random_uuid(),
  sale_id     uuid not null references sales(id) on delete cascade,
  product_id  uuid references products(id) on delete set null,
  quantity    int not null check (quantity > 0),
  unit_price  numeric(10,2) not null default 0,
  discount    numeric(10,2) not null default 0,
  tax         numeric(10,2) not null default 0,
  total       numeric(10,2) not null default 0
);
create index idx_sale_items_sale    on sale_items(sale_id);
create index idx_sale_items_product on sale_items(product_id);

-- ---------- purchase_orders ----------
create table purchase_orders (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references organizations(id) on delete cascade,
  branch_id    uuid not null references branches(id) on delete cascade,
  supplier_id  uuid references suppliers(id) on delete set null,
  po_no        text not null,
  status       text not null default 'draft'
                 check (status in ('draft','ordered','received','cancelled')),
  total        numeric(10,2) not null default 0,
  created_by   uuid references profiles(id) on delete set null,
  created_at   timestamptz not null default now(),
  unique (org_id, po_no)
);
create index idx_po_org      on purchase_orders(org_id);
create index idx_po_supplier on purchase_orders(supplier_id);

-- ---------- purchase_order_items ----------
create table purchase_order_items (
  id                 uuid primary key default gen_random_uuid(),
  purchase_order_id  uuid not null references purchase_orders(id) on delete cascade,
  product_id         uuid references products(id) on delete set null,
  quantity           int not null check (quantity > 0),
  unit_cost          numeric(10,2) not null default 0
);
create index idx_poi_po on purchase_order_items(purchase_order_id);

-- ---------- transfers ----------
create table transfers (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references organizations(id) on delete cascade,
  from_branch_id uuid not null references branches(id) on delete cascade,
  to_branch_id   uuid not null references branches(id) on delete cascade,
  transfer_no    text,
  status         text not null default 'pending'
                   check (status in ('pending','in_transit','received','cancelled')),
  created_by     uuid references profiles(id) on delete set null,
  created_at     timestamptz not null default now(),
  check (from_branch_id <> to_branch_id)
);
create index idx_transfers_org  on transfers(org_id);
create index idx_transfers_from on transfers(from_branch_id);
create index idx_transfers_to   on transfers(to_branch_id);

-- ---------- transfer_items ----------
create table transfer_items (
  id           uuid primary key default gen_random_uuid(),
  transfer_id  uuid not null references transfers(id) on delete cascade,
  product_id   uuid references products(id) on delete set null,
  quantity     int not null check (quantity > 0)
);
create index idx_transfer_items_transfer on transfer_items(transfer_id);

-- ---------- cash_register_sessions ----------
create table cash_register_sessions (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references organizations(id) on delete cascade,
  branch_id     uuid not null references branches(id) on delete cascade,
  user_id       uuid references profiles(id) on delete set null,
  opening_cash  numeric(10,2) not null default 0,
  closing_cash  numeric(10,2),
  expected_cash numeric(10,2),
  opened_at     timestamptz not null default now(),
  closed_at     timestamptz,
  status        text not null default 'open' check (status in ('open','closed'))
);
create index idx_crs_org    on cash_register_sessions(org_id);
create index idx_crs_branch on cash_register_sessions(branch_id);
-- only one open session per user at a time
create unique index uq_crs_open_per_user
  on cash_register_sessions(user_id) where status = 'open';

-- ---------- audit_log ----------
create table audit_log (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references organizations(id) on delete cascade,
  actor_id    uuid references profiles(id) on delete set null,
  action      text not null,
  entity      text,
  entity_id   uuid,
  metadata    jsonb,
  created_at  timestamptz not null default now()
);
create index idx_audit_org     on audit_log(org_id);
create index idx_audit_created on audit_log(created_at);
