-- Keep exposed RPC wrappers SECURITY INVOKER; privileged Auth lookups stay in private schema.
begin;

create or replace function private.list_branch_memberships(p_branch_id uuid)
returns table(user_id uuid,email text,role text,status text,granted_at timestamptz)
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or private.current_app_role() is distinct from 'main_admin' then
  raise exception 'not_authorized' using errcode='42501';
 end if;
 if not exists(select 1 from public.branches b where b.id=p_branch_id) then
  raise exception 'branch_not_found' using errcode='23503';
 end if;
 return query
 select bm.user_id,u.email,bm.role,bm.status,bm.granted_at
 from private.branch_memberships bm join auth.users u on u.id=bm.user_id
 where bm.branch_id=p_branch_id
 order by case when bm.status='active' then 0 else 1 end,bm.granted_at desc;
end $$;

create or replace function private.assign_branch_member_by_email(p_branch_id uuid,p_email text,p_role text)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_user_id uuid;
begin
 if auth.uid() is null or private.current_app_role() is distinct from 'main_admin' then
  raise exception 'not_authorized' using errcode='42501';
 end if;
 if p_email is null or pg_catalog.length(pg_catalog.btrim(p_email))<3 then
  raise exception 'invalid_email' using errcode='22023';
 end if;
 select u.id into v_user_id from auth.users u
 where pg_catalog.lower(u.email)=pg_catalog.lower(pg_catalog.btrim(p_email)) and u.deleted_at is null
 order by u.created_at desc limit 1;
 if v_user_id is null then raise exception 'target_user_not_found' using errcode='23503'; end if;
 return private.assign_branch_member(p_branch_id,v_user_id,p_role);
end $$;

create or replace function private.revoke_branch_member_rpc(p_branch_id uuid,p_user_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or private.current_app_role() is distinct from 'main_admin' then
  raise exception 'not_authorized' using errcode='42501';
 end if;
 return private.revoke_branch_member(p_branch_id,p_user_id);
end $$;

create or replace function public.list_branch_memberships(p_branch_id uuid)
returns table(user_id uuid,email text,role text,status text,granted_at timestamptz)
language sql security invoker set search_path='' as $$
 select * from private.list_branch_memberships(p_branch_id);
$$;
create or replace function public.assign_branch_member_by_email(p_branch_id uuid,p_email text,p_role text)
returns uuid language sql security invoker set search_path='' as $$
 select private.assign_branch_member_by_email(p_branch_id,p_email,p_role);
$$;
create or replace function public.revoke_branch_member(p_branch_id uuid,p_user_id uuid)
returns boolean language sql security invoker set search_path='' as $$
 select private.revoke_branch_member_rpc(p_branch_id,p_user_id);
$$;

revoke all on function public.list_branch_memberships(uuid) from public,anon;
revoke all on function public.assign_branch_member_by_email(uuid,text,text) from public,anon;
revoke all on function public.revoke_branch_member(uuid,uuid) from public,anon;
grant execute on function public.list_branch_memberships(uuid) to authenticated;
grant execute on function public.assign_branch_member_by_email(uuid,text,text) to authenticated;
grant execute on function public.revoke_branch_member(uuid,uuid) to authenticated;

revoke all on function private.list_branch_memberships(uuid) from public,anon;
revoke all on function private.assign_branch_member_by_email(uuid,text,text) from public,anon;
revoke all on function private.revoke_branch_member_rpc(uuid,uuid) from public,anon;
grant execute on function private.list_branch_memberships(uuid) to authenticated;
grant execute on function private.assign_branch_member_by_email(uuid,text,text) to authenticated;
grant execute on function private.revoke_branch_member_rpc(uuid,uuid) to authenticated;

commit;
