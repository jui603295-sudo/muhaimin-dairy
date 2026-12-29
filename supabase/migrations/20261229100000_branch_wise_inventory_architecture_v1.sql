-- TEST 2 only: branch-isolated inventory for Feed, Agro and Veterinary.
-- Purchases, sales, lots and lot allocations are all branch-scoped.
-- Existing inventory transaction/lot/allocation tables were verified empty before rollout.
begin;

do $$
declare t text; has_rows boolean;
begin
 foreach t in array array[
  'feed_purchases','feed_sales','feed_inventory_lots','feed_sale_lot_allocations',
  'agro_purchases','agro_sales','agro_inventory_lots','agro_sale_lot_allocations',
  'vet_purchases','vet_sales','vet_inventory_lots','vet_sale_lot_allocations'
 ] loop
  if to_regclass('public.'||t) is null then raise exception 'Required inventory table missing: %',t; end if;
  execute format('select exists(select 1 from public.%I)',t) into has_rows;
  if has_rows then raise exception 'Non-empty inventory table requires an explicit branch backfill before migration: %',t; end if;
 end loop;
end $$;

alter table public.feed_purchases add column if not exists branch_id uuid;
alter table public.feed_sales add column if not exists branch_id uuid;
alter table public.feed_inventory_lots add column if not exists branch_id uuid;
alter table public.feed_sale_lot_allocations add column if not exists branch_id uuid;
alter table public.agro_purchases add column if not exists branch_id uuid;
alter table public.agro_sales add column if not exists branch_id uuid;
alter table public.agro_inventory_lots add column if not exists branch_id uuid;
alter table public.agro_sale_lot_allocations add column if not exists branch_id uuid;
alter table public.vet_purchases add column if not exists branch_id uuid;
alter table public.vet_sales add column if not exists branch_id uuid;
alter table public.vet_inventory_lots add column if not exists branch_id uuid;
alter table public.vet_sale_lot_allocations add column if not exists branch_id uuid;

do $$
declare t text; missing bigint;
begin
 foreach t in array array[
  'feed_purchases','feed_sales','feed_inventory_lots','feed_sale_lot_allocations',
  'agro_purchases','agro_sales','agro_inventory_lots','agro_sale_lot_allocations',
  'vet_purchases','vet_sales','vet_inventory_lots','vet_sale_lot_allocations'
 ] loop
  execute format('select count(*) from public.%I where branch_id is null',t) into missing;
  if missing>0 then raise exception 'Branch backfill required before NOT NULL: %.% rows',t,missing; end if;
  execute format('alter table public.%I alter column branch_id set not null',t);
  execute format('alter table public.%I add constraint %I foreign key(branch_id) references public.branches(id) on delete restrict',
    t,t||'_branch_id_fkey');
 end loop;
end $$;

do $$
declare m text;
begin
 foreach m in array array['feed','agro','vet'] loop
  execute format('create unique index if not exists %I on public.%I(id,branch_id)',m||'_purchases_id_branch_uidx',m||'_purchases');
  execute format('create unique index if not exists %I on public.%I(id,branch_id)',m||'_sales_id_branch_uidx',m||'_sales');
  execute format('create unique index if not exists %I on public.%I(id,branch_id)',m||'_inventory_lots_id_branch_uidx',m||'_inventory_lots');
  execute format('create index if not exists %I on public.%I(branch_id,product_id)',m||'_purchases_branch_product_idx',m||'_purchases');
  execute format('create index if not exists %I on public.%I(branch_id,product_id)',m||'_sales_branch_product_idx',m||'_sales');
  execute format('create index if not exists %I on public.%I(branch_id,product_id,expiry_date,created_at)',m||'_lots_branch_fefo_idx',m||'_inventory_lots');

  execute format('alter table public.%I drop constraint if exists %I',m||'_inventory_lots',m||'_inventory_lots_purchase_id_fkey');
  execute format('alter table public.%I add constraint %I foreign key(purchase_id,branch_id) references public.%I(id,branch_id) on delete restrict',
    m||'_inventory_lots',m||'_inventory_lots_purchase_branch_fkey',m||'_purchases');

  execute format('alter table public.%I drop constraint if exists %I',m||'_sale_lot_allocations',m||'_sale_lot_allocations_sale_id_fkey');
  execute format('alter table public.%I drop constraint if exists %I',m||'_sale_lot_allocations',m||'_sale_lot_allocations_lot_id_fkey');
  execute format('alter table public.%I add constraint %I foreign key(sale_id,branch_id) references public.%I(id,branch_id) on delete cascade',
    m||'_sale_lot_allocations',m||'_allocations_sale_branch_fkey',m||'_sales');
  execute format('alter table public.%I add constraint %I foreign key(lot_id,branch_id) references public.%I(id,branch_id) on delete restrict',
    m||'_sale_lot_allocations',m||'_allocations_lot_branch_fkey',m||'_inventory_lots');
  execute format('create index if not exists %I on public.%I(branch_id,sale_id)',m||'_allocations_branch_sale_idx',m||'_sale_lot_allocations');
 end loop;
