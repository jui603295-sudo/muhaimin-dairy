# Feed / Agro / Veterinary Offline Transaction Queue — TEST 2

## Scope and safety boundary

This implementation is TEST-branch code only. It adds local pending storage and controlled replay for Feed, Agro, and Veterinary Purchase/Sale transactions. It does not enable offline writes for Milk Collection, payments, farmer ledger, finance, or other modules.

Production has not been changed. No PR merge or Production deployment is part of this work.

## Storage model

- Uses the existing IndexedDB database `muhaimin-milk-collection-queue`, upgraded from version 1 to version 2.
- Existing Milk Collection `pending` object store is retained.
- New `inventory_pending` object store uses `queue_key` as its primary key.
- Each record is scoped to the locally verified Main Admin user and includes module table, operation, stable record UUID, payload, queued timestamp, retry count, status, and last error.
- Passwords, access tokens, refresh tokens, and service-role keys are never stored in the queue.
- Local queue data is device-local, not an authoritative server record. Device screen lock and account protection remain necessary.

## Idempotency and replay

- Every new inventory transaction receives a client-generated UUID before its first network write.
- The same UUID is retained if a network timeout occurs after the server may already have committed the row.
- Replay runs in chronological order and only after the current browser session is confirmed by Supabase as `main_admin`.
- INSERT retries that return a primary-key conflict are reconciled by reading the existing row and comparing the submitted payload. A matching row is treated as already committed; a mismatch is marked `needs_review` and is never silently overwritten.
- UPDATE replay uses the same record ID and is safe to retry. Missing or mismatching records are held for review.
- The queue stops at the first unresolved error to preserve purchase-before-sale order and avoid silently skipping a dependency.
- Repeated edits to a locally queued new record preserve the original INSERT operation and replace only its pending payload.

## Stock and expiry safety

- Offline Purchase records may be queued.
- Offline Sale INSERT is allowed only when cached lot data exists and the cached remaining quantity, less other pending offline sales for the same product, is sufficient.
- Offline Sale UPDATE is intentionally blocked because authoritative FEFO reallocation and stock reconciliation cannot be confirmed offline.
- A queued Purchase is not treated as confirmed available stock until it syncs.
- Expiry, FEFO, quantity, and stock constraints remain enforced by the database triggers at replay time. A rejected replay is held for manual review; the app does not claim that it was saved.
- Pending offline transactions are not part of confirmed server lot totals until replay succeeds.

## Server-side inventory reconciliation

After online data loads, the Settings view compares each module's persisted purchase and sale quantities with lot received/remaining quantities and sale allocations. It also checks Total Amount against quantity × unit price and Due Amount against Total Amount − Paid Amount.

- The comparison is only marked verified when the required inventory tables loaded successfully and the browser is online.
- Offline cached data is explicitly marked NOT VERIFIED.
- Pending local queue rows are excluded from server reconciliation until replay succeeds.
- Any mismatch is surfaced as a warning; the app never auto-adjusts stock or financial records.
- Empty transaction tables are reported as having no transactions to reconcile, not as proof of populated-ledger correctness.

## User-visible status and retry

- Settings shows the number of pending Inventory Queue items and the number requiring review.
- The existing retry action and browser online event both attempt Milk Collection and Inventory queue replay.
- On successful replay, the app refreshes server data.
- If IndexedDB storage fails, the form reports the failure rather than claiming local persistence.
- Queue items are retained until the server confirms success or an idempotent matching row is verified.

## Automated coverage

The inventory lot/batch test suite checks:
- IndexedDB v2 and the separate inventory store.
- All six Feed/Agro/Veterinary purchase and sale table mappings.
- Stable client UUIDs and offline queue persistence.
- Main Admin role verification before replay.
- Duplicate-ID reconciliation and conflict hold behavior.
- Pending queue status display.
- Offline sale stock reservation and offline sale-edit guard.
- Startup, manual retry, and online-event replay hooks.

## Acceptance still required

1. Run GitHub Actions regression suite and inspect the result.
2. Perform real-device TEST 2 offline checks: queue a Purchase, queue a Sale only within cached available lots, close/reopen the PWA, restore pending rows, reconnect, and verify server rows/lot allocations.
3. Simulate a lost response after successful server commit and confirm retry does not create a duplicate.
4. Verify insufficient/expired stock remains held for review and does not appear as a confirmed transaction.
5. Verify another user cannot view or replay the first user's local queue.
6. Complete real browser Main Admin JWT acceptance separately. The Browser/Auth workflow requires protected repository secrets `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD`; missing secrets mean NOT RUN, never PASS.

## Known limits

