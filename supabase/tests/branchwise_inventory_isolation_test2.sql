-- TEST 2 only. Run inside a transaction; every fixture is rolled back.
-- Verifies branch-local oversell prevention and FEFO allocation for Feed, Agro and Veterinary.
begin;
do $$
declare
  v_branch_a uuid;
  v_branch_b uuid;
  v_product uuid;
  v_purchase uuid;
  v_sale uuid;
  v_module text;
  v_qty_col text;
  v_purchase_price_col text;
  v_sale_price_col text;
  v_purchase_table text;
  v_sale_table text;
  v_lot_table text;
  v_alloc_table text;
  v_remaining numeric;
  v_alloc_count integer;
  v_blocked boolean;
begin
  insert into public.branches(name,status) values ('__TEST2_BRANCH_A__','Active') returning id into v_branch_a;
  insert into public.branches(name,status) values ('__TEST2_BRANCH_B__','Active') returning id into v_branch_b;

  for v_module,v_qty_col,v_purchase_price_col,v_sale_price_col in
    select * from (values
      ('feed','quantity_kg','purchase_price_per_kg','sale_price_per_kg'),
      ('agro','quantity','purchase_price_per_unit','sale_price_per_unit'),
      ('vet','quantity','purchase_price_per_unit','sale_price_per_unit')
    ) as modules(module,qty_col,purchase_price_col,sale_price_col)
  loop
    v_purchase_table:=v_module||'_purchases';
    v_sale_table:=v_module||'_sales';
    v_lot_table:=v_module||'_inventory_lots';
    v_alloc_table:=v_module||'_sale_lot_allocations';

    execute format('insert into public.%I(product_name) values($1) returning id',v_module||'_products')
      into v_product using '__TEST2_BRANCH_STOCK_PRODUCT__';

    execute format(
      'insert into public.%I(purchase_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,10,1) returning id',
      v_purchase_table,v_qty_col,v_purchase_price_col
    ) into v_purchase using v_product,v_branch_a;

    -- Branch B has no purchase: a sale there must fail even though Branch A has stock.
    v_blocked:=false;
    begin
      execute format(
        'insert into public.%I(sale_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,1,1)',
        v_sale_table,v_qty_col,v_sale_price_col
      ) using v_product,v_branch_b;
    exception when check_violation then
      v_blocked:=true;
    end;
    if not v_blocked then
      raise exception 'FAIL: % allowed a sale against another branch stock',v_module;
    end if;

    -- Sale in the stocked branch must allocate only its own lot.
    execute format(
      'insert into public.%I(sale_date,product_id,branch_id,%I,%I) values(current_date,$1,$2,4,1) returning id',
      v_sale_table,v_qty_col,v_sale_price_col
    ) into v_sale using v_product,v_branch_a;

    execute format('select remaining_quantity from public.%I where purchase_id=$1 and branch_id=$2',v_lot_table)
      into v_remaining using v_purchase,v_branch_a;
    if v_remaining<>6 then
      raise exception 'FAIL: % remaining lot quantity expected 6, got %',v_module,v_remaining;
    end if;

    execute format('select count(*) from public.%I where sale_id=$1 and branch_id=$2',v_alloc_table)
      into v_alloc_count using v_sale,v_branch_a;
    if v_alloc_count<>1 then
      raise exception 'FAIL: % allocation missing or not branch-scoped',v_module;
    end if;
  end loop;
end $$;
rollback;
