create or replace function public.inventory_lot_allocation_delta()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_lot_table text := tg_argv[0]; v_rows integer;
begin
 if tg_op = 'INSERT' then
  execute format('update public.%I set remaining_quantity = remaining_quantity - $1 where id = $2 and remaining_quantity >= $1',v_lot_table) using new.quantity,new.lot_id;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'Lot stock is insufficient or lot does not exist' using errcode='23514'; end if;
  return new;
 elsif tg_op = 'DELETE' then
  execute format('update public.%I set remaining_quantity = remaining_quantity + $1 where id = $2 and remaining_quantity + $1 <= received_quantity',v_lot_table) using old.quantity,old.lot_id;
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'Unable to restore lot stock consistently' using errcode='23514'; end if;
  return old;
 else raise exception 'Allocation rows are immutable; replace the allocation instead';
 end if;
end $$;

create or replace function public.sync_inventory_lot_from_purchase()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
 v_module text := tg_argv[0]; v_qty_col text := tg_argv[1]; v_lot_table text := v_module || '_inventory_lots';
 v_product uuid; v_qty numeric; v_allocated numeric := 0; v_old_product uuid;
begin
 v_product := (to_jsonb(new)->>'product_id')::uuid; v_qty := (to_jsonb(new)->>v_qty_col)::numeric;
 if v_product is null then raise exception 'A product must be selected before receiving stock' using errcode='23514'; end if;
 if tg_op = 'UPDATE' then
  v_old_product := (to_jsonb(old)->>'product_id')::uuid;
  if v_old_product is distinct from v_product then
   if v_old_product is null then perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   elsif v_old_product < v_product then
    perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0)); perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   else
    perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0));
   end if;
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

create or replace function public.allocate_inventory_sale_fefo()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
 v_module text := tg_argv[0]; v_qty_col text := tg_argv[1]; v_lot_table text := v_module || '_inventory_lots';
 v_alloc_table text := v_module || '_sale_lot_allocations'; v_product_table text := v_module || '_products';
 v_qty numeric := (to_jsonb(new)->>v_qty_col)::numeric; v_sale_date date := (to_jsonb(new)->>'sale_date')::date;
 v_tracking boolean := false; v_left numeric; v_take numeric; v_lot record; v_old_product uuid;
begin
 if tg_op='UPDATE' then
  v_old_product := old.product_id;
  if v_old_product is distinct from new.product_id then
   if v_old_product < new.product_id then
    perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0)); perform pg_advisory_xact_lock(hashtextextended(new.product_id::text,0));
   else
    perform pg_advisory_xact_lock(hashtextextended(new.product_id::text,0)); perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0));
   end if;
  else perform pg_advisory_xact_lock(hashtextextended(new.product_id::text,0)); end if;
  execute format('delete from public.%I where sale_id=$1',v_alloc_table) using old.id;
 else perform pg_advisory_xact_lock(hashtextextended(new.product_id::text,0)); end if;
 execute format('select expiry_tracking from public.%I where id=$1',v_product_table) into v_tracking using new.product_id;
 v_left := v_qty;
 for v_lot in execute format('select id,remaining_quantity,expiry_date from public.%I
  where product_id=$1 and remaining_quantity>0 and (expiry_date is null or expiry_date >= $2)
   and (not $3 or expiry_date is not null) order by expiry_date asc nulls last,created_at asc,id asc for update',v_lot_table)
  using new.product_id,v_sale_date,coalesce(v_tracking,false)
 loop
  exit when v_left <= 0; v_take := least(v_left,v_lot.remaining_quantity);
  execute format('insert into public.%I(sale_id,lot_id,quantity) values ($1,$2,$3)',v_alloc_table) using new.id,v_lot.id,v_take;
  v_left := v_left-v_take;
 end loop;
 if v_left > 0 then raise exception 'Insufficient non-expired batch stock for FEFO allocation. Unallocated quantity: %',v_left using errcode='23514'; end if;
 return new;
end $$;

do $$
declare m text; q text;
begin
 foreach m in array array['feed','agro','vet'] loop
  q := case when m='feed' then 'quantity_kg' else 'quantity' end;
  execute format('drop trigger if exists %I on public.%I',m||'_purchase_lot_sync',m||'_purchases');
  execute format('create trigger %I after insert or update on public.%I for each row execute function public.sync_inventory_lot_from_purchase(%L,%L)',m||'_purchase_lot_sync',m||'_purchases',m,q);
  execute format('drop trigger if exists %I on public.%I',m||'_allocation_delta',m||'_sale_lot_allocations');
  execute format('create trigger %I before insert or delete or update on public.%I for each row execute function public.inventory_lot_allocation_delta(%L)',m||'_allocation_delta',m||'_sale_lot_allocations',m||'_inventory_lots');
  execute format('drop trigger if exists %I on public.%I',m||'_sale_fefo_allocate',m||'_sales');
  execute format('create trigger %I after insert or update on public.%I for each row execute function public.allocate_inventory_sale_fefo(%L,%L)',m||'_sale_fefo_allocate',m||'_sales',m,q);
 end loop;
end $$;