end $$;

create or replace function public.prevent_inventory_branch_transfer()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if old.branch_id is distinct from new.branch_id then
  raise exception 'Inventory transactions cannot be transferred between branches; use an audited reversal and new transaction' using errcode='23514';
 end if;
 return new;
end $$;

do $$
declare m text;
begin
 foreach m in array array['feed','agro','vet'] loop
  execute format('drop trigger if exists %I on public.%I',m||'_purchase_branch_immutable',m||'_purchases');
  execute format('create trigger %I before update of branch_id on public.%I for each row execute function public.prevent_inventory_branch_transfer()',m||'_purchase_branch_immutable',m||'_purchases');
  execute format('drop trigger if exists %I on public.%I',m||'_sale_branch_immutable',m||'_sales');
  execute format('create trigger %I before update of branch_id on public.%I for each row execute function public.prevent_inventory_branch_transfer()',m||'_sale_branch_immutable',m||'_sales');
 end loop;
end $$;

create or replace function public.inventory_lot_allocation_delta()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_lot_table text := tg_argv[0]; v_rows integer; v_sale_branch uuid; v_lot_branch uuid; v_sale_product uuid; v_lot_product uuid;
begin
 if tg_op='INSERT' then
  execute format('select branch_id,product_id from public.%I where id=$1',replace(v_lot_table,'_inventory_lots','_sales'))
    into v_sale_branch,v_sale_product using new.sale_id;
  execute format('select branch_id,product_id from public.%I where id=$1',v_lot_table)
    into v_lot_branch,v_lot_product using new.lot_id;
  if new.branch_id is null or new.branch_id is distinct from v_sale_branch or new.branch_id is distinct from v_lot_branch
     or v_sale_product is distinct from v_lot_product then
    raise exception 'Inventory allocation must match sale branch, lot branch and product' using errcode='23514';
  end if;
  execute format('update public.%I set remaining_quantity=remaining_quantity-$1 where id=$2 and branch_id=$3 and remaining_quantity >= $1',v_lot_table)
    using new.quantity,new.lot_id,new.branch_id;
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'Branch lot stock is insufficient or lot does not exist' using errcode='23514'; end if;
  return new;
 elsif tg_op='DELETE' then
  execute format('update public.%I set remaining_quantity=remaining_quantity+$1 where id=$2 and branch_id=$3 and remaining_quantity+$1<=received_quantity',v_lot_table)
    using old.quantity,old.lot_id,old.branch_id;
  get diagnostics v_rows=row_count;
  if v_rows<>1 then raise exception 'Unable to restore branch lot stock consistently' using errcode='23514'; end if;
  return old;
 else
  raise exception 'Allocation rows are immutable; replace the allocation instead';
 end if;
end $$;

create or replace function public.sync_inventory_lot_from_purchase()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare
 v_module text:=tg_argv[0]; v_qty_col text:=tg_argv[1]; v_lot_table text:=v_module||'_inventory_lots';
 v_product uuid; v_qty numeric; v_allocated numeric:=0; v_old_product uuid; v_old_branch uuid;
