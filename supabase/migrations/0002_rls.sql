-- =============================================================
-- 0002_rls.sql
-- Helper functions + Row Level Security policies
-- =============================================================

-- ---------- helper: current user's org ----------
-- STABLE + SECURITY DEFINER so it can read profiles without recursing
-- through profiles' own RLS policy.
create or replace function get_org_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select org_id from profiles where user_id = auth.uid() limit 1;
$$;

-- ---------- helper: current user's profile id ----------
create or replace function get_profile_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id from profiles where user_id = auth.uid() limit 1;
$$;

-- ---------- helper: current user's role ----------
create or replace function get_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select role from profiles where user_id = auth.uid() limit 1;
$$;

-- ---------- helper: current user's assigned branch ----------
create or replace function get_branch_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select branch_id from profiles where user_id = auth.uid() limit 1;
$$;

-- ---------- helper: can the user act on a given branch? ----------
-- owners/managers: any branch in org. cashier/inventory_manager: own branch.
create or replace function can_access_branch(p_branch uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case
    when get_role() in ('owner','manager') then true
    else p_branch = get_branch_id()
  end;
$$;

-- Enable RLS everywhere
alter table organizations           enable row level security;
alter table branches                enable row level security;
alter table profiles                enable row level security;
alter table categories              enable row level security;
alter table suppliers               enable row level security;
alter table customers               enable row level security;
alter table products                enable row level security;
alter table stock_levels            enable row level security;
alter table stock_movements         enable row level security;
alter table branch_counters         enable row level security;
alter table sales                   enable row level security;
alter table sale_items              enable row level security;
alter table purchase_orders         enable row level security;
alter table purchase_order_items    enable row level security;
alter table transfers               enable row level security;
alter table transfer_items          enable row level security;
alter table cash_register_sessions  enable row level security;
alter table audit_log               enable row level security;

-- ---------- organizations ----------
create policy org_select on organizations for select
  using (id = get_org_id());

-- ---------- branches ----------
create policy branch_select on branches for select
  using (org_id = get_org_id());
create policy branch_write on branches for all
  using (org_id = get_org_id() and get_role() in ('owner','manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager'));

-- ---------- profiles ----------
-- everyone in the org can read profiles (needed for cashier names etc.)
create policy profile_select on profiles for select
  using (org_id = get_org_id());
-- only owners/managers manage profiles
create policy profile_write on profiles for all
  using (org_id = get_org_id() and get_role() in ('owner','manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager'));

-- ---------- generic org-scoped reference tables ----------
-- categories, suppliers, customers, products: read within org; write by
-- owner/manager/inventory_manager.
create policy cat_select on categories for select using (org_id = get_org_id());
create policy cat_write  on categories for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'));

create policy sup_select on suppliers for select using (org_id = get_org_id());
create policy sup_write  on suppliers for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'));

create policy cust_select on customers for select using (org_id = get_org_id());
create policy cust_write  on customers for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','cashier'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','cashier'));

create policy prod_select on products for select using (org_id = get_org_id());
create policy prod_write  on products for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'));

-- ---------- stock_levels ----------
-- read any branch in org; direct writes only via SECURITY DEFINER functions,
-- but allow owner/manager/inventory_manager manual correction on accessible branch.
create policy stock_select on stock_levels for select
  using (org_id = get_org_id());
create policy stock_write on stock_levels for all
  using (org_id = get_org_id()
         and get_role() in ('owner','manager','inventory_manager')
         and can_access_branch(branch_id))
  with check (org_id = get_org_id()
         and get_role() in ('owner','manager','inventory_manager')
         and can_access_branch(branch_id));

-- ---------- stock_movements ----------
create policy mov_select on stock_movements for select
  using (org_id = get_org_id());
-- inserts happen through functions (SECURITY DEFINER); no direct client insert.

-- ---------- branch_counters ----------
-- managed only inside functions; no client policy => no direct access.

-- ---------- sales ----------
-- cashier sees own branch; manager/owner see all branches in org.
create policy sales_select on sales for select
  using (org_id = get_org_id() and can_access_branch(branch_id));
-- inserts go through create_sale(); allow owner/manager to update status (void/refund).
create policy sales_update on sales for update
  using (org_id = get_org_id() and get_role() in ('owner','manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager'));

-- ---------- sale_items ----------
create policy sale_items_select on sale_items for select
  using (exists (
    select 1 from sales s
    where s.id = sale_items.sale_id
      and s.org_id = get_org_id()
      and can_access_branch(s.branch_id)
  ));

-- ---------- purchase_orders ----------
create policy po_select on purchase_orders for select
  using (org_id = get_org_id());
create policy po_write on purchase_orders for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'));

create policy poi_select on purchase_order_items for select
  using (exists (
    select 1 from purchase_orders p
    where p.id = purchase_order_items.purchase_order_id
      and p.org_id = get_org_id()
  ));
create policy poi_write on purchase_order_items for all
  using (exists (
    select 1 from purchase_orders p
    where p.id = purchase_order_items.purchase_order_id
      and p.org_id = get_org_id()
      and get_role() in ('owner','manager','inventory_manager')
  ))
  with check (exists (
    select 1 from purchase_orders p
    where p.id = purchase_order_items.purchase_order_id
      and p.org_id = get_org_id()
      and get_role() in ('owner','manager','inventory_manager')
  ));

-- ---------- transfers ----------
create policy transfers_select on transfers for select
  using (org_id = get_org_id());
create policy transfers_write on transfers for all
  using (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'))
  with check (org_id = get_org_id() and get_role() in ('owner','manager','inventory_manager'));

create policy transfer_items_select on transfer_items for select
  using (exists (
    select 1 from transfers t
    where t.id = transfer_items.transfer_id and t.org_id = get_org_id()
  ));
create policy transfer_items_write on transfer_items for all
  using (exists (
    select 1 from transfers t
    where t.id = transfer_items.transfer_id
      and t.org_id = get_org_id()
      and get_role() in ('owner','manager','inventory_manager')
  ))
  with check (exists (
    select 1 from transfers t
    where t.id = transfer_items.transfer_id
      and t.org_id = get_org_id()
      and get_role() in ('owner','manager','inventory_manager')
  ));

-- ---------- cash_register_sessions ----------
create policy crs_select on cash_register_sessions for select
  using (org_id = get_org_id() and can_access_branch(branch_id));

-- ---------- audit_log ----------
create policy audit_select on audit_log for select
  using (org_id = get_org_id() and get_role() in ('owner','manager'));
