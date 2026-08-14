-- =============================================================
-- 0003_functions.sql
-- Business logic: SECURITY DEFINER functions with in-function
-- permission validation and row locking.
-- =============================================================

-- ---------- internal: next per-branch number ----------
create or replace function next_branch_seq(p_branch uuid, p_scope text)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare v_seq bigint;
begin
  insert into branch_counters(branch_id, scope, seq)
    values (p_branch, p_scope, 1)
  on conflict (branch_id, scope)
    do update set seq = branch_counters.seq + 1
  returning seq into v_seq;
  return v_seq;
end;
$$;

-- ---------- internal: adjust a stock level (locked) ----------
-- delta may be negative. Guards against negative result.
create or replace function _apply_stock(
  p_org uuid, p_branch uuid, p_product uuid, p_delta int
) returns int
language plpgsql
security definer
set search_path = public
as $$
declare v_qty int;
begin
  insert into stock_levels(org_id, branch_id, product_id, quantity)
    values (p_org, p_branch, p_product, 0)
  on conflict (branch_id, product_id) do nothing;

  select quantity into v_qty
    from stock_levels
   where branch_id = p_branch and product_id = p_product
   for update;

  if v_qty + p_delta < 0 then
    raise exception 'INSUFFICIENT_STOCK: product % at branch % has %, need %',
      p_product, p_branch, v_qty, -p_delta
      using errcode = 'P0001';
  end if;

  update stock_levels
     set quantity = v_qty + p_delta, updated_at = now()
   where branch_id = p_branch and product_id = p_product;

  return v_qty + p_delta;
end;
$$;

-- =============================================================
-- create_sale
-- =============================================================
create or replace function create_sale(
  p_org_id         uuid,
  p_branch_id      uuid,
  p_cashier_id     uuid,
  p_customer_id    uuid,
  p_items          jsonb,       -- [{product_id, quantity, unit_price?, discount?}]
  p_discount       numeric,
  p_payment_method text,
  p_amount_paid    numeric
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_caller_org   uuid := get_org_id();
  v_caller_role  text := get_role();
  v_item         jsonb;
  v_pid          uuid;
  v_qty          int;
  v_unit         numeric(10,2);
  v_line_disc    numeric(10,2);
  v_tax_rate     numeric(5,2);
  v_line_tax     numeric(10,2);
  v_line_total   numeric(10,2);
  v_subtotal     numeric(10,2) := 0;
  v_tax_total    numeric(10,2) := 0;
  v_grand        numeric(10,2);
  v_change       numeric(10,2);
  v_seq          bigint;
  v_branch_name  text;
  v_invoice      text;
  v_sale_id      uuid;
  v_pids         uuid[];
begin
  -- 1. permission + tenancy checks
  if v_caller_org is null or v_caller_org <> p_org_id then
    raise exception 'FORBIDDEN: org mismatch' using errcode = 'P0001';
  end if;
  if not can_access_branch(p_branch_id) then
    raise exception 'FORBIDDEN: no access to branch' using errcode = 'P0001';
  end if;
  if v_caller_role not in ('owner','manager','cashier') then
    raise exception 'FORBIDDEN: role cannot sell' using errcode = 'P0001';
  end if;
  perform 1 from branches where id = p_branch_id and org_id = p_org_id;
  if not found then
    raise exception 'INVALID_BRANCH' using errcode = 'P0001';
  end if;
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'EMPTY_CART' using errcode = 'P0001';
  end if;

  -- 2. lock all product stock rows up front (deterministic order avoids deadlock)
  select array_agg(distinct (e->>'product_id')::uuid order by (e->>'product_id')::uuid)
    into v_pids
    from jsonb_array_elements(p_items) e;

  perform 1 from stock_levels
   where branch_id = p_branch_id and product_id = any(v_pids)
   order by product_id
   for update;

  -- 3+4. iterate, validate stock, compute totals
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_pid := (v_item->>'product_id')::uuid;
    v_qty := (v_item->>'quantity')::int;
    if v_qty is null or v_qty <= 0 then
      raise exception 'INVALID_QUANTITY' using errcode = 'P0001';
    end if;

    -- server-side price + tax from products (trust DB, not client)
    select coalesce((v_item->>'unit_price')::numeric, sale_price), tax_rate
      into v_unit, v_tax_rate
      from products
     where id = v_pid and org_id = p_org_id and is_active;
    if not found then
      raise exception 'INVALID_PRODUCT: %', v_pid using errcode = 'P0001';
    end if;

    v_line_disc  := coalesce((v_item->>'discount')::numeric, 0);
    v_line_total := (v_unit * v_qty) - v_line_disc;
    v_line_tax   := round(v_line_total * v_tax_rate / 100.0, 2);

    v_subtotal  := v_subtotal + (v_unit * v_qty);
    v_tax_total := v_tax_total + v_line_tax;
  end loop;

  v_grand := v_subtotal - coalesce(p_discount,0) + v_tax_total;
  if p_payment_method <> 'credit' and coalesce(p_amount_paid,0) < v_grand then
    raise exception 'INSUFFICIENT_PAYMENT: paid % of %', p_amount_paid, v_grand
      using errcode = 'P0001';
  end if;
  v_change := greatest(coalesce(p_amount_paid,0) - v_grand, 0);

  -- 5. invoice number  BR-<seq> using branch name shorthand
  select name into v_branch_name from branches where id = p_branch_id;
  v_seq := next_branch_seq(p_branch_id, 'invoice');
  v_invoice := upper(regexp_replace(coalesce(left(v_branch_name,3),'BR'),'\s','','g'))
               || '-' || lpad(v_seq::text, 6, '0');

  insert into sales(org_id, branch_id, invoice_no, customer_id, cashier_id,
                    subtotal, discount, tax, total, amount_paid, change,
                    payment_method, status)
  values (p_org_id, p_branch_id, v_invoice, p_customer_id, p_cashier_id,
          v_subtotal, coalesce(p_discount,0), v_tax_total, v_grand,
          coalesce(p_amount_paid,0), v_change, p_payment_method, 'completed')
  returning id into v_sale_id;

  -- sale_items + stock deduction + movements
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_pid := (v_item->>'product_id')::uuid;
    v_qty := (v_item->>'quantity')::int;
    select coalesce((v_item->>'unit_price')::numeric, sale_price), tax_rate
      into v_unit, v_tax_rate
      from products where id = v_pid;
    v_line_disc  := coalesce((v_item->>'discount')::numeric, 0);
    v_line_total := (v_unit * v_qty) - v_line_disc;
    v_line_tax   := round(v_line_total * v_tax_rate / 100.0, 2);

    insert into sale_items(sale_id, product_id, quantity, unit_price,
                           discount, tax, total)
    values (v_sale_id, v_pid, v_qty, v_unit, v_line_disc, v_line_tax,
            v_line_total + v_line_tax);

    perform _apply_stock(p_org_id, p_branch_id, v_pid, -v_qty);

    insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                reference_type, reference_id, created_by)
    values (p_org_id, p_branch_id, v_pid, 'sale', -v_qty,
            'sale', v_sale_id, p_cashier_id);
  end loop;

  -- credit sale: bump customer balance
  if p_payment_method = 'credit' and p_customer_id is not null then
    update customers set credit_balance = credit_balance + v_grand
     where id = p_customer_id and org_id = p_org_id;
  end if;

  insert into audit_log(org_id, actor_id, action, entity, entity_id, metadata)
  values (p_org_id, p_cashier_id, 'sale.create', 'sale', v_sale_id,
          jsonb_build_object('invoice_no', v_invoice, 'total', v_grand));

  return (select to_jsonb(s) from sales s where s.id = v_sale_id);
