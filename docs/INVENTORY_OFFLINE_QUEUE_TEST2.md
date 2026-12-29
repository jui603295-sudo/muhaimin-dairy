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
