-- TEST 2 only: exercise the public invoker RPCs with a temporary Auth user.
begin;
do $$
declare
 admin_id uuid; target_id uuid:=gen_random_uuid(); branch_id uuid;
 membership_id uuid; active_count integer; revoked boolean; final_status text;
begin
 select user_id into admin_id from public.app_user_roles where role='main_admin' limit 1;
 select id into branch_id from public.branches order by created_at limit 1;
 if admin_id is null or branch_id is null then raise exception 'Main Admin and Branch fixtures are required'; end if;
 insert into auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
 values(target_id,'authenticated','authenticated','membership-rpc-'||target_id||'@example.invalid','','now()','{}','{}',now(),now());
 perform set_config('request.jwt.claim.sub',admin_id::text,true);
 perform set_config('request.jwt.claims',json_build_object('sub',admin_id::text,'role','authenticated')::text,true);
 execute 'set local role authenticated';
 select public.assign_branch_member_by_email(branch_id,'membership-rpc-'||target_id||'@example.invalid','accountant') into membership_id;
 if membership_id is null then raise exception 'Assignment RPC returned no membership ID'; end if;
 select count(*) into active_count from public.list_branch_memberships(branch_id)
  where user_id=target_id and role='accountant' and status='active';
 if active_count<>1 then raise exception 'Membership list RPC did not return the active assigned user'; end if;
 select public.revoke_branch_member(branch_id,target_id) into revoked;
 select status into final_status from public.list_branch_memberships(branch_id) where user_id=target_id;
 if revoked is not true or final_status<>'revoked' then raise exception 'Membership revoke RPC did not record revocation'; end if;
end $$;
rollback;