end;
$$;

-- =============================================================
-- create_transfer  (warehouse -> shop). Deducts source immediately,
-- marks in_transit. Received later by receive_transfer.
-- =============================================================
create or replace function create_transfer(
  p_org_id     uuid,
  p_from       uuid,
  p_to         uuid,
  p_items      jsonb,     -- [{product_id, quantity}]
  p_created_by uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_item jsonb; v_pid uuid; v_qty int; v_tid uuid; v_no text; v_seq bigint;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;
  if get_role() not in ('owner','manager','inventory_manager') then
    raise exception 'FORBIDDEN: role' using errcode='P0001'; end if;
  if p_from = p_to then
    raise exception 'SAME_BRANCH' using errcode='P0001'; end if;

  v_seq := next_branch_seq(p_from, 'transfer');
  v_no  := 'TR-' || lpad(v_seq::text,6,'0');

  insert into transfers(org_id, from_branch_id, to_branch_id, transfer_no,
                        status, created_by)
  values (p_org_id, p_from, p_to, v_no, 'in_transit', p_created_by)
  returning id into v_tid;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_pid := (v_item->>'product_id')::uuid;
    v_qty := (v_item->>'quantity')::int;
    insert into transfer_items(transfer_id, product_id, quantity)
      values (v_tid, v_pid, v_qty);

    perform _apply_stock(p_org_id, p_from, v_pid, -v_qty);  -- leaves source
    insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                reference_type, reference_id, created_by)
    values (p_org_id, p_from, v_pid, 'transfer_out', -v_qty,
            'transfer', v_tid, p_created_by);
  end loop;

  return (select to_jsonb(t) from transfers t where t.id = v_tid);
end;
$$;

