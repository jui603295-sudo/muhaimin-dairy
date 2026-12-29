-- TEST 2 fix: cast Auth email to the RPC's stable text return type.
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
 select bm.user_id,u.email::text,bm.role,bm.status,bm.granted_at
 from private.branch_memberships bm join auth.users u on u.id=bm.user_id
 where bm.branch_id=p_branch_id
 order by case when bm.status='active' then 0 else 1 end,bm.granted_at desc;
end $$;
commit;
