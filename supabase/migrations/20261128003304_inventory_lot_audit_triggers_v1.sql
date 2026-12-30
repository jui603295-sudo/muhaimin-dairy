-- TEST 2 only: retain an immutable audit record for each lot and sale allocation mutation.
do $$
declare m text; t text;
begin
 foreach m in array array['feed','agro','vet'] loop
  foreach t in array array[m||'_inventory_lots',m||'_sale_lot_allocations'] loop
   execute format('drop trigger if exists %I on public.%I',t||'_audit',t);
   execute format('create trigger %I after insert or update or delete on public.%I for each row execute function public.write_audit_log()',t||'_audit',t);
  end loop;
 end loop;
end $$;
-- This function is used only by table triggers, not as a client-callable RPC.
revoke execute on function public.write_audit_log() from public, anon, authenticated;
