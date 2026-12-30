-- TEST 2 only: lot data is readable by Main Admin for inventory reconciliation.
-- No INSERT/UPDATE/DELETE privileges are granted to client roles.
do $$
declare m text;
begin
 foreach m in array array['feed','agro','vet'] loop
  execute format('drop policy if exists %I on public.%I',m||'_lots_main_admin_select',m||'_inventory_lots');
  execute format('create policy %I on public.%I for select to authenticated using (private.current_app_role() = ''main_admin'')',m||'_lots_main_admin_select',m||'_inventory_lots');
  execute format('drop policy if exists %I on public.%I',m||'_allocations_main_admin_select',m||'_sale_lot_allocations');
  execute format('create policy %I on public.%I for select to authenticated using (private.current_app_role() = ''main_admin'')',m||'_allocations_main_admin_select',m||'_sale_lot_allocations');
  execute format('grant select on public.%I to authenticated',m||'_inventory_lots');
  execute format('grant select on public.%I to authenticated',m||'_sale_lot_allocations');
 end loop;
end $$;
