-- TEST 2 only. SQL-level authenticated role/JWT-claim simulation with temporary Auth user.
-- Verifies branch-manager access to one branch and denial of a sibling branch.
begin;
do $$
declare
 u uuid:=gen_random_uuid(); viewer_id uuid:=gen_random_uuid(); b1 uuid; b2 uuid; admin_id uuid; p uuid;
 m text; pt text; st text; q text; pp text; sp text; i integer:=0; products uuid[]:=array[]::uuid[];
 visible_rows integer; rejected boolean;
begin
 select id into b1 from public.branches order by created_at limit 1;
 select user_id into admin_id from public.app_user_roles where role='main_admin' limit 1;
 insert into public.branches(code,name,target_liters,status)
 values('RLS-T2-'||substr(gen_random_uuid()::text,1,8),'RLS TEST Branch B',0,'Active') returning id into b2;
 insert into auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
 values(u,'authenticated','authenticated','branch-rls-'||u||'@example.invalid','','now()','{}','{}',now(),now());
 insert into private.branch_memberships(branch_id,user_id,role,status,granted_by)
 values(b1,u,'branch_manager','active',admin_id);

 foreach m in array array['feed','agro','vet'] loop
  pt:=m||'_purchases';st:=m||'_sales';
  if m='feed' then q:='quantity_kg';pp:='purchase_price_per_kg';sp:='sale_price_per_kg';
  else q:='quantity';pp:='purchase_price_per_unit';sp:='sale_price_per_unit';end if;
  execute format('insert into public.%I(product_name) values($1) returning id',m||'_products')
   into p using 'RLS test product '||m||' '||substr(gen_random_uuid()::text,1,6);
  products:=array_append(products,p);
  execute format('insert into public.%I(branch_id,product_id,purchase_date,%I,%I,paid_amount) values($1,$2,current_date,5,1,0),($3,$2,current_date,5,1,0)',pt,q,pp)
   using b1,p,b2;
 end loop;

 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',u::text,'role','authenticated')::text,true);
 execute 'set local role authenticated';

 i:=0;
 foreach m in array array['feed','agro','vet'] loop
  i:=i+1;p:=products[i];
  pt:=m||'_purchases';st:=m||'_sales';
  if m='feed' then q:='quantity_kg';pp:='purchase_price_per_kg';sp:='sale_price_per_kg';
  else q:='quantity';pp:='purchase_price_per_unit';sp:='sale_price_per_unit';end if;
  execute format('select count(*) from public.%I',pt) into visible_rows;
  if visible_rows<>1 then raise exception 'Branch SELECT RLS failed for %: expected 1 visible purchase, got %',m,visible_rows; end if;

  -- Branch manager can create a purchase in their assigned branch.
  execute format('insert into public.%I(branch_id,product_id,purchase_date,%I,%I,paid_amount) values($1,$2,current_date,1,1,0)',pt,q,pp) using b1,p;

  -- Same role must not create a purchase in a different branch.
  rejected:=false;
  begin
   execute format('insert into public.%I(branch_id,product_id,purchase_date,%I,%I,paid_amount) values($1,$2,current_date,1,1,0)',pt,q,pp) using b2,p;
  exception when insufficient_privilege then rejected:=true;
  end;
  if not rejected then raise exception 'Branch write RLS failed to reject sibling branch purchase for %',m; end if;

  -- Branch manager can create a sale only in their assigned branch.
  execute format('insert into public.%I(branch_id,product_id,sale_date,%I,%I,paid_amount) values($1,$2,current_date,1,2,0)',st,q,sp) using b1,p;
  rejected:=false;
  begin
   execute format('insert into public.%I(branch_id,product_id,sale_date,%I,%I,paid_amount) values($1,$2,current_date,1,2,0)',st,q,sp) using b2,p;
  exception when insufficient_privilege then rejected:=true;
  end;
  if not rejected then raise exception 'Branch write RLS failed to reject sibling branch sale for %',m; end if;
 end loop;

 -- Viewer can read only assigned branch data and cannot write.
 execute 'reset role';
 insert into auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
 values(viewer_id,'authenticated','authenticated','branch-viewer-'||viewer_id||'@example.invalid','','now()','{}','{}',now(),now());
 insert into private.branch_memberships(branch_id,user_id,role,status,granted_by)
 values(b1,viewer_id,'viewer','active',admin_id);
 perform set_config('request.jwt.claim.sub',viewer_id::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',viewer_id::text,'role','authenticated')::text,true);
 execute 'set local role authenticated';
 execute 'select count(*) from public.feed_purchases' into visible_rows;
 if visible_rows<>2 then raise exception 'Viewer branch SELECT RLS failed: expected 2 assigned-branch purchases, got %',visible_rows; end if;
 rejected:=false;
 begin
  execute 'insert into public.feed_purchases(branch_id,product_id,purchase_date,quantity_kg,purchase_price_per_kg,paid_amount) values($1,$2,current_date,1,1,0)' using b1,p;
 exception when insufficient_privilege then rejected:=true;
 end;
 if not rejected then raise exception 'Viewer write RLS failed to reject purchase'; end if;
end $$;
rollback;