-- ---------- receive_transfer: adds stock at destination ----------
create or replace function receive_transfer(
  p_org_id uuid, p_transfer_id uuid, p_received_by uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_t transfers; v_it transfer_items;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;

  select * into v_t from transfers
   where id = p_transfer_id and org_id = p_org_id for update;
  if not found then raise exception 'INVALID_TRANSFER' using errcode='P0001'; end if;
  if v_t.status <> 'in_transit' then
    raise exception 'TRANSFER_NOT_IN_TRANSIT' using errcode='P0001'; end if;
  if not can_access_branch(v_t.to_branch_id) then
    raise exception 'FORBIDDEN: destination' using errcode='P0001'; end if;

  for v_it in select * from transfer_items where transfer_id = p_transfer_id loop
    perform _apply_stock(p_org_id, v_t.to_branch_id, v_it.product_id, v_it.quantity);
    insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                reference_type, reference_id, created_by)
    values (p_org_id, v_t.to_branch_id, v_it.product_id, 'transfer_in',
            v_it.quantity, 'transfer', p_transfer_id, p_received_by);
  end loop;

  update transfers set status = 'received' where id = p_transfer_id;
  return (select to_jsonb(t) from transfers t where t.id = p_transfer_id);
end;
$$;

-- =============================================================
-- receive_purchase_order: adds stock into PO's branch
-- =============================================================
create or replace function receive_purchase_order(
  p_org_id uuid, p_po_id uuid, p_received_by uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_po purchase_orders; v_it purchase_order_items;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;
  if get_role() not in ('owner','manager','inventory_manager') then
    raise exception 'FORBIDDEN: role' using errcode='P0001'; end if;

  select * into v_po from purchase_orders
   where id = p_po_id and org_id = p_org_id for update;
  if not found then raise exception 'INVALID_PO' using errcode='P0001'; end if;
  if v_po.status = 'received' then
    raise exception 'PO_ALREADY_RECEIVED' using errcode='P0001'; end if;
  if v_po.status = 'cancelled' then
    raise exception 'PO_CANCELLED' using errcode='P0001'; end if;

  for v_it in select * from purchase_order_items where purchase_order_id = p_po_id loop
    perform _apply_stock(p_org_id, v_po.branch_id, v_it.product_id, v_it.quantity);
    insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                reference_type, reference_id, created_by)
    values (p_org_id, v_po.branch_id, v_it.product_id, 'purchase_receive',
            v_it.quantity, 'purchase_order', p_po_id, p_received_by);
  end loop;

  update purchase_orders set status = 'received' where id = p_po_id;
  return (select to_jsonb(p) from purchase_orders p where p.id = p_po_id);
end;
$$;

-- =============================================================
-- process_return: restock returned items, mark sale refunded
-- =============================================================
create or replace function process_return(
  p_org_id uuid, p_sale_id uuid, p_items jsonb, p_actor uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_sale sales; v_item jsonb; v_pid uuid; v_qty int;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;
  if get_role() not in ('owner','manager') then
    raise exception 'FORBIDDEN: role' using errcode='P0001'; end if;

  select * into v_sale from sales
   where id = p_sale_id and org_id = p_org_id for update;
  if not found then raise exception 'INVALID_SALE' using errcode='P0001'; end if;
  if v_sale.status = 'void' then
    raise exception 'SALE_VOID' using errcode='P0001'; end if;

  -- full return if no items specified
  if p_items is null or jsonb_array_length(p_items) = 0 then
    for v_item in select jsonb_build_object('product_id', product_id,
                                            'quantity', quantity)
                    from sale_items where sale_id = p_sale_id loop
      v_pid := (v_item->>'product_id')::uuid;
      v_qty := (v_item->>'quantity')::int;
      perform _apply_stock(p_org_id, v_sale.branch_id, v_pid, v_qty);
      insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                  reference_type, reference_id, created_by)
      values (p_org_id, v_sale.branch_id, v_pid, 'sale_return', v_qty,
              'sale', p_sale_id, p_actor);
    end loop;
  else
    for v_item in select * from jsonb_array_elements(p_items) loop
      v_pid := (v_item->>'product_id')::uuid;
      v_qty := (v_item->>'quantity')::int;
      perform _apply_stock(p_org_id, v_sale.branch_id, v_pid, v_qty);
      insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                                  reference_type, reference_id, created_by)
      values (p_org_id, v_sale.branch_id, v_pid, 'sale_return', v_qty,
              'sale', p_sale_id, p_actor);
    end loop;
  end if;

  update sales set status = 'refunded' where id = p_sale_id;

  -- reverse credit balance if it was a credit sale
  if v_sale.payment_method = 'credit' and v_sale.customer_id is not null then
    update customers set credit_balance = greatest(credit_balance - v_sale.total, 0)
     where id = v_sale.customer_id;
  end if;

  insert into audit_log(org_id, actor_id, action, entity, entity_id, metadata)
  values (p_org_id, p_actor, 'sale.return', 'sale', p_sale_id, p_items);

  return (select to_jsonb(s) from sales s where s.id = p_sale_id);
