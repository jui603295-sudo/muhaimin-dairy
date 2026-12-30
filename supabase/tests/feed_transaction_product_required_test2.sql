-- TEST 2 only. Verify Feed transactions reject missing products.
-- Supply a real branch so the test isolates product_id NOT NULL, not branch_id NOT NULL.
begin;
do $$
declare blocked boolean; state_code text; nullable_flag text; branch uuid;
begin
 insert into public.branches(name,status) values('__FEED_PRODUCT_REQUIRED_TEST_BRANCH__','Active') returning id into branch;
 select is_nullable into nullable_flag from information_schema.columns where table_schema='public' and table_name='feed_purchases' and column_name='product_id';
 if nullable_flag<>'NO' then raise exception 'feed_purchases.product_id is still nullable'; end if;
 select is_nullable into nullable_flag from information_schema.columns where table_schema='public' and table_name='feed_sales' and column_name='product_id';
 if nullable_flag<>'NO' then raise exception 'feed_sales.product_id is still nullable'; end if;
 blocked:=false;
 begin
  insert into public.feed_purchases(branch_id,product_id,quantity_kg,purchase_price_per_kg) values(branch,null,1,1);
 exception when others then
  get stacked diagnostics state_code=returned_sqlstate;
  if state_code not in ('23502','23514','P0001') then raise; end if;
  blocked:=true;
 end;
 if not blocked then raise exception 'Feed Purchase accepted NULL product_id'; end if;
 blocked:=false;
 begin
  insert into public.feed_sales(branch_id,product_id,quantity_kg,sale_price_per_kg) values(branch,null,1,1);
 exception when others then
  get stacked diagnostics state_code=returned_sqlstate;
  if state_code not in ('23502','23514','P0001') then raise; end if;
  blocked:=true;
 end;
 if not blocked then raise exception 'Feed Sale accepted NULL product_id'; end if;
end $$;
rollback;
