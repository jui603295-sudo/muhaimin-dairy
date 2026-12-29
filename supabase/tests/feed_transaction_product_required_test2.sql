-- TEST 2 only. Verify Feed transactions reject missing products.
begin;
do $$
declare blocked boolean;
begin
 blocked:=false;
 begin
  insert into public.feed_purchases(product_id,quantity_kg,purchase_price_per_kg)
  values(null,1,1);
 exception when not_null_violation then blocked:=true;
 end;
 if not blocked then raise exception 'Feed Purchase accepted NULL product_id'; end if;
 blocked:=false;
 begin
  insert into public.feed_sales(product_id,quantity_kg,sale_price_per_kg)
  values(null,1,1);
 exception when not_null_violation then blocked:=true;
 end;
 if not blocked then raise exception 'Feed Sale accepted NULL product_id'; end if;
end $$;
rollback;
