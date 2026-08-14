-- =============================================================
-- 0004_seed.sql  (OPTIONAL)
-- Bootstrap one org, two shops + warehouse, and a demo owner.
-- Run AFTER creating an auth user, then replace :owner_user_id.
-- =============================================================
-- 1) In Supabase Auth, create a user and copy its UUID.
-- 2) Replace the placeholder below and run this file.

do $$
declare
  v_org uuid := gen_random_uuid();
  v_shop1 uuid := gen_random_uuid();
  v_shop2 uuid := gen_random_uuid();
  v_wh uuid := gen_random_uuid();
  v_owner_user uuid := '00000000-0000-0000-0000-000000000000'; -- <-- REPLACE
begin
  insert into organizations(id,name) values (v_org,'AutoParts Co');
  insert into branches(id,org_id,name,type,address,phone) values
    (v_shop1,v_org,'Shop One','shop','Nasr City, Cairo','+20 100 000 0001'),
    (v_shop2,v_org,'Shop Two','shop','Maadi, Cairo','+20 100 000 0002'),
    (v_wh,v_org,'Central Warehouse','warehouse','6th of October','+20 100 000 0003');
  insert into profiles(user_id,org_id,full_name,role,branch_id) values
    (v_owner_user,v_org,'Owner','owner',v_shop1);
  raise notice 'Seeded org %, shops % %, warehouse %', v_org, v_shop1, v_shop2, v_wh;
end $$;