end;
$$;

-- =============================================================
-- adjust_stock: manual correction / stocktake
-- =============================================================
create or replace function adjust_stock(
  p_org_id uuid, p_branch_id uuid, p_product_id uuid,
  p_new_qty int, p_reason text, p_actor uuid
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_current int; v_delta int;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;
  if get_role() not in ('owner','manager','inventory_manager') then
    raise exception 'FORBIDDEN: role' using errcode='P0001'; end if;
  if not can_access_branch(p_branch_id) then
    raise exception 'FORBIDDEN: branch' using errcode='P0001'; end if;
  if p_new_qty < 0 then
    raise exception 'NEGATIVE_QTY' using errcode='P0001'; end if;

  insert into stock_levels(org_id, branch_id, product_id, quantity)
    values (p_org_id, p_branch_id, p_product_id, 0)
  on conflict (branch_id, product_id) do nothing;

  select quantity into v_current from stock_levels
   where branch_id = p_branch_id and product_id = p_product_id for update;

  v_delta := p_new_qty - v_current;
  update stock_levels set quantity = p_new_qty, updated_at = now()
   where branch_id = p_branch_id and product_id = p_product_id;

  insert into stock_movements(org_id, branch_id, product_id, type, quantity,
                              reference_type, reference_id, created_by)
  values (p_org_id, p_branch_id, p_product_id,
          case when p_reason = 'stocktake' then 'stocktake' else 'adjustment' end,
          v_delta, 'adjustment', null, p_actor);

  insert into audit_log(org_id, actor_id, action, entity, entity_id, metadata)
  values (p_org_id, p_actor, 'stock.adjust', 'product', p_product_id,
          jsonb_build_object('branch_id', p_branch_id, 'from', v_current,
                             'to', p_new_qty, 'reason', p_reason));

  return jsonb_build_object('product_id', p_product_id, 'branch_id', p_branch_id,
                            'quantity', p_new_qty, 'delta', v_delta);
end;
$$;

-- =============================================================
-- cash register
-- =============================================================
create or replace function open_cash_register(
  p_org_id uuid, p_branch_id uuid, p_user_id uuid, p_opening numeric
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_id uuid;
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;
  if not can_access_branch(p_branch_id) then
    raise exception 'FORBIDDEN: branch' using errcode='P0001'; end if;

  insert into cash_register_sessions(org_id, branch_id, user_id, opening_cash, status)
  values (p_org_id, p_branch_id, p_user_id, coalesce(p_opening,0), 'open')
  returning id into v_id;

  return (select to_jsonb(c) from cash_register_sessions c where c.id = v_id);
exception when unique_violation then
  raise exception 'REGISTER_ALREADY_OPEN' using errcode='P0001';
end;
$$;

create or replace function close_cash_register(
  p_org_id uuid, p_session_id uuid, p_closing numeric
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare v_s cash_register_sessions; v_expected numeric(10,2);
begin
  if get_org_id() <> p_org_id then
    raise exception 'FORBIDDEN' using errcode='P0001'; end if;

  select * into v_s from cash_register_sessions
   where id = p_session_id and org_id = p_org_id for update;
  if not found then raise exception 'INVALID_SESSION' using errcode='P0001'; end if;
  if v_s.status = 'closed' then
    raise exception 'ALREADY_CLOSED' using errcode='P0001'; end if;

  -- expected = opening + cash sales during the session at this branch
  select v_s.opening_cash + coalesce(sum(total),0) into v_expected
    from sales
   where branch_id = v_s.branch_id
     and payment_method = 'cash'
     and status = 'completed'
     and created_at >= v_s.opened_at;

  update cash_register_sessions
     set closing_cash = p_closing, expected_cash = v_expected,
         closed_at = now(), status = 'closed'
   where id = p_session_id;

  return (select to_jsonb(c) from cash_register_sessions c where c.id = p_session_id);
end;
$$;

-- ---------- expose functions to authenticated role ----------
grant execute on function
  create_sale(uuid,uuid,uuid,uuid,jsonb,numeric,text,numeric),
  create_transfer(uuid,uuid,uuid,jsonb,uuid),
  receive_transfer(uuid,uuid,uuid),
  receive_purchase_order(uuid,uuid,uuid),
  process_return(uuid,uuid,jsonb,uuid),
  adjust_stock(uuid,uuid,uuid,int,text,uuid),
  open_cash_register(uuid,uuid,uuid,numeric),
  close_cash_register(uuid,uuid,numeric),
  get_org_id(), get_profile_id(), get_role(), get_branch_id(),
  can_access_branch(uuid)
to authenticated;
