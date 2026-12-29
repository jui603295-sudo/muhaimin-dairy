-- TEST 2 only. All fixtures are rolled back.
-- Verifies purchase quantity edits, negative-stock guards, and allocated lot product immutability.
-- Every transaction is assigned to an explicit branch after branch-wise inventory became mandatory.
begin;
do $$
declare m text; qcol text; pprice text; sprice text; p1 uuid; p2 uuid; pu uuid; sale uuid; rem numeric; blocked boolean; branch uuid;
begin
 insert into public.branches(name,status) values('__PURCHASE_UPDATE_TEST_BRANCH__','Active') returning id into branch;
 foreach m in array array['feed','agro','vet'] loop
  qcol:=case when m='feed' then 'quantity_kg' else 'quantity' end;
  pprice:=case when m='feed' then 'purchase_price_per_kg' else 'purchase_price_per_unit' end;
  sprice:=case when m='feed' then 'sale_price_per_kg' else 'sale_price_per_unit' end;
  execute format('insert into public.%I(product_name,unit,purchase_price,sale_price,expiry_tracking) values ($1,$2,10,12,false) returning id',m||'_products') into p1 using '__GUARD_TEST_'||upper(m)||'_A__','unit';
  execute format('insert into public.%I(product_name,unit,purchase_price,sale_price,expiry_tracking) values ($1,$2,10,12,false) returning id',m||'_products') into p2 using '__GUARD_TEST_'||upper(m)||'_B__','unit';
  execute format('insert into public.%I(product_id,branch_id,%I,%I,batch_no) values ($1,$2,10,10,$3) returning id',m||'_purchases',qcol,pprice) into pu using p1,branch,'__GUARD_BATCH_'||upper(m)||'__';
  execute format('insert into public.%I(product_id,branch_id,%I,%I) values ($1,$2,3,12) returning id',m||'_sales',qcol,sprice) into sale using p1,branch;
  blocked:=false;
  begin execute format('update public.%I set product_id=$1 where id=$2',m||'_purchases') using p2,pu;
  exception when check_violation then blocked:=true; end;
  if not blocked then raise exception '% allocated purchase product change was not blocked',m; end if;
  execute format('select remaining_quantity from public.%I where purchase_id=$1 and branch_id=$2',m||'_inventory_lots') into rem using pu,branch;
  if rem<>7 then raise exception '% lot changed after rejected product update: %',m,rem; end if;
  blocked:=false;
  begin execute format('update public.%I set %I=2 where id=$1',m||'_purchases',qcol) using pu;
  exception when check_violation then blocked:=true; end;
  if not blocked then raise exception '% purchase quantity below sold quantity was not blocked',m; end if;
  execute format('update public.%I set %I=12 where id=$1',m||'_purchases',qcol) using pu;
  execute format('select remaining_quantity from public.%I where purchase_id=$1 and branch_id=$2',m||'_inventory_lots') into rem using pu,branch;
  if rem<>9 then raise exception '% expected remaining lot 9 after purchase increase, got %',m,rem; end if;
 end loop;
end $$;
rollback;
