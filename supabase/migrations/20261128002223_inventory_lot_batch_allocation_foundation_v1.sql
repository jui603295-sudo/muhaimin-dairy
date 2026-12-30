-- TEST 2 only: additive lot/batch and sale-allocation foundation.
-- Existing purchase/sale records are preserved; no synthetic lots are backfilled.
alter table public.feed_products add column if not exists expiry_tracking boolean not null default false;
alter table public.agro_products add column if not exists expiry_tracking boolean not null default false;
alter table public.vet_products add column if not exists expiry_tracking boolean not null default false;

alter table public.feed_purchases add column if not exists batch_no text;
alter table public.feed_purchases add column if not exists manufacture_date date;
alter table public.feed_purchases add column if not exists expiry_date date;
alter table public.agro_purchases add column if not exists batch_no text;
alter table public.agro_purchases add column if not exists manufacture_date date;
alter table public.agro_purchases add column if not exists expiry_date date;
alter table public.vet_purchases add column if not exists batch_no text;
alter table public.vet_purchases add column if not exists manufacture_date date;
alter table public.vet_purchases add column if not exists expiry_date date;

do $$
declare m text;
begin
 foreach m in array array['feed','agro','vet'] loop
  execute format($ddl$
   create table if not exists public.%I (
    id uuid primary key default gen_random_uuid(),
    product_id uuid not null references public.%I(id) on delete restrict,
    purchase_id uuid not null unique references public.%I(id) on delete restrict,
    batch_no text,
    manufacture_date date,
    expiry_date date,
    received_quantity numeric(14,3) not null check (received_quantity > 0),
    remaining_quantity numeric(14,3) not null check (remaining_quantity >= 0 and remaining_quantity <= received_quantity),
    created_at timestamptz not null default now(),
    constraint %I check (manufacture_date is null or expiry_date is null or expiry_date >= manufacture_date)
   )
  $ddl$, m||'_inventory_lots',m||'_products',m||'_purchases',m||'_inventory_lots_dates_chk');

  execute format($ddl$
   create table if not exists public.%I (
    id uuid primary key default gen_random_uuid(),
    sale_id uuid not null references public.%I(id) on delete cascade,
    lot_id uuid not null references public.%I(id) on delete restrict,
    quantity numeric(14,3) not null check (quantity > 0),
    created_at timestamptz not null default now(),
    unique (sale_id, lot_id)
   )
  $ddl$,m||'_sale_lot_allocations',m||'_sales',m||'_inventory_lots');

  execute format('create index if not exists %I on public.%I(product_id, expiry_date, created_at)',m||'_lots_fefo_idx',m||'_inventory_lots');
  execute format('create index if not exists %I on public.%I(sale_id)',m||'_sale_allocations_sale_idx',m||'_sale_lot_allocations');
  execute format('create index if not exists %I on public.%I(lot_id)',m||'_sale_allocations_lot_idx',m||'_sale_lot_allocations');

  execute format('alter table public.%I enable row level security',m||'_inventory_lots');
  execute format('alter table public.%I enable row level security',m||'_sale_lot_allocations');
  execute format('revoke all on public.%I from anon, authenticated',m||'_inventory_lots');
  execute format('revoke all on public.%I from anon, authenticated',m||'_sale_lot_allocations');
 end loop;
end $$;
