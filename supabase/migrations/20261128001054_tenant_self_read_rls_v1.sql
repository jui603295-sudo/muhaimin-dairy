-- Tenant self-read RLS policies (TEST 2 rollout).
-- Authenticated users may read only their own membership row.
-- Tenant metadata is visible only to users with an active membership.
-- No client-side INSERT/UPDATE/DELETE permissions are added.
create policy tenant_memberships_select_self
on private.tenant_memberships
for select
to authenticated
using (user_id = (select auth.uid()));

create policy tenants_select_active_member
on private.tenants
for select
to authenticated
using (
  exists (
    select 1
    from private.tenant_memberships tm
    where tm.tenant_id = tenants.id
      and tm.user_id = (select auth.uid())
      and tm.status = 'active'
  )
);
