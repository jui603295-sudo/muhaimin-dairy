-- Run only against TEST2. All fixture rows are rolled back.
begin;
do $$
declare
  v_branch_id uuid;
  v_default_accepted boolean;
begin
  select id into v_branch_id from public.branches order by created_at nulls last limit 1;
  if v_branch_id is null then
    raise exception 'TEST2 acceptance test requires an existing branch fixture';
  end if;

  insert into public.milk_collections (branch_id, liters, quality_status)
  values (v_branch_id, 1, 'Pending')
  returning accepted into v_default_accepted;
  if v_default_accepted is distinct from false then
    raise exception 'Pending collection default must be accepted=false';
  end if;

  begin
    insert into public.milk_collections (branch_id, liters, accepted, quality_status)
    values (v_branch_id, 1, true, 'Pending');
    raise exception 'Expected check violation for accepted=true + Pending';
  exception when check_violation then
    null;
  end;

  begin
    insert into public.milk_collections (branch_id, liters, accepted, quality_status)
    values (v_branch_id, 1, false, 'Accepted');
    raise exception 'Expected check violation for accepted=false + Accepted';
  exception when check_violation then
    null;
  end;

  insert into public.milk_collections (branch_id, liters, accepted, quality_status)
  values (v_branch_id, 1, true, 'Accepted');
end;
$$;
rollback;
