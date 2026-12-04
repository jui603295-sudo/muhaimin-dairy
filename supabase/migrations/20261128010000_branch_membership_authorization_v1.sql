-- TEST 2 only: branch membership authorization foundation.
-- Additive: keeps all existing Main Admin policies and grants no operational write access to branch users.

begin;

create table if not exists private.branch_memberships (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references public.branches(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete restrict,
  role text not null check (role in ('branch_manager','collection_staff','accountant','viewer')),
  status text not null default 'active' check (status in ('active','suspended','revoked')),
  granted_by uuid not null references auth.users(id) on delete restrict,
  granted_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  revoked_by uuid references auth.users(id) on delete restrict,
  revoked_at timestamptz,
  unique(branch_id,user_id),
  check ((status='revoked') = (revoked_at is not null))
);

create index if not exists branch_memberships_user_status_idx
  on private.branch_memberships(user_id,status);
create index if not exists branch_memberships_branch_status_role_idx
  on private.branch_memberships(branch_id,status,role);

create table if not exists private.branch_membership_audit (
  id bigint generated always as identity primary key,
  branch_id uuid not null references public.branches(id) on delete restrict,
  subject_user_id uuid not null references auth.users(id) on delete restrict,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  action text not null check (action in ('assigned','role_updated','revoked')),
  old_role text,
  new_role text,
  changed_at timestamptz not null default now()
);
create index if not exists branch_membership_audit_branch_time_idx
  on private.branch_membership_audit(branch_id,changed_at desc);

alter table private.branch_memberships enable row level security;
alter table private.branch_memberships force row level security;
alter table private.branch_membership_audit enable row level security;
alter table private.branch_membership_audit force row level security;

revoke all on private.branch_memberships, private.branch_membership_audit from public, anon, authenticated;
revoke all on sequence private.branch_membership_audit_id_seq from public, anon, authenticated;
grant select on private.branch_memberships, private.branch_membership_audit to authenticated;

drop policy if exists branch_memberships_select_self_or_main_admin on private.branch_memberships;
create policy branch_memberships_select_self_or_main_admin
on private.branch_memberships for select to authenticated
using (user_id=(select auth.uid()) or private.current_app_role()='main_admin');

drop policy if exists branch_membership_audit_main_admin_read on private.branch_membership_audit;
create policy branch_membership_audit_main_admin_read
on private.branch_membership_audit for select to authenticated
using (private.current_app_role()='main_admin');

grant usage on schema private to authenticated;

create or replace function private.user_has_branch_role(p_branch_id uuid, p_allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from private.branch_memberships bm
    where bm.branch_id = p_branch_id
      and bm.user_id = (select auth.uid())
      and bm.status = 'active'
      and bm.role = any(p_allowed_roles)
  );
$function$;

revoke all on function private.user_has_branch_role(uuid,text[]) from public, anon;
grant execute on function private.user_has_branch_role(uuid,text[]) to authenticated;

create or replace function private.assign_branch_member(
  p_branch_id uuid,
  p_user_id uuid,
  p_role text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_old_role text;
  v_id uuid;
  v_action text;
begin
  if v_actor is null or private.current_app_role() is distinct from 'main_admin' then
    raise exception 'not_authorized' using errcode='42501';
  end if;
  if p_role is null or p_role not in ('branch_manager','collection_staff','accountant','viewer') then
    raise exception 'invalid_branch_role' using errcode='22023';
  end if;
  if not exists(select 1 from auth.users u where u.id=p_user_id) then
    raise exception 'target_user_not_found' using errcode='23503';
  end if;
  if not exists(select 1 from public.branches b where b.id=p_branch_id) then
    raise exception 'branch_not_found' using errcode='23503';
  end if;

  select bm.role into v_old_role
  from private.branch_memberships bm
  where bm.branch_id=p_branch_id and bm.user_id=p_user_id;

  insert into private.branch_memberships(branch_id,user_id,role,status,granted_by,revoked_by,revoked_at,granted_at,updated_at)
  values(p_branch_id,p_user_id,p_role,'active',v_actor,null,null,pg_catalog.now(),pg_catalog.now())
  on conflict(branch_id,user_id) do update
    set role=excluded.role,status='active',granted_by=excluded.granted_by,
        revoked_by=null,revoked_at=null,granted_at=pg_catalog.now(),updated_at=pg_catalog.now()
  returning id into v_id;

  v_action := case when v_old_role is null then 'assigned' else 'role_updated' end;
  insert into private.branch_membership_audit(branch_id,subject_user_id,actor_user_id,action,old_role,new_role)
  values(p_branch_id,p_user_id,v_actor,v_action,v_old_role,p_role);
  return v_id;
end;
$function$;

create or replace function private.revoke_branch_member(p_branch_id uuid,p_user_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_old_role text;
begin
  if v_actor is null or private.current_app_role() is distinct from 'main_admin' then
    raise exception 'not_authorized' using errcode='42501';
  end if;
  update private.branch_memberships
     set status='revoked',revoked_by=v_actor,revoked_at=pg_catalog.now(),updated_at=pg_catalog.now()
   where branch_id=p_branch_id and user_id=p_user_id and status='active'
   returning role into v_old_role;
  if v_old_role is null then return false; end if;
  insert into private.branch_membership_audit(branch_id,subject_user_id,actor_user_id,action,old_role,new_role)
  values(p_branch_id,p_user_id,v_actor,'revoked',v_old_role,null);
  return true;
end;
$function$;

revoke all on function private.assign_branch_member(uuid,uuid,text) from public, anon;
revoke all on function private.revoke_branch_member(uuid,uuid) from public, anon;
grant execute on function private.assign_branch_member(uuid,uuid,text) to authenticated;
grant execute on function private.revoke_branch_member(uuid,uuid) to authenticated;

drop policy if exists branches_branch_member_select on public.branches;
create policy branches_branch_member_select on public.branches
for select to authenticated
using (private.user_has_branch_role(id,array['branch_manager','collection_staff','accountant','viewer']));

drop policy if exists farmers_branch_member_select on public.farmers;
create policy farmers_branch_member_select on public.farmers
for select to authenticated
using (private.user_has_branch_role(branch_id,array['branch_manager','collection_staff','accountant','viewer']));

drop policy if exists milk_collections_branch_member_select on public.milk_collections;
create policy milk_collections_branch_member_select on public.milk_collections
for select to authenticated
using (private.user_has_branch_role(branch_id,array['branch_manager','collection_staff','accountant','viewer']));

drop policy if exists farmer_payments_branch_accounting_select on public.farmer_payments;
create policy farmer_payments_branch_accounting_select on public.farmer_payments
for select to authenticated
using (
  exists (
    select 1 from public.farmers f
    where f.id=farmer_payments.farmer_id
      and private.user_has_branch_role(f.branch_id,array['branch_manager','accountant'])
  )
);


-- Public Data API wrappers remain SECURITY INVOKER; the private RPCs enforce Main Admin authorization.
create or replace function public.assign_branch_member(p_branch_id uuid,p_user_id uuid,p_role text)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.assign_branch_member(p_branch_id,p_user_id,p_role);
$function$;

create or replace function public.revoke_branch_member(p_branch_id uuid,p_user_id uuid)
returns boolean
language sql
security invoker
set search_path = ''
as $function$
  select private.revoke_branch_member(p_branch_id,p_user_id);
$function$;

revoke all on function public.assign_branch_member(uuid,uuid,text) from public, anon;
revoke all on function public.revoke_branch_member(uuid,uuid) from public, anon;
grant execute on function public.assign_branch_member(uuid,uuid,text) to authenticated;
grant execute on function public.revoke_branch_member(uuid,uuid) to authenticated;

comment on table private.branch_memberships is
  'TEST 2 branch-scoped memberships. Direct writes are denied; assign/revoke only through Main Admin RPCs.';
comment on table private.branch_membership_audit is
  'Append-only audit trail for Main Admin branch membership changes.';
comment on function private.user_has_branch_role(uuid,text[]) is
  'RLS helper: true only for auth.uid() with active membership in the requested branch and allowed role.';
comment on function private.assign_branch_member(uuid,uuid,text) is
  'Main Admin only. Assign or change a branch role and write an audit event atomically.';
comment on function private.revoke_branch_member(uuid,uuid) is
  'Main Admin only. Revoke active branch membership and write an audit event atomically.';

commit;