begin
 v_product:=(to_jsonb(new)->>'product_id')::uuid;
 v_qty:=(to_jsonb(new)->>v_qty_col)::numeric;
 if new.branch_id is null then raise exception 'A branch must be selected before receiving stock' using errcode='23514'; end if;
 if v_product is null or v_qty is null or v_qty<=0 then raise exception 'Purchase requires a product and positive quantity' using errcode='23514'; end if;
 if tg_op='UPDATE' then
  v_old_product:=old.product_id; v_old_branch:=old.branch_id;
  perform pg_advisory_xact_lock(hashtextextended(v_module||':'||least(v_old_branch::text,new.branch_id::text)||':'||least(v_old_product::text,v_product::text),0));
  execute format('select coalesce(sum(a.quantity),0) from public.%I a join public.%I l on l.id=a.lot_id and l.branch_id=a.branch_id where l.purchase_id=$1 and l.branch_id=$2',
    v_module||'_sale_lot_allocations',v_lot_table) into v_allocated using old.id,v_old_branch;
  if (v_old_product is distinct from v_product or v_old_branch is distinct from new.branch_id) and v_allocated>0 then
   raise exception 'Purchase product/branch cannot change after its lot has been allocated (%)',v_allocated using errcode='23514';
  end if;
  if v_allocated>v_qty then raise exception 'Purchase quantity cannot be lower than allocated sales (%)',v_allocated using errcode='23514'; end if;
 else
  perform pg_advisory_xact_lock(hashtextextended(v_module||':'||new.branch_id::text||':'||v_product::text,0));
 end if;
 execute format('insert into public.%I(branch_id,product_id,purchase_id,batch_no,manufacture_date,expiry_date,received_quantity,remaining_quantity)
  values($1,$2,$3,$4,$5,$6,$7,$7-$8)
  on conflict(purchase_id) do update set branch_id=excluded.branch_id,product_id=excluded.product_id,batch_no=excluded.batch_no,
   manufacture_date=excluded.manufacture_date,expiry_date=excluded.expiry_date,received_quantity=excluded.received_quantity,remaining_quantity=excluded.received_quantity-$8',v_lot_table)
 using new.branch_id,v_product,new.id,to_jsonb(new)->>'batch_no',
   nullif(to_jsonb(new)->>'manufacture_date','')::date,nullif(to_jsonb(new)->>'expiry_date','')::date,v_qty,v_allocated;
 return new;
end $$;

create or replace function public.prevent_stock_oversell()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare purchased numeric:=0; sold numeric:=0; requested numeric:=0; qty_col text; purchase_table text; sale_table text;
begin
 if tg_table_name='feed_sales' then qty_col:='quantity_kg';purchase_table:='feed_purchases';sale_table:='feed_sales';
 elsif tg_table_name='agro_sales' then qty_col:='quantity';purchase_table:='agro_purchases';sale_table:='agro_sales';
 elsif tg_table_name='vet_sales' then qty_col:='quantity';purchase_table:='vet_purchases';sale_table:='vet_sales';
 else raise exception 'Unsupported stock sale table: %',tg_table_name; end if;
 if new.product_id is null or new.branch_id is null then raise exception 'A product and branch must be selected for stock sales' using errcode='23514'; end if;
 perform pg_advisory_xact_lock(hashtextextended(tg_table_name||':'||new.branch_id::text||':'||new.product_id::text,0));
 requested:=(to_jsonb(new)->>qty_col)::numeric;
 execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,purchase_table) into purchased using new.product_id,new.branch_id;
 execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,sale_table) into sold using new.product_id,new.branch_id;
 if tg_op='UPDATE' and old.product_id=new.product_id and old.branch_id=new.branch_id then sold:=sold-coalesce((to_jsonb(old)->>qty_col)::numeric,0); end if;
 if requested>purchased-sold then raise exception 'Insufficient stock in selected branch. Available: %, requested: %',purchased-sold,requested using errcode='23514'; end if;
 return new;
end $$;

