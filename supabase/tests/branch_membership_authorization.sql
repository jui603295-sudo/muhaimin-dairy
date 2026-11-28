-- TEST 2 only: branch membership RLS and RPC access checks.
-- Run in a transaction; all test membership/role changes are rolled back.
begin;

do $$
declare
  v_user uuid;
  v_branch uuid;
  v_id uuid;
begin
  select user_id into v_user from public.app_user_roles where role='main_admin' order by created_at limit 1;
  select id into v_branch from public.branches order by created_at limit 1;
  if v_user is null or v_branch is null then
    raise exception 'FAIL: TEST 2 Main Admin or branch fixture missing';
  end if;

  -- Create a temporary branch assignment as the database test owner.
  insert into private.branch_memberships(branch_id,user_id,role,status,granted_by)
  values(v_branch,v_user,'branch_manager','active',v_user)
  on conflict(branch_id,user_id) do update set role='branch_manager',status='active',revoked_by=null,revoked_at=null,granted_by=v_user;

  -- Simulate the authenticated Main Admin calling the guarded assignment RPC.
  perform set_config('request.jwt.claim.sub',v_user::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_user::text,'role','authenticated')::text,true);
  if private.assign_branch_member(v_branch,v_user,'branch_manager') is null then
    raise exception 'FAIL: Main Admin assignment RPC returned no membership id';
  end if;
  if not exists(select 1 from private.branch_membership_audit where branch_id=v_branch and subject_user_id=v_user and actor_user_id=v_user) then
    raise exception 'FAIL: assignment audit event missing';
  end if;
  if not private.user_has_branch_role(v_branch,array['branch_manager']) then
    raise exception 'FAIL: active branch membership was not recognized';
  end if;
  if private.user_has_branch_role(v_branch,array['accountant']) then
    raise exception 'FAIL: branch role escalation detected';
  end if;
  if private.user_has_branch_role(gen_random_uuid(),array['branch_manager']) then
    raise exception 'FAIL: unassigned branch unexpectedly authorized';
  end if;

  if has_table_privilege('authenticated','private.branch_memberships','INSERT')
     or has_table_privilege('authenticated','private.branch_memberships','UPDATE')
     or has_table_privilege('authenticated','private.branch_memberships','DELETE') then
    raise exception 'FAIL: authenticated users have direct membership write privileges';
  end if;
  if has_function_privilege('anon','private.assign_branch_member(uuid,uuid,text)','EXECUTE')
     or has_function_privilege('anon','private.revoke_branch_member(uuid,uuid)','EXECUTE') then
    raise exception 'FAIL: anon can execute branch membership administration RPCs';
  end if;
  if not has_function_privilege('authenticated','private.assign_branch_member(uuid,uuid,text)','EXECUTE') then
    raise exception 'FAIL: authenticated Main Admin cannot invoke assignment RPC';
  end if;
end;
$$;

-- Temporarily downgrade the fixture identity so RLS is evaluated as a non-admin branch manager.
update public.app_user_roles
set role='customer'
where user_id=(select user_id from private.branch_memberships order by granted_at desc limit 1);

set local role authenticated;
select set_config('request.jwt.claim.sub',(select user_id::text from private.branch_memberships order by granted_at desc limit 1),true);
select set_config('request.jwt.claims',jsonb_build_object('sub',(select user_id::text from private.branch_memberships order by granted_at desc limit 1),'role','authenticated')::text,true);

do $$
declare
  v_branch uuid;
  v_branch_rows integer;
  v_update_rows integer;
begin
  select branch_id into v_branch from private.branch_memberships order by granted_at desc limit 1;
  select count(*) into v_branch_rows from public.branches where id=v_branch;
  if v_branch_rows <> 1 then
    raise exception 'FAIL: assigned branch manager cannot read assigned branch';
  end if;
  if private.user_has_branch_role(v_branch,array['branch_manager']) is distinct from true then
    raise exception 'FAIL: branch manager role check failed under authenticated JWT';
  end if;
  with changed as (
    update public.branches set name=name where id=v_branch returning id
  ) select count(*) into v_update_rows from changed;
  if v_update_rows <> 0 then
    raise exception 'FAIL: branch manager unexpectedly updated branch data';
  end if;
  if has_table_privilege(current_user,'private.branch_memberships','INSERT') then
    raise exception 'FAIL: branch manager can directly insert memberships';
  end if;
end;
$$;

reset role;
rollback;

select 'PASS: branch membership RPC, audit, role scoping, RLS read and write-deny checks' as result;
