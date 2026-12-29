-- Keep internal trigger functions out of the PostgREST RPC surface.
-- Trigger execution does not require callers to hold EXECUTE privileges.
revoke execute on function public.allocate_inventory_sale_fefo() from public, anon, authenticated;
revoke execute on function public.inventory_lot_allocation_delta() from public, anon, authenticated;
revoke execute on function public.sync_inventory_lot_from_purchase() from public, anon, authenticated;
