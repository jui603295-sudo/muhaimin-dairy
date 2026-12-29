-- TEST 2 only. Run inside a transaction; all fixture rows are rolled back.
begin;
do $$
declare
 v_branch_a uuid; v_branch_b uuid; v_product uuid; v_purchase_a uuid; v_purchase_b uuid;
 v_remaining_a numeric; v_remaining_b numeric; v_allocation_count integer; v_module text; v_qty text; v_purchase_price text; v_sale_price text;
 v_purchase_table text; v_sale_table text; v_lot_table text; v_alloc_table text;
begin
 select id into v_branch_a from public.branches order by created_at limit 1;
 if v_branch_a is null then raise exception 'TEST2 needs one existing branch fixture'; end if;
 insert into public.branches(code,name,target_liters,status)
 values('BW-TEST-'||substr(gen_random_uuid()::text,1,8),'Branch-wise Inventory TEST',0,'Active')
 returning id into v_branch_b;

 foreach v_module in array array['feed','agro','vet'] loop
  v_purchase_table:=v_module||'_purchases';v_sale_table:=v_module||'_sales';
  v_lot_table:=v_module||'_inventory_lots';v_alloc_table:=v_module||'_sale_lot_allocations';
  if v_module='feed' then v_qty:='quantity_kg';v_purchase_price:='purchase_price_per_kg';v_sale_price:='sale_price_per_kg';
  else v_qty:='quantity';v_purchase_price:='purchase_price_per_unit';v_sale_price:='sale_price_per_unit'; end if;

  execute format('insert into public.%I(product_name) values($1) returning id',v_module||'_products')
    into v_product using 'Branch isolation test '||v_module||' '||substr(gen_random_uuid()::text,1,6);

  execute format('insert into public.%I(branch_id,product_id,purchase_date,%I,%I,paid_amount) values($1,$2,current_date,10,5,0) returning id',
    v_purchase_table,v_qty,v_purchase_price) into v_purchase_a using v_branch_a,v_product;
  execute format('insert into public.%I(branch_id,product_id,purchase_date,%I,%I,paid_amount) values($1,$2,current_date,10,5,0) returning id',
    v_purchase_table,v_qty,v_purchase_price) into v_purchase_b using v_branch_b,v_product;

  execute format('insert into public.%I(branch_id,product_id,sale_date,%I,%I,paid_amount) values($1,$2,current_date,7,8,0)',
    v_sale_table,v_qty,v_sale_price) using v_branch_a,v_product;
  execute format('insert into public.%I(branch_id,product_id,sale_date,%I,%I,paid_amount) values($1,$2,current_date,4,8,0)',
    v_sale_table,v_qty,v_sale_price) using v_branch_b,v_product;

  execute format('select remaining_quantity from public.%I where purchase_id=$1 and branch_id=$2',v_lot_table)
    into v_remaining_a using v_purchase_a,v_branch_a;
  execute format('select remaining_quantity from public.%I where purchase_id=$1 and branch_id=$2',v_lot_table)
    into v_remaining_b using v_purchase_b,v_branch_b;
  if v_remaining_a<>3 or v_remaining_b<>6 then
   raise exception 'Branch stock isolation failed for %: A %, B %',v_module,v_remaining_a,v_remaining_b;
  end if;
  execute format('select count(*) from public.%I where branch_id=$1',v_alloc_table) into v_allocation_count using v_branch_a;
  if v_allocation_count<>1 then raise exception 'Expected one allocation in branch A for %, got %',v_module,v_allocation_count; end if;

  begin
   execute format('insert into public.%I(branch_id,product_id,sale_date,%I,%I,paid_amount) values($1,$2,current_date,4,8,0)',
     v_sale_table,v_qty,v_sale_price) using v_branch_a,v_product;
   raise exception 'Expected branch oversell guard to reject %',v_module;
  exception when check_violation then null;
  end;

  begin
   execute format('update public.%I set branch_id=$1 where id=$2',v_purchase_table) using v_branch_b,v_purchase_a;
   raise exception 'Expected purchase branch transfer guard to reject %',v_module;
  exception when check_violation then null;
  end;

  if not exists(select 1 from pg_policies where schemaname='public' and tablename=v_purchase_table and policyname=v_purchase_table||'_branch_manager_insert') then
   raise exception 'Branch manager insert policy missing for %',v_purchase_table;
  end if;
  if not exists(select 1 from pg_policies where schemaname='public' and tablename=v_sale_table and policyname=v_sale_table||'_branch_manager_update') then
   raise exception 'Branch manager update policy missing for %',v_sale_table;
  end if;
 end loop;
end $$;
rollback;
