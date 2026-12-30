-- TEST2: make quality approval the authoritative acceptance state.
-- Pending/retest/quarantine/rejected milk must never default to accepted.
alter table public.milk_collections
  alter column accepted set default false;

alter table public.milk_collections
  drop constraint if exists milk_collections_acceptance_consistency_v1;

alter table public.milk_collections
  add constraint milk_collections_acceptance_consistency_v1
  check (accepted = (quality_status = 'Accepted')) not valid;

alter table public.milk_collections
  validate constraint milk_collections_acceptance_consistency_v1;
