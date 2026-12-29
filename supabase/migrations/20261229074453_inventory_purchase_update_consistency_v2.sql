-- TEST 2 only: repair purchase update stock arithmetic and protect allocated lot ownership.
-- No backfill, no data rewrite, and no Production deployment.
create or replace function public.prevent_stock_purchase_underflow()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
declare
 qty_col text; purchase_table text; sale_table text;
 old_product uuid; new_product uuid;
 old_qty numeric := 0; new_qty numeric := 0;
 purchased numeric := 0; sold numeric := 0;
 lock_ids uuid[]; pid uuid;
begin
 if tg_table_name='feed_purchases' then
  qty_col:='quantity_kg'; purchase_table:='feed_purchases'; sale_table:='feed_sales';
 elsif tg_table_name='agro_purchases' then
  qty_col:='quantity'; purchase_table:='agro_purchases'; sale_table:='agro_sales';
 elsif tg_table_name='vet_purchases' then
  qty_col:='quantity'; purchase_table:='vet_purchases'; sale_table:='vet_sales';
 else raise exception 'Unsupported stock purchase table: %',tg_table_name;
 end if;
 old_product := (to_jsonb(old)->>'product_id')::uuid;
 old_qty := coalesce((to_jsonb(old)->>qty_col)::numeric,0);
 if tg_op='UPDATE' then
  new_product := (to_jsonb(new)->>'product_id')::uuid;
  new_qty := coalesce((to_jsonb(new)->>qty_col)::numeric,0);
  if new_product is null or new_qty<=0 then
   raise exception 'Purchase requires a product and positive quantity' using errcode='23514';
  end if;
  if old_product is distinct from new_product then
   lock_ids := case when old_product is null then array[new_product]
    when new_product is null then array[old_product]
    when old_product < new_product then array[old_product,new_product]
    else array[new_product,old_product] end;
   foreach pid in array lock_ids loop
    if pid is not null then perform pg_advisory_xact_lock(hashtextextended(pid::text,0)); end if;
   end loop;
   foreach pid in array lock_ids loop
    if pid is null then continue; end if;
    execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,purchase_table) into purchased using pid;
    if pid=old_product then purchased:=purchased-old_qty; end if;
    if pid=new_product then purchased:=purchased+new_qty; end if;
    execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,sale_table) into sold using pid;
    if purchased<sold then
     raise exception 'Purchase update would make stock negative. Product: %, available purchases: %, sold: %',pid,purchased,sold using errcode='23514';
    end if;
   end loop;
  else
   if new_product is not null then perform pg_advisory_xact_lock(hashtextextended(new_product::text,0)); end if;
   execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,purchase_table) into purchased using new_product;
   purchased:=purchased-old_qty+new_qty;
   execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,sale_table) into sold using new_product;
   if purchased<sold then
    raise exception 'Purchase update would make stock negative. Product: %, available purchases: %, sold: %',new_product,purchased,sold using errcode='23514';
   end if;
  end if;
 elsif tg_op='DELETE' then
  if old_product is not null then perform pg_advisory_xact_lock(hashtextextended(old_product::text,0)); end if;
  execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,purchase_table) into purchased using old_product;
  purchased:=purchased-old_qty;
  execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1',qty_col,sale_table) into sold using old_product;
  if purchased<sold then
   raise exception 'Purchase delete would make stock negative. Product: %, available purchases: %, sold: %',old_product,purchased,sold using errcode='23514';
  end if;
 else raise exception 'Unsupported purchase operation: %',tg_op;
 end if;
 if tg_op='DELETE' then return old; else return new; end if;
end $$;

create or replace function public.sync_inventory_lot_from_purchase()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
declare
 v_module text:=tg_argv[0]; v_qty_col text:=tg_argv[1];
 v_lot_table text:=v_module||'_inventory_lots';
 v_product uuid; v_qty numeric; v_allocated numeric:=0; v_old_product uuid;
begin
 v_product:=(to_jsonb(new)->>'product_id')::uuid;
 v_qty:=(to_jsonb(new)->>v_qty_col)::numeric;
 if v_product is null then raise exception 'A product must be selected before receiving stock' using errcode='23514'; end if;
 if v_qty is null or v_qty<=0 then raise exception 'Purchase quantity must be greater than zero' using errcode='23514'; end if;
 if tg_op='UPDATE' then
  v_old_product:=(to_jsonb(old)->>'product_id')::uuid;
  if v_old_product is distinct from v_product then
   if v_old_product is null then perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   elsif v_old_product<v_product then
    perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0));
    perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
   else
    perform pg_advisory_xact_lock(hashtextextended(v_product::text,0));
    perform pg_advisory_xact_lock(hashtextextended(v_old_product::text,0));
   end if;
  else perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); end if;
  execute format('select coalesce(sum(a.quantity),0) from public.%I a join public.%I l on l.id=a.lot_id where l.purchase_id=$1',v_module||'_sale_lot_allocations',v_lot_table)
   into v_allocated using old.id;
  if v_old_product is distinct from v_product and v_allocated>0 then
   raise exception 'Purchase product cannot change after stock from its lot has been allocated to sales (%)',v_allocated using errcode='23514';
  end if;
  if v_allocated>v_qty then
   raise exception 'Purchase quantity cannot be lower than its allocated sales (%)',v_allocated using errcode='23514';
  end if;
 else perform pg_advisory_xact_lock(hashtextextended(v_product::text,0)); end if;
 execute format('insert into public.%I(product_id,purchase_id,batch_no,manufacture_date,expiry_date,received_quantity,remaining_quantity)
 values ($1,$2,$3,$4,$5,$6,$6-$7)
 on conflict (purchase_id) do update set product_id=excluded.product_id,batch_no=excluded.batch_no,
 manufacture_date=excluded.manufacture_date,expiry_date=excluded.expiry_date,
 received_quantity=excluded.received_quantity,remaining_quantity=excluded.received_quantity-$7',v_lot_table)
 using v_product,new.id,to_jsonb(new)->>'batch_no',
 nullif(to_jsonb(new)->>'manufacture_date','')::date,nullif(to_jsonb(new)->>'expiry_date','')::date,v_qty,v_allocated;
 return new;
end $$;
