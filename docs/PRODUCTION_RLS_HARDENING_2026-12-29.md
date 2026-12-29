# Production RLS hardening — 2026-12-29

## Scope
This migration applies only to Supabase Production project `hhqshslzoznwyprhjzia`.

- Preserve all existing business rows.
- Preserve the existing `app_user_roles` self-read policy.
- Require the database-backed `main_admin` role for all operational table access.
- Add the missing Main Admin policy to `public.farmers`.
- Keep the existing public read policy on `public.products`; restrict product writes to Main Admin.
- No Auth user, password, Storage object, business row, table, or column is created, updated, or deleted.

## Preflight evidence
- One confirmed Auth user and one `main_admin` role mapping.
- Six Branches, four Farmers, three Milk Collections and seven Farmer Payments.
- RLS enabled on all 20 Production public tables.
- Before this migration, the 17 operational-table policies allowed every authenticated user via `USING (true)`; `farmers` had RLS enabled but no policy.
- The Main Admin predicate was tested with transaction-scoped simulated claims: true for the mapped Main Admin, false for an unmapped identity. This is a policy-expression test, not a real browser JWT test.

## Apply and verify
1. Apply the migration only to Production project `hhqshslzoznwyprhjzia`.
2. Confirm the migration ledger records the version.
3. Re-run Supabase Security and Performance Advisors.
4. Run transaction-scoped role checks:
   - Main Admin: six Branches and four Farmers visible.
   - Unmapped authenticated identity: zero Branches and zero Farmers visible.
   - Anonymous: no access to operational tables.
5. Verify the production site still loads and the existing Main Admin can access Branch/Farmer records.

## Rollback
Use `supabase/rollbacks/20261229000100_production_main_admin_rls_hardening_v1_rollback.sql` only if the Main Admin is locked out and the migration must be reversed. The rollback deliberately restores the previous broad authenticated-user policies and is not a normal operating state.

## Release boundary
This migration does not deploy TEST 2 inventory, referral, tenant, staff, or offline features to Production. Those require separate schema parity and real-JWT/browser acceptance.
