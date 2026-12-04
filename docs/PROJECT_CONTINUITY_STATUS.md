# মুহাইমিন ডেইরি — প্রকল্পের সমন্বিত ধারাবাহিকতা ও বর্তমান অবস্থা

**Last verified:** 2026-12-05  
**Repository:** https://github.com/jui603295-sudo/muhaimin-dairy  
**Current integration PR:** #92 — TEST 2 Feed / Agro / Veterinary workflows  
**Current PR head:** `91db74b6adebf4ae06915e945744647bc4156b2a`  
**Environment boundary:** TEST 2 only. Production must remain unchanged.

এই নথি প্রকল্পের বর্তমান যাচাইকৃত অবস্থা, কাজের নথি, প্রমাণ, অসম্পূর্ণ গ্রহণযোগ্যতা পরীক্ষা এবং পরবর্তী নির্ভরতা এক জায়গায় নির্দেশ করে। এটি কোনো ফিচারকে শুধু কোড লেখা বা Static CI পাসের কারণে সম্পূর্ণ ঘোষণা করে না। বিস্তারিত প্রযুক্তিগত নকশা নিজ নিজ নথিতেই থাকবে; এই নথি তাদের সমন্বিত সূচি ও বর্তমান gate।

## 1. অপরিবর্তনীয় উন্নয়ন ও নিরাপত্তা নীতি

- একমাত্র GitHub repository: `jui603295-sudo/muhaimin-dairy`।
- সব চলমান পরিবর্তন TEST 2 branch/Preview-এ সীমাবদ্ধ।
- Production Supabase ref `hhqshslzoznwyprhjzia`-তে SQL, schema, data বা settings পরিবর্তন করা যাবে না।
- TEST 2 Supabase ref: `wpomsmvzylrembojdsxd`।
- কোনো কার্যকর ফিচার সরানো/প্রতিস্থাপন নয়; focused, backward-compatible change অগ্রাধিকার।
- PR merge, Production deploy বা live migration-এর আগে প্রমাণসহ আলাদা স্পষ্ট অনুমোদন আবশ্যক।
- কোনো secret, password, OTP, access token বা service-role key source code, issue, chat বা log-এ রাখা যাবে না।
- AI হবে পরামর্শ/বিশ্লেষণ সহায়ক; অর্থপ্রদান, অনুমোদন, কর্মী-অধিকার বা গুরুত্বপূর্ণ হিসাবের সিদ্ধান্ত নিজে কার্যকর করবে না।
- প্রতিটি কাজের অবস্থা আলাদা করে লিখতে হবে: PLANNED / IN PROGRESS / CODE COMPLETE / TEST PASSED / LOCKED / BLOCKED। Static validation-কে real browser, JWT, RLS বা device acceptance হিসেবে দেখানো যাবে না।

## 2. বর্তমান integration snapshot

| Area | Current evidence | Status | Remaining acceptance |
|---|---|---|---|
| App source and static regression | Validation workflow #428, head SHA above, conclusion success | TEST PASSED (static only) | Real browser/device and backend acceptance remain separate |
| Feed / Agro / Veterinary purchase, sale, lot and FEFO | PR #92 implementation and SQL rollback/concurrency tests documented | CODE COMPLETE / SQL TESTED | Real browser Main Admin JWT; populated-ledger reconciliation |
| Inventory offline queue | IndexedDB v2, stable UUID, Main Admin replay guard, conflict hold/review, server reconciliation | CODE COMPLETE (TEST 2 branch) | Real device close/reopen, offline replay, lost-response duplicate test |
| Lot/allocation RLS and audit | TEST 2 SQL tests and grants/policies documented | SQL TESTED | Real browser JWT acceptance |
| Branch membership authorization | TEST 2 transaction tests for assignment/revoke, audit, branch isolation and write denial | SQL TESTED | Staff real JWT, tenant ownership mapping and operational role acceptance |
| Tenant ownership | Foundation and compatibility map exist | IN PROGRESS | T1–T6 mapping/preflight; stop if ownership mapping is ambiguous |
| Browser/Auth Main Admin E2E | Run #95, attempt 6, preflight failed because both required secrets were empty; browser steps skipped | BLOCKED / NOT RUN | Repository owner adds the two TEST 2 secrets, then a new run must execute |
| Staff/non-admin authorization E2E | Not established by Main Admin run | NOT RUN | Real staff JWT and branch-scoped access tests |
| Production release | No approval or release evidence | NOT AUTHORIZED | All release gates, recovery evidence and explicit approval |

