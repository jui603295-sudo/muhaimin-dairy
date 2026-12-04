# TEST 2 Branch Membership Authorization

## Scope and current limitations

This is the branch-scoped authorization foundation for the existing single-business TEST 2 schema. The operational branches table does not yet contain tenant_id; therefore this implementation is **not** the final multi-tenant authorization cutover and must not be promoted to Production as such.

Existing Main Admin policies remain in place. Branch membership adds only scoped SELECT access; it does not grant operational writes or enable staff offline queue replay.

## Roles

| Role | Branch / Farmer / Milk Collection reads | Farmer Payment reads | Operational writes |
|---|---:|---:|---:|
| branch_manager | Yes, assigned branches | Yes | No |
| collection_staff | Yes, assigned branches | No | No |
| accountant | Yes, assigned branches | Yes | No |
| viewer | Yes, assigned branches | No | No |

Main Admin retains the existing platform-level access and is the only role allowed to assign or revoke branch memberships.

## Database objects

- private.branch_memberships: one current membership per branch/user, role and status constrained.
- private.branch_membership_audit: append-only record of assignment, role update, and revocation.
- private.user_has_branch_role(uuid,text[]): RLS helper bound to auth.uid().
- public.assign_branch_member(uuid,uuid,text): SECURITY INVOKER Data API wrapper; private routine verifies authenticated identity and private.current_app_role() = 'main_admin'.
- public.revoke_branch_member(uuid,uuid): same guard and audit behavior.

Direct client INSERT, UPDATE, and DELETE on membership tables are revoked. anon cannot execute either administrative RPC. Public wrappers are SECURITY INVOKER; privileged logic is isolated in private SECURITY DEFINER functions with an empty search path.

## RPC contract

After a real authenticated Main Admin session is established, the browser may call:

- supabase.rpc('assign_branch_member', { p_branch_id, p_user_id, p_role })
- supabase.rpc('revoke_branch_member', { p_branch_id, p_user_id })

Allowed p_role values: branch_manager, collection_staff, accountant, viewer.

The app UI does not yet expose these calls. Until a dedicated Staff/Branch screen is built and real staff JWTs pass E2E, do not assign production staff through ad-hoc SQL or the browser console.

## TEST 2 verification

Run supabase/tests/branch_membership_authorization.sql only against TEST 2. It uses a transaction and rolls back temporary branch, membership, role and audit fixtures. It checks:
- Main Admin assignment and revoke RPCs.
- Atomic membership audit.
- No anonymous RPC execution.
- No direct client membership writes.
- Role isolation and unassigned-branch denial.
- Branch-scoped RLS reads for the assigned branch.
- Operational branch update denial for branch users.

The verified TEST 2 run returned:
PASS: branch membership assignment/revoke, audit, scoped RLS read, and write-deny checks

## Release gates still open

1. Real Main Admin browser JWT test, including Conflict Review.
2. Real non-admin staff JWT test with at least two branches and two staff identities.
3. Tenant ownership cutover: add and backfill tenant_id only after complete compatibility and cross-table integrity checks.
4. Staff UI for invitation/assignment, role change, suspension and revoke, with confirmation and audit display.
5. Only after the above: evaluate branch-scoped operational write permissions and offline queue replay; do not enable by default.
