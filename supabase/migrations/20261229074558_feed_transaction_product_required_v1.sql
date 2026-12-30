-- TEST 2 only. Feed Purchase/Sale already have product foreign keys;
-- this aligns their nullability with Agro and Veterinary and with the UI contract.
-- TEST 2 preflight confirmed both tables contain zero rows and zero NULL product_id values.
alter table public.feed_purchases alter column product_id set not null;
alter table public.feed_sales alter column product_id set not null;