### Latest CI evidence

- **Validation #428:** `46097950566` — success on `91db74b6adebf4ae06915e945744647bc4156b2a`. This is static/regression evidence only.
- **Browser/Auth #95:** `46097950587`, attempt 6 — failure at credential preflight. The log reported both `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` empty. Playwright install, Chromium install and real browser/JWT checks were skipped. This is NOT RUN, not an application-code failure and not a test PASS.
- **PR #92:** open, Draft, unmerged. Mergeable=true is GitHub metadata, not release approval.

## 3. Single next dependency — Main Admin browser/JWT

A repository owner must add these exact **Repository Secrets** for the existing TEST 2 Main Admin account only:

- `TEST2_MAIN_ADMIN_EMAIL`
- `TEST2_MAIN_ADMIN_PASSWORD`

GitHub path: Repository → Settings → Secrets and variables → Actions → Secrets → New repository secret.

Do not use a Production account. Do not send the values to anyone or commit them. After both secrets are added, run the workflow **TEST 2 Browser and Authenticated JWT** using the workflow page:

https://github.com/jui603295-sudo/muhaimin-dairy/actions/workflows/test2-browser-auth.yml

A new successful workflow must show that the browser session resolves as `main_admin`, can read the six lot/allocation tables, renders the three lot ledgers and batch fields, reads the server audit viewer, and has no page-level JavaScript errors. The harness is read-only.

Until then, do not repeatedly rerun the workflow: the same missing-secret preflight will block it again.

## 4. Consolidated workstream index

| Workstream | Primary document / implementation | Current boundary |
|---|---|---|
| Overall requirements, release gate and evidence vocabulary | `docs/MASTER_CHECKLIST.md`, `docs/DEVELOPMENT_POLICY.md` | Master checklist remains the requirements ledger; this file is the current project snapshot |
| Feed / Agro / Veterinary architecture | `docs/FEED_AGRO_VETERINARY_ARCHITECTURE_V1.md` | TEST 2 branch; PR #92 |
| Inventory offline queue and reconciliation | `docs/INVENTORY_OFFLINE_QUEUE_TEST2.md` | Feed/Agro/Vet Purchase/Sale only; not whole-app offline completion |
| Browser and Main Admin JWT | `docs/TEST2_INVENTORY_BROWSER_AUTH_RUNBOOK.md`, `scripts/test2-inventory-browser-auth.cjs`, `.github/workflows/test2-browser-auth.yml` | Blocked until owner configures secrets |
| Branch membership and branch-scoped access | `docs/TEST2_BRANCH_MEMBERSHIP_AUTHORIZATION.md` | SQL foundation tested; staff JWT and tenant cutover remain open |
| Tenant ownership mapping | `docs/TENANT_OWNERSHIP_COMPATIBILITY_MAP.md`, tenant migrations and tests under `supabase/` | Do not perform tenant cutover while any ownership mapping is ambiguous |
| Auth / Storage / Branch / Farmer evidence | `docs/TEST2_AUTH_STORAGE_EVIDENCE.md` | Keep real sign-in, private storage readback and record save/edit/reload evidence separate |
| Milk Collection acceptance | `docs/MILK_COLLECTION_V3_TEST_RUNBOOK.md`, `docs/MILK_COLLECTION_TEST_EVIDENCE_TEMPLATE.md`, related SQL preflight | Separate acceptance stream; do not infer from inventory CI |
| Customer Portal and referral | `docs/REFERRAL_REWARD_ARCHITECTURE_V1.md`, `docs/REFERRAL_REWARD_TEST2_SCHEMA_ASSESSMENT.md` and customer architecture branches | Architecture/design only unless implementation and acceptance evidence explicitly say otherwise |
| Device roles and login | `docs/10-device-login-and-roles.md` | Real role/JWT proof required; SQL claim simulation is not a substitute |
| Security findings | `docs/security-audit-findings-2026-10-17.md` plus latest TEST 2 advisor checks | Recheck before release; do not silently treat known warnings as resolved |