- IndexedDB is local browser storage, not encrypted application-level storage.
- Clearing browser data or losing the device can remove unsynced transactions; this is not a substitute for backup.
- Staff/branch-level queue authorization is not implemented. Replay is Main Admin only.
- Main Admin Conflict Review UI is implemented: it compares the local queued payload with the current server snapshot, permits copying the local payload, or discarding only the local pending copy after rechecking the server row. It does not overwrite the server row or perform automatic merge. Real-browser acceptance of this UI remains pending.
- Offline sale edits are blocked by design.
- This feature does not complete offline synchronization for all app modules.


## 2026-12-29 Purchase edit integrity follow-up — TEST 2

A direct TEST 2 catalog review found that the pre-existing `prevent_stock_purchase_underflow()` BEFORE trigger subtracted the old purchase quantity but did not add the new quantity during same-product UPDATE. Because PostgreSQL's BEFORE trigger query still sees the old stored row, this could incorrectly reject a valid purchase quantity increase after sales.

Two TEST 2 migrations were applied and committed:

- `20261229074453_inventory_purchase_update_consistency_v2`: corrects purchase stock arithmetic for same-product quantity updates and product changes; preserves deterministic product advisory locks; blocks changing a purchase's product after any quantity from its lot has been allocated; rejects non-positive purchase quantity.
- `20261229074558_feed_transaction_product_required_v1`: makes Feed Purchase/Sale `product_id` NOT NULL, matching Agro/Veterinary and the UI requirement. TEST 2 preflight confirmed both Feed transaction tables had zero rows and zero NULL product IDs before this constraint was applied.

**Direct TEST 2 rollback evidence:** one transaction tested all three modules. For each module, a purchase of 10 followed by a sale of 3 created an expected remaining lot of 7; changing the purchase product was rejected; lowering the purchase quantity below sold quantity was rejected; increasing purchase quantity to 12 succeeded and updated remaining lot quantity to 9. The complete fixture transaction was rolled back. A separate TEST 2 rollback test confirmed Feed Purchase and Sale reject a missing product. Follow-up read-only checks found zero temporary test products and purchases.

**GitHub:** static validation run `52475576199` succeeded on head `d4c766bc84ca027de5fda901453bf0e0e0642b89`. This validates the repository's static regression suite; the direct SQL rollback tests above are separate TEST 2 database evidence.

**Still blocked:** Browser/Auth E2E reaches the Vercel Preview protection redirect (`vercel.com/login`) even though TEST2 credentials, Playwright and Chromium are configured. Real browser JWT acceptance remains NOT VERIFIED. Vercel access must be restored through the authorized project/team connection; do not weaken or bypass Deployment Protection.


## 2026-12-29 Branch-wise Inventory Architecture — TEST 2

The first branch-aware inventory slice is now applied to TEST 2 and committed to PR #92. It covers Feed, Agro and Veterinary purchases, sales, lots, allocations, branch authorization, Main Admin membership management, and branch-aware UI stock summaries.

### Database and transaction integrity

- Migrations:
  - `20261229075238_branch_wise_inventory_architecture_v1`: adds NOT NULL `branch_id` to all 12 purchase/sale/lot/allocation tables. It fails closed if any existing inventory rows need an explicit branch backfill.
  - `20261229075314_branch_inventory_security_indexes_v1`: consolidates branch RLS policies and adds indexes for composite foreign keys.
  - `20261229075529_branch_membership_admin_rpc_v1`: exposes Main Admin-only list/assign/revoke RPCs backed by the existing audited private membership functions.
  - `20261229075653_branch_membership_rpc_invoker_hardening_v1`: keeps public membership RPC wrappers SECURITY INVOKER and the authorization check in private Main Admin-only routines.
  - `20261229075711_branch_membership_email_cast_v1`: corrects the registered-user email return type used by Branch Access lookup.
- Composite foreign keys enforce that a lot belongs to the same branch as its purchase, and each sale allocation belongs to the same branch as both its sale and lot.
- Oversell and FEFO allocation now lock and calculate by `branch_id + product_id`; expired/FEFO lot selection is restricted to the selected branch.
- Purchase/sale branch transfers are rejected. Use an audited reversal and a new transaction instead of moving historical stock between branches.
- Purchase product/branch edits after allocated sales remain protected by the lot allocation checks.
- Branch Manager can create/update purchases and sales only in assigned active branches. Branch Manager, Accountant and Viewer can read their branch's transactions/lots/allocations. Product catalog reads are available to active branch members; product writes remain Main Admin-only. Collection Staff can read product catalog but has no inventory transaction write permission.
- Main Admin retains full transaction access. Branch membership changes use audited RPCs, not direct private-table access.

