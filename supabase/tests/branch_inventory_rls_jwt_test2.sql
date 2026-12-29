-- TEST 2 only. Simulates authenticated JWT claims and branch membership.
-- All temporary auth, branch, product and transaction rows are rolled back.
begin;
do $$
declare
 v_admin uuid;
 v_user uuid := gen_random_uuid();
 v_branch_a uuid; v_branch_b uuid; v_product uuid; v_purchase uuid;
 v_module text; v_qty_col text; v_price_col text; v_visible integer; v_denied boolean;
 v_purchase_table text;
begin
 select user_id into v_admin from public.app_user_roles where role='main_admin' limit 1;
 if v_admin is null then raise exception 'TEST2 prerequisite missing: main_admin app_user_roles row'; end if;

 insert into public.branches(name,status) values('__RLS_ALL_BRANCH_A__','Active') returning id into v_branch_a;
 insert into public.branches(name,status) values('__RLS_ALL_BRANCH_B__','Active') returning id into v_branch_b;
 insert into auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
 values(v_user,'authenticated','authenticated',v_user::text||'@test2.invalid','',now(),'{}'::jsonb,'{}'::jsonb,now(),now());
 insert into private.branch_memberships(branch_id,user_id,role,status,granted_by)
 values(v_branch_a,v_user,'branch_manager','active',v_admin);

 perform set_config('request.jwt.claim.sub',v_user::text,true);
 perform set_config('request.jwt.claim.role','authenticated',true);
 execute 'set local role authenticated';

 for v_module,v_qty_col,v_price_col in
  select * from (values
   ('feed','quantity_kg','purchase_price_per_kg'),
   ('agro','quantity','purchase_price_per_unit'),
   ('vet','quantity','purchase_price_per_unit')
  ) x(module,qty_col,price_col)
 loop
  execute 'reset role';
  execute format('insert into public.%I(product_name) values($1) returning id',v_module||'_products')
   into v_product using '__RLS_BRANCH_PRODUCT__';
  execute 'set local role authenticated';
  v_purchase_table:=v_module||'_purchases';

  execute format('insert into public.%I(purchase_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,5,10) returning id',v_purchase_table,v_qty_col,v_price_col)
   into v_purchase using v_product,v_branch_a;
  execute format('select count(*) from public.%I where id=$1',v_purchase_table)
   into v_visible using v_purchase;
  if v_visible<>1 then raise exception 'FAIL: % own-branch SELECT denied',v_module; end if;

  v_denied:=false;
  begin
   execute format('insert into public.%I(purchase_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,2,10)',v_purchase_table,v_qty_col,v_price_col)
    using v_product,v_branch_b;
  exception when insufficient_privilege then v_denied:=true;
  end;
  if not v_denied then raise exception 'FAIL: % unauthorized branch INSERT allowed',v_module; end if;

  execute 'reset role';
  execute format('insert into public.%I(purchase_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,2,10)',v_purchase_table,v_qty_col,v_price_col)
   using v_product,v_branch_b;
  execute 'set local role authenticated';
  execute format('select count(*) from public.%I where branch_id=$1',v_purchase_table)
   into v_visible using v_branch_b;
  if v_visible<>0 then raise exception 'FAIL: % cross-branch SELECT exposed rows',v_module; end if;
 end loop;
end $$;
rollback;