## 5. PR #92 implementation summary and limits

PR #92 currently contains the TEST 2 Feed, Agro and Veterinary work: purchase batch/manufacture/expiry fields; lot ledgers; FEFO allocation; purchase/sale edit safeguards; audit triggers and audit viewer; internal trigger function privilege restrictions; offline queue with stable UUID/idempotency and conflict review; server-side quantity/amount reconciliation; and branch-membership authorization foundation.

Evidence recorded in the PR includes SQL rollback tests, lot/allocation RLS/grant checks, audit-trigger tests, and concurrent oversell tests in all three modules. The six purchase/sale financial tables were empty during the amount-mismatch check, so that check is not populated-ledger proof.

Important limits:
- IndexedDB is device-local browser storage, not a backup or app-level encrypted vault.
- Clearing browser data or losing a device can remove unsynced queue entries.
- Staff/branch offline replay is disabled; replay is Main Admin only.
- Offline queue scope is Feed/Agro/Veterinary Purchase and Sale, not all modules.
- Offline Sale UPDATE is blocked pending online FEFO/stock revalidation.
- Empty-table checks do not prove populated-ledger reconciliation.
- Current branch membership authorization is not final multi-tenant authorization; operational Branch rows do not yet have the final tenant ownership cutover.

## 6. Ordered next-work plan

1. **Unblock Main Admin browser/JWT:** owner configures both TEST 2 secrets; execute a fresh workflow and inspect its real logs.
2. **Resolve any real-browser failures:** fix only demonstrated defects, keep read-only test behavior, rerun the failed test and affected regression checks.
3. **Real-device offline acceptance:** test queue persistence across PWA close/reopen, Purchase/Sale replay, lost-response retry, duplicate prevention, expired/insufficient stock hold, and per-user queue isolation.
4. **Populated-ledger reconciliation:** use approved TEST 2 fixtures, reconcile purchase quantities, lot received/remaining values, sale allocations, totals and dues; clean fixtures safely after evidence.
5. **Staff/branch real JWT:** prove assigned vs unassigned branch visibility and denied writes for each permitted role; do not enable staff offline replay before this passes.
6. **Tenant mapping gate:** complete T1–T6 ownership map and preflight; stop rather than guess any ambiguous historical row.
7. **Cross-module integration audit:** verify module navigation, shared identity, reports, finance boundaries, audit, settings and backup behavior without removing working functionality.
8. **Release readiness:** restore drill, backup evidence, security review, monitoring/incident plan, migration/rollback plan, customer smoke test, explicit approval. Only then consider PR merge or Production release.

## 7. Evidence record format

For every new task, record:

- **What:** requirement ID, module and exact behavior.
- **How:** branch/commit, files, TEST 2 migration or workflow and test method.
- **Proof:** run URL, SQL output summary, screenshot/log reference, record counts and expected-vs-actual result.
- **Retest timing:** after code/schema changes, after a failed gate is fixed, and before release.
- **Status:** one of the policy status values; include residual risk and blocker.

## 8. Current decision

**Continue TEST 2 work; keep PR #92 Draft/open/unmerged; do not change Production.** The immediate external dependency is repository-owner configuration of the two protected TEST 2 secrets. Work that does not require those credentials can continue on isolated TEST 2 branches, but no real browser/JWT, staff access, populated-ledger or device acceptance may be claimed until actually executed.