### UI integration

- All six Feed/Agro/Veterinary Purchase and Sale forms require a Branch selection.
- Edit forms restore the saved branch; transaction ledgers show the branch.
- Stock totals, lot ledgers, lot allocation totals, offline sale stock reservation, and client-side reconciliation group by branch and product. Cross-branch stock is never added together.
- Branch page includes a Main Admin-only Branch Access panel. Main Admin can assign a registered user by exact email to a branch and choose Branch Manager, Accountant, Collection Staff or Viewer; active membership can be revoked. Assignment/revocation is recorded by the existing membership audit function.
- Offline Inventory queue payloads and cached stock reservation now include branch identity. Offline replay is still Main Admin-only; branch staff offline replay is NOT IMPLEMENTED/NOT ACCEPTED.

### Direct TEST 2 evidence

- Applied all three migrations to TEST 2 only.
- `supabase/tests/branch_wise_inventory_test2.sql` executed successfully inside a rollback transaction. For each module, two branches each received 10 units of the same product; Branch A sold 7 and Branch B sold 4. Remaining lot quantities were independently 3 and 6. An additional 4-unit sale in Branch A was rejected; a purchase branch transfer was rejected. All fixtures were rolled back.
- `supabase/tests/branch_inventory_rls_test2.sql` executed successfully inside a rollback transaction using temporary Auth users and simulated authenticated JWT claims. A Branch Manager could read/write assigned-branch records and was denied sibling-branch purchase/sale writes. A Viewer could read assigned-branch purchases and was denied purchase writes. All fixtures were rolled back.
- Post-test read-only checks confirmed the original TEST 2 branch count remained 1, membership count remained 0, and all 12 inventory purchase/sale/lot/allocation tables remained empty.
- Supabase Security Advisor no longer reports the new branch-transfer trigger function as publicly executable. Remaining Security Advisor findings are pre-existing: `private.tenant_invitations` has RLS enabled with no policies, and leaked-password protection is disabled.
- Performance Advisor no longer reports unindexed foreign keys for the new composite inventory constraints. Existing unused-index notices and multiple-policy notices on unrelated Branch/Farmer/Milk/Referral tables remain outside this inventory change.

### Remaining acceptance gates

1. GitHub static validation must pass on the final branch head, including the expanded inventory UI/RLS tests.
2. Browser/Auth E2E is still blocked by Vercel Deployment Protection redirecting to `vercel.com/login`; real browser JWT acceptance is NOT VERIFIED. Do not bypass protection.
3. TEST 2 currently has only one persisted branch and zero branch memberships. The two-branch SQL fixtures were temporary and rolled back. A real branch-user account must be assigned by Main Admin and tested through the actual app/Preview before staff access is accepted.
4. Real-device responsive/mobile, offline restart/replay, lost-response idempotency and recovery tests remain pending. Branch staff offline replay remains disabled.
5. PR #92 remains open/unmerged. Production and TEST1 were not modified.


### Branch Access RPC hardening follow-up — TEST 2

- Added a Main Admin-only Branch Access panel to the Branch page. It resolves a registered user by exact email, assigns one of the four branch roles, lists active/revoked memberships, and revokes access through audited database routines.
- Added public RPC wrappers with SECURITY INVOKER. Auth-user lookup and private membership operations stay in the private schema behind SECURITY DEFINER functions that independently check the caller's database-backed Main Admin role.
- Security Advisor after hardening: no public SECURITY DEFINER branch membership RPC warnings. Only the pre-existing private tenant-invitations no-policy INFO and Auth leaked-password-protection WARN remain.
- `supabase/tests/branch_membership_admin_rpc_test2.sql` executed successfully in a rollback transaction: assign by email, list active membership, revoke, and verify revoked status. No fixture persisted.
- A first direct RPC test exposed a varchar-to-text return mismatch in the email field; it was corrected in `20261229075711_branch_membership_email_cast_v1`, then the complete RPC rollback test passed.




## 2026-12-29 Supabase migration lineage reconciliation

A read-only comparison of TEST 2 `supabase_migrations.schema_migrations` with the PR #92 repository tree found migration filename/version drift. The following 11 inventory/branch migration files were renamed to the exact version/name pairs already recorded as applied in TEST 2:

- Inventory lot foundation, FEFO trigger, purchase guard, internal trigger privilege, lot read policy, and lot audit migrations (TEST 2 versions `20261128002223`, `20261128002252`, `20261128002310`, `20261128002711`, `20261128003016`, `20261128003304`).
- Branch inventory, branch security indexes, membership RPC, invoker hardening, and email-cast migrations (TEST 2 versions `20261229075238`, `20261229075314`, `20261229075529`, `20261229075653`, `20261229075711`).

