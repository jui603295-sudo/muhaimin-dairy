-- TEST 2 follow-up: remove inventory policy overlap and cover composite FK indexes.
begin;

create or replace function public.prevent_inventory_branch_transfer()
returns trigger language plpgsql security invoker set search_path=public,pg_temp as $$
begin
 if old.branch_id is distinct from new.branch_id then
  raise exception 'Inventory transactions cannot be transferred between branches; use an audited reversal and new transaction' using errcode='23514';
 end if;
 return new;
end $$;
revoke all on function public.prevent_inventory_branch_transfer() from public,anon,authenticated;

do $$
declare m text; t text;
begin
 foreach m in array array['feed','agro','vet'] loop
  -- Purchases and sales: one policy per action; Main Admin and branch roles are combined.
  foreach t in array array[m||'_purchases',m||'_sales'] loop
   execute format('drop policy if exists muhaimin_main_admin_only on public.%I',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_read',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_manager_insert',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_manager_update',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_select',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_insert',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_update',t);
   execute format('drop policy if exists %I on public.%I',t||'_main_admin_delete',t);
   execute format('create policy %I on public.%I for select to authenticated using (private.current_app_role()=''main_admin'' or private.user_has_branch_role(branch_id,array[''branch_manager'',''accountant'',''viewer'']))',t||'_branch_select',t);
   execute format('create policy %I on public.%I for insert to authenticated with check (private.current_app_role()=''main_admin'' or private.user_has_branch_role(branch_id,array[''branch_manager'']))',t||'_branch_insert',t);
   execute format('create policy %I on public.%I for update to authenticated using (private.current_app_role()=''main_admin'' or private.user_has_branch_role(branch_id,array[''branch_manager''])) with check (private.current_app_role()=''main_admin'' or private.user_has_branch_role(branch_id,array[''branch_manager'']))',t||'_branch_update',t);
   execute format('create policy %I on public.%I for delete to authenticated using (private.current_app_role()=''main_admin'')',t||'_main_admin_delete',t);
  end loop;

  -- Lot and allocation rows are read-only to clients and remain branch-scoped.
  foreach t in array array[m||'_inventory_lots',m||'_sale_lot_allocations'] loop
   execute format('drop policy if exists %I on public.%I',m||'_lots_main_admin_select',t);
   execute format('drop policy if exists %I on public.%I',m||'_allocations_main_admin_select',t);
   execute format('drop policy if exists %I on public.%I',t||'_branch_read',t);
   execute format('create policy %I on public.%I for select to authenticated using (private.current_app_role()=''main_admin'' or private.user_has_branch_role(branch_id,array[''branch_manager'',''accountant'',''viewer'']))',t||'_branch_select',t);
  end loop;

  -- Product catalog remains global/read-only for active branch members; writes stay Main Admin-only.
  t:=m||'_products';
  execute format('drop policy if exists muhaimin_main_admin_only on public.%I',t);
  execute format('drop policy if exists %I on public.%I',t||'_branch_member_read',t);
  execute format('create policy %I on public.%I for select to authenticated using (private.current_app_role()=''main_admin'' or exists(select 1 from private.branch_memberships bm where bm.user_id=(select auth.uid()) and bm.status=''active'' and bm.role in (''branch_manager'',''accountant'',''viewer'',''collection_staff'')))',t||'_branch_select',t);
  execute format('create policy %I on public.%I for insert to authenticated with check (private.current_app_role()=''main_admin'')',t||'_main_admin_insert',t);
  execute format('create policy %I on public.%I for update to authenticated using (private.current_app_role()=''main_admin'') with check (private.current_app_role()=''main_admin'')',t||'_main_admin_update',t);
  execute format('create policy %I on public.%I for delete to authenticated using (private.current_app_role()=''main_admin'')',t||'_main_admin_delete',t);

  -- Cover the referencing side of every composite foreign key.
  execute format('create index if not exists %I on public.%I(purchase_id,branch_id)',m||'_lots_purchase_branch_fk_idx',m||'_inventory_lots');
  execute format('create index if not exists %I on public.%I(sale_id,branch_id)',m||'_allocations_sale_branch_fk_idx',m||'_sale_lot_allocations');
  execute format('create index if not exists %I on public.%I(lot_id,branch_id)',m||'_allocations_lot_branch_fk_idx',m||'_sale_lot_allocations');
 end loop;
end $$;

commit;