create or replace function public.prevent_stock_purchase_underflow()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare qty_col text; purchase_table text; sale_table text; old_product uuid; new_product uuid; old_branch uuid; new_branch uuid;
 old_qty numeric:=0; new_qty numeric:=0; purchased numeric:=0; sold numeric:=0; rec record;
begin
 if tg_table_name='feed_purchases' then qty_col:='quantity_kg';purchase_table:='feed_purchases';sale_table:='feed_sales';
 elsif tg_table_name='agro_purchases' then qty_col:='quantity';purchase_table:='agro_purchases';sale_table:='agro_sales';
 elsif tg_table_name='vet_purchases' then qty_col:='quantity';purchase_table:='vet_purchases';sale_table:='vet_sales';
 else raise exception 'Unsupported stock purchase table: %',tg_table_name; end if;
 old_product:=old.product_id;old_branch:=old.branch_id;old_qty:=coalesce((to_jsonb(old)->>qty_col)::numeric,0);
 if tg_op='UPDATE' then
  new_product:=new.product_id;new_branch:=new.branch_id;new_qty:=coalesce((to_jsonb(new)->>qty_col)::numeric,0);
  if new_product is null or new_branch is null or new_qty<=0 then raise exception 'Purchase requires a branch, product and positive quantity' using errcode='23514'; end if;
  for rec in
   select distinct branch_id,product_id from (values (old_branch,old_product),(new_branch,new_product)) x(branch_id,product_id) order by branch_id,product_id
  loop
   perform pg_advisory_xact_lock(hashtextextended(tg_table_name||':'||rec.branch_id::text||':'||rec.product_id::text,0));
   execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,purchase_table) into purchased using rec.product_id,rec.branch_id;
   if rec.branch_id=old_branch and rec.product_id=old_product then purchased:=purchased-old_qty; end if;
   if rec.branch_id=new_branch and rec.product_id=new_product then purchased:=purchased+new_qty; end if;
   execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,sale_table) into sold using rec.product_id,rec.branch_id;
   if purchased<sold then raise exception 'Purchase update would make branch stock negative: branch %, product %, purchases %, sold %',rec.branch_id,rec.product_id,purchased,sold using errcode='23514'; end if;
  end loop;
 elsif tg_op='DELETE' then
  perform pg_advisory_xact_lock(hashtextextended(tg_table_name||':'||old_branch::text||':'||old_product::text,0));
  execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,purchase_table) into purchased using old_product,old_branch;
  execute format('select coalesce(sum(%I),0) from public.%I where product_id=$1 and branch_id=$2',qty_col,sale_table) into sold using old_product,old_branch;
  if purchased-old_qty<sold then raise exception 'Purchase delete would make branch stock negative' using errcode='23514'; end if;
 else raise exception 'Unsupported purchase operation: %',tg_op; end if;
 if tg_op='DELETE' then return old; else return new; end if;
end $$;

create or replace function public.allocate_inventory_sale_fefo()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare v_module text:=tg_argv[0];v_qty_col text:=tg_argv[1];v_lot_table text:=v_module||'_inventory_lots';
 v_alloc_table text:=v_module||'_sale_lot_allocations';v_product_table text:=v_module||'_products';
 v_qty numeric:=(to_jsonb(new)->>v_qty_col)::numeric;v_sale_date date:=(to_jsonb(new)->>'sale_date')::date;
 v_tracking boolean:=false;v_left numeric;v_take numeric;v_lot record;
