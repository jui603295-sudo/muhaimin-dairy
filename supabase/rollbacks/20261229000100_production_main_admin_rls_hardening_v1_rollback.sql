-- Emergency rollback for 20261229000100_production_main_admin_rls_hardening_v1.
-- WARNING: restores the previous broad authenticated-user write policies.
-- Use only if the Main Admin is locked out and the migration must be reversed.

begin;

do $rollback$
declare
  v_table text;
  v_policy text;
  v_tables text[] := array[
    'agro_products',
    'agro_purchases',
    'agro_sales',
    'app_settings',
    'branches',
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
    execute format('drop policy if exists %I on public.%I', 'muhaimin_main_admin_only', v_table);
    v_policy := 'authenticated users can manage ' || replace(v_table, '_', ' ');
    execute format(
      'create policy %I on public.%I for all to authenticated using (true) with check (true)',
      v_policy,
      v_table
    );
  end loop;

  -- Farmers had no policy before the hardening migration.
  execute 'drop policy if exists muhaimin_main_admin_only on public.farmers';
end
$rollback$;

drop policy if exists "muhaimin_main_admin_insert_products" on public.products;
drop policy if exists "muhaimin_main_admin_update_products" on public.products;
drop policy if exists "muhaimin_main_admin_delete_products" on public.products;

create policy "Authenticated users can delete products"
on public.products for delete to authenticated using (true);

create policy "Authenticated users can insert products"
on public.products for insert to authenticated with check (true);

create policy "Authenticated users can update products"
on public.products for update to authenticated using (true) with check (true);

create policy "authenticated users can manage products"
on public.products for all to authenticated using (true) with check (true);

commit;
