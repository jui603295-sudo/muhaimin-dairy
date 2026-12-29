-- Production-only security correction for the existing single-business Main Admin model.
-- Additive policy change only: no business rows, table definitions, or Auth users are modified.
-- Requires exactly one confirmed Main Admin before tightening access.

begin;

do $guard$
declare
  v_main_admin_count integer;
begin
  select count(*)
    into v_main_admin_count
  from public.app_user_roles r
  join auth.users u on u.id = r.user_id
  where r.role = 'main_admin'
    and u.email_confirmed_at is not null;

  if v_main_admin_count <> 1 then
    raise exception
      'Production RLS hardening stopped: expected exactly one confirmed Main Admin, found %',
      v_main_admin_count;
  end if;
end
$guard$;

do $policies$
declare
  v_table text;
  v_policy text;
  v_tables text[] := array[
    'agro_products',
    'agro_purchases',
    'agro_sales',
    'app_settings',
    'branches',
    'farmers',
    'farmer_payments',
    'feed_products',
    'feed_purchases',
    'feed_sales',
    'hub_payments',
    'issues',
    'milk_collections',
    'targets',
    'vet_companies',
    'vet_products',
    'vet_purchases',
    'vet_sales'
  ];
begin
  foreach v_table in array v_tables loop
    v_policy := 'authenticated users can manage ' || replace(v_table, '_', ' ');
    execute format('drop policy if exists %I on public.%I', v_policy, v_table);
    execute format('drop policy if exists %I on public.%I', 'muhaimin_main_admin_only', v_table);

    execute format(
      'create policy %I on public.%I for all to authenticated
       using (
         exists (
           select 1
           from public.app_user_roles r
           where r.user_id = (select auth.uid())
             and r.role = ''main_admin''
         )
       )
       with check (
         exists (
           select 1
           from public.app_user_roles r
           where r.user_id = (select auth.uid())
             and r.role = ''main_admin''
         )
       )',
      'muhaimin_main_admin_only',
      v_table
    );
  end loop;
end
$policies$;

-- Keep the existing public product catalogue read-only for public visitors.
-- Only Main Admin may insert, update, or delete catalogue records.
drop policy if exists "Authenticated users can delete products" on public.products;
drop policy if exists "Authenticated users can insert products" on public.products;
drop policy if exists "Authenticated users can update products" on public.products;
drop policy if exists "authenticated users can manage products" on public.products;

create policy "muhaimin_main_admin_insert_products"
on public.products
for insert to authenticated
with check (
  exists (
    select 1 from public.app_user_roles r
    where r.user_id = (select auth.uid())
      and r.role = 'main_admin'
  )
);

create policy "muhaimin_main_admin_update_products"
on public.products
for update to authenticated
using (
  exists (
    select 1 from public.app_user_roles r
    where r.user_id = (select auth.uid())
      and r.role = 'main_admin'
  )
)
with check (
  exists (
    select 1 from public.app_user_roles r
    where r.user_id = (select auth.uid())
      and r.role = 'main_admin'
  )
);

create policy "muhaimin_main_admin_delete_products"
on public.products
for delete to authenticated
using (
  exists (
    select 1 from public.app_user_roles r
    where r.user_id = (select auth.uid())
      and r.role = 'main_admin'
  )
);

commit;