The tenant-context resolver migration filename was also aligned with its recorded TEST 2 version/name pair `20261108234457_202611090001_test2_tenant_context_resolver_v1`.

**Remaining lineage gap:** the read-only comparison found 39 applied TEST 2 migrations but only 30 migration files in this repository branch. After filename reconciliation, 21 applied migration version/name pairs still have no exact matching repository file. One additional repository file, `20261128010000_branch_membership_authorization_v1.sql`, is not listed as applied in TEST 2 even though the branch membership objects currently exist; its provenance and idempotency must be reviewed before any push. Do not run `supabase db push`, replay migrations, or reset the project until the missing applied migration sources and the pending membership migration are reconciled against database history. This is a migration-source completeness issue, not evidence that current TEST 2 schema objects are absent.

### 2026-12-29 Branch-wise inventory integration follow-up

- Re-inspected the live TEST 2 schema before changing it. All 12 Feed/Agro/Veterinary purchase, sale, lot and allocation tables already have non-null branch_id; branch foreign keys and composite sale/lot/allocation branch constraints are present. No duplicate branch-column migration was added.
- RLS is enabled on all 12 inventory transaction/lot/allocation tables. The current policy set contains branch-scoped reads and writes for purchases/sales, Main Admin-only deletes, and branch-scoped reads for lots/allocations. Trigger-only lot/allocation writes remain protected behind internal trigger functions; direct anon and authenticated EXECUTE is false for the inspected trigger functions.
- Verified database function logic: oversell prevention sums purchases/sales by both product_id and branch_id; FEFO allocation selects only lots for the sale's branch/product and rejects insufficient non-expired stock; allocation trigger checks sale, lot and allocation branch/product consistency; purchase/sale branch changes are rejected.
- Fixed the remaining Feed UI validation gap in index.html: Feed Purchase and Sale handlers now reject a missing branch before constructing/saving the transaction. Both payloads continue to include the selected branch_id. Branch selectors are populated from the loaded branch list.
- Added supabase/tests/branchwise_inventory_isolation_test2.sql. Executed its equivalent direct TEST 2 rollback test across Feed, Agro and Veterinary: each module received 10 units into Branch A; a sale from empty Branch B was rejected; a 4-unit sale in Branch A succeeded; remaining lot quantity was 6 and the allocation was recorded against Branch A. The transaction was rolled back.
- Post-rollback verification found zero temporary branches and zero temporary products/purchases. No test fixture persisted.
- TEST 2 has zero persisted rows in the 12 inventory purchase/sale/lot/allocation tables at the time of this check. The current private branch-membership table also has zero rows, so real staff JWT access remains unproven despite the policies being present.
- Browser/Auth workflow 52475724839 completed with failure at the browser step. Diagnostics show HTTP 200 but final URL vercel.com/login, title Login – Vercel, and no TEST2 banner; credentials preflight and Chromium installation succeeded. This is a Vercel Deployment Protection access blocker, not a successful app/JWT test. Do not bypass protection.

### Branch RLS and Offline Queue branch identity hardening

- Executed a rollback-only TEST 2 authorization test with a temporary Auth user, a branch_manager membership for Branch A, and two branches. Under SET LOCAL ROLE authenticated plus request.jwt.claim.sub/request.jwt.claim.role, Feed, Agro and Veterinary each allowed a purchase in the assigned branch, rejected purchase INSERT into an unassigned branch, and hid rows belonging to the unassigned branch. All fixtures rolled back.
- Added the repeatable SQL test at supabase/tests/branch_inventory_rls_jwt_test2.sql. This is a simulated authenticated PostgreSQL JWT-claims test; it is not a real sign-in/browser JWT test.
- Hardened the IndexedDB Inventory Queue envelope: every queued transaction now stores branch_id separately from payload; missing branch identity is rejected; a changed branch on an existing queued record is rejected; replay marks missing/mismatched envelope and payload branch IDs as needs_review instead of sending them to the API.
- Offline replay remains restricted to verified Main Admin sessions in the current implementation. Branch staff offline replay is not enabled or claimed; it requires the branch membership/auth model and a real user JWT browser test.
- Static workflow run 52478470635 passed before the latest Queue branch-envelope change. New commits eee7a1f and 76cffe1 require fresh CI before their changes can be considered validated.
- The Browser/Auth workflow 52478470804 completed with failure: TEST 2 browser request was redirected to Vercel login. This does not establish real app login or live JWT access.