begin
 if new.branch_id is null or new.product_id is null then raise exception 'A branch and product are required for inventory sales' using errcode='23514'; end if;
 perform pg_advisory_xact_lock(hashtextextended(v_module||':'||new.branch_id::text||':'||new.product_id::text,0));
 if tg_op='UPDATE' then execute format('delete from public.%I where sale_id=$1 and branch_id=$2',v_alloc_table) using old.id,old.branch_id; end if;
 execute format('select expiry_tracking from public.%I where id=$1',v_product_table) into v_tracking using new.product_id;
 v_left:=v_qty;
 for v_lot in execute format('select id,remaining_quantity,expiry_date from public.%I where branch_id=$1 and product_id=$2 and remaining_quantity>0 and (expiry_date is null or expiry_date >= $3) and (not $4 or expiry_date is not null) order by expiry_date asc nulls last,created_at asc,id asc for update',v_lot_table)
  using new.branch_id,new.product_id,v_sale_date,coalesce(v_tracking,false)
 loop
  exit when v_left<=0;v_take:=least(v_left,v_lot.remaining_quantity);
  execute format('insert into public.%I(branch_id,sale_id,lot_id,quantity) values($1,$2,$3,$4)',v_alloc_table) using new.branch_id,new.id,v_lot.id,v_take;
  v_left:=v_left-v_take;
 end loop;
 if v_left>0 then raise exception 'Insufficient non-expired batch stock in selected branch. Unallocated quantity: %',v_left using errcode='23514'; end if;
 return new;
end $$;

do $$
declare m text; q text;
begin
 foreach m in array array['feed','agro','vet'] loop
  q:=case when m='feed' then 'quantity_kg' else 'quantity' end;
  execute format('drop trigger if exists %I on public.%I',m||'_purchase_lot_sync',m||'_purchases');
  execute format('create trigger %I after insert or update on public.%I for each row execute function public.sync_inventory_lot_from_purchase(%L,%L)',m||'_purchase_lot_sync',m||'_purchases',m,q);
  execute format('drop trigger if exists %I on public.%I',m||'_allocation_delta',m||'_sale_lot_allocations');
  execute format('create trigger %I before insert or delete or update on public.%I for each row execute function public.inventory_lot_allocation_delta(%L)',m||'_allocation_delta',m||'_sale_lot_allocations',m||'_inventory_lots');
  execute format('drop trigger if exists %I on public.%I',m||'_sale_fefo_allocate',m||'_sales');
  execute format('create trigger %I after insert or update on public.%I for each row execute function public.allocate_inventory_sale_fefo(%L,%L)',m||'_sale_fefo_allocate',m||'_sales',m,q);
 end loop;
end $$;

do $$
declare m text; t text;
begin
 foreach m in array array['feed','agro','vet'] loop
  foreach t in array array[m||'_purchases',m||'_sales',m||'_inventory_lots',m||'_sale_lot_allocations'] loop
   execute format('alter table public.%I enable row level security',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_read',t);
   execute format('create policy %I on public.%I for select to authenticated using (private.user_has_branch_role(branch_id,array[''branch_manager'',''accountant'',''viewer'']))',t||'_branch_read',t);
  end loop;
  foreach t in array array[m||'_purchases',m||'_sales'] loop
   execute format('drop policy if exists %I on public.%I',t||'_branch_manager_insert',t);
   execute format('create policy %I on public.%I for insert to authenticated with check (private.user_has_branch_role(branch_id,array[''branch_manager'']))',t||'_branch_manager_insert',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_manager_update',t);
   execute format('create policy %I on public.%I for update to authenticated using (private.user_has_branch_role(branch_id,array[''branch_manager''])) with check (private.user_has_branch_role(branch_id,array[''branch_manager'']))',t||'_branch_manager_update',t);
  end loop;
  t:=m||'_products';
  execute format('drop policy if exists %I on public.%I',t||'_branch_member_read',t);
  execute format('create policy %I on public.%I for select to authenticated using (exists(select 1 from private.branch_memberships bm where bm.user_id=(select auth.uid()) and bm.status=''active'' and bm.role in (''branch_manager'',''accountant'',''viewer'',''collection_staff'')))',t||'_branch_member_read',t);
 end loop;
end $$;

comment on column public.feed_purchases.branch_id is 'Owning branch; stock is never pooled across branches.';
comment on column public.feed_sales.branch_id is 'Owning branch; stock is never pooled across branches.';
comment on column public.agro_purchases.branch_id is 'Owning branch; stock is never pooled across branches.';
comment on column public.agro_sales.branch_id is 'Owning branch; stock is never pooled across branches.';
comment on column public.vet_purchases.branch_id is 'Owning branch; stock is never pooled across branches.';
comment on column public.vet_sales.branch_id is 'Owning branch; stock is never pooled across branches.';

commit;
