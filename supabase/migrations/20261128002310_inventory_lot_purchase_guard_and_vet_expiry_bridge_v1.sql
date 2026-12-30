create or replace function public.sync_inventory_lot_from_purchase()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_module text := tg_argv[0]; v_qty_col text := tg_argv[1]; v_lot_table text := v_module || '_inventory_lots'; v_product uuid; v_qty numeric; v_allocated numeric := 0; v_old_product uuid;
begin
 v_product := (to_jsonb(new)->>'product_id')::uuid; v_qty := (to_jsonb(new)->>v_qty_col)::numeric;
 if v_product is null then raise exception 'A product must be selected before receiving stock' using errcode='23514'; end if;
 if tg_op='UPDATE' then
  v_old_product := (to_jsonb(old)->>'product_id')::uuid;
  if v_old_product is distinct from v_product then
   if v_old_product is null then perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   elsif v_old_product < v_product then perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0)); perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   else perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0)); end if;
  else perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); end if;
  execute format('select coalesce(sum(a.quantity),0) from public.%I a join public.%I l on l.id=a.lot_id where l.purchase_id=$1',v_module||'_sale_lot_allocations',v_lot_table) into v_allocated using old.id;
  if v_allocated > v_qty then raise exception 'Purchase quantity cannot be lower than its allocated sales (%)',v_allocated using errcode='23514'; end if;
 else perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); end if;
 execute format('insert into public.%I(product_id,purchase_id,batch_no,manufacture_date,expiry_date,received_quantity,remaining_quantity)
 values ($1,$2,$3,$4,$5,$6,$6-$7) on conflict (purchase_id) do update set product_id=excluded.product_id,batch_no=excluded.batch_no,
 manufacture_date=excluded.manufacture_date,expiry_date=excluded.expiry_date,received_quantity=excluded.received_quantity,remaining_quantity=excluded.received_quantity-$7',v_lot_table)
 using v_product,new.id,to_jsonb(new)->>'batch_no',nullif(to_jsonb(new)->>'manufacture_date','')::date,nullif(to_jsonb(new)->>'expiry_date','')::date,v_qty,v_allocated;
 return new;
end $$;

create or replace function public.reject_expired_veterinary_sales()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_expiry_date date; v_business_date date := (now() at time zone 'Asia/Dhaka')::date; v_has_lots boolean := false;
begin
 select exists(select 1 from public.vet_inventory_lots where product_id=new.product_id) into v_has_lots;
 if v_has_lots then return new; end if;
 select expiry_date into v_expiry_date from public.vet_products where id=new.product_id;
 if v_expiry_date is not null and v_expiry_date < v_business_date then
  raise exception 'Expired veterinary product cannot be sold. Expiry date: %, Bangladesh business date: %',v_expiry_date,v_business_date using errcode='23514';
 end if;
 return new;
end $$;
