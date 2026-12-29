# মুহাইমিন ডেইরি — প্রকল্পের সমন্বিত ধারাবাহিকতা ও বর্তমান অবস্থা

**Last verified:** 2026-12-29 (live ecosystem and TEST 2 schema/security snapshot)  
**Repository:** https://github.com/jui603295-sudo/muhaimin-dairy  
**Current integration PR:** #92 — TEST 2 Feed / Agro / Veterinary workflows  
**Current PR head:** see the live PR #92 commit list; audit integration commit `35c6b834f8974986a5990ced35d0cff4af9dcd60`.  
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

- **Validation #459:** `52421383438` — success on `c9b1b17fa8f351598a487c3cd2c755b379a687a9` (pre-audit baseline).
- **Validation after audit merge:** `52424261321` — success on `35c6b834f8974986a5990ced35d0cff4af9dcd60`; all listed static HTML/JS, PWA, Branch/Farmer, Storage, inventory lot/batch, branch-membership and browser-harness syntax checks passed.
- **Browser/Auth run:** `52424261320` — failed at credential preflight on `35c6b834f8974986a5990ced35d0cff4af9dcd60`. Both `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` were empty; Playwright, Chromium and real browser/JWT steps were skipped. This is BLOCKED / NOT RUN, not PASS.
- **Documentation audit:** PR #94 merged into the TEST 2 inventory branch as commit `35c6b834f8974986a5990ced35d0cff4af9dcd60`. New audit register: `docs/MASTER_ARCHITECTURE_AUDIT_RECOVERY_2026-12-29.md`.
- **PR #92:** remains open and Draft. No Production merge or deployment is authorized.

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


## 9. Open Pull Request inventory — repository-wide integration control

GitHub API snapshot checked 2026-12-05: **38 open PRs**. This count is a repository snapshot, not a statement that all 38 are independently mergeable or ready. The PR list contains multiple stacked base/head branches. Review and integrate by dependency, not by PR number or creation date. Never merge all open PRs as a batch.

### 9.1 Stacked dependency chains visible in PR metadata

- **Feed / Agro / Veterinary:** `#92 → #91 → #85 → #79 → main`. PR #92 targets the branch supplied by #91; #91 targets the branch supplied by #85; #85 targets the TEST 2 auth/client branch supplied by #79. Validate and integrate prerequisites in order, preserving TEST 2 boundary. #92 remains blocked by Main Admin real-browser/JWT acceptance.
- **Customer referral:** #88 targets the branch from #78; #78 targets `main`. Referral architecture #85 is a separate branch and is also a prerequisite in the inventory chain above. Do not assume #88 is ready merely because it is open.
- **Customer portal / module architecture:** #84 and #83 both target the TEST 2 auth/client branch from #79. Keep portal features OFF until implementation, access-control and acceptance gates pass.
- **Branch / Farmer address and GPS:** `#82 → #76 → #75 → #72 → #39 → main`; #77 also targets the #76 branch. #73 and #74 independently target the #39 address-cascade branch. This is a stacked series, not a set of independent main-branch changes.
- **Farmer address offline/runtime test chain:** `#71 → #70 → #69 → #68 → #67 → main`. PR #66, #65, #64, #63 and #62 each target main independently and may overlap in address-cascade behavior; compare diffs and tests before integrating.
- **Milk workspace:** #24 and #46 are based on different feature branches; verify whether their CSS/navigation/branding changes overlap before integration.
- **Other independent candidates:** #81, #48, #49, #51, #31, #37, #41 are based on main or a separate login branch; they still require fresh diff, CI, dependency and regression review.

### 9.2 Full open-PR index (snapshot)

| PR | Scope | Base branch | Head branch | Integration note |
|---|---|---|---|---|
| #92 | Feed/Agro/Veterinary schema-compatible workflows | `feat/feed-agro-veterinary-architecture-test2` | `fix/feed-agro-vet-business-workflows-2026-11-28` | Top of inventory stack; browser/JWT blocked |
| #91 | Feed/Agro/Veterinary architecture | `feat/referral-reward-architecture-test2` | `feat/feed-agro-veterinary-architecture-test2` | Parent of #92 |
| #89 | Platform architecture governance docs | `feat/referral-reward-architecture-test2` | `docs/platform-architecture-governance-v1` | Compare governance docs with consolidated architecture |
| #88 | TEST 2 referral/reward foundation | `db/test2-auth-storage-branch-farmer-v1` | `feat/customer-referral-reward-v1-test2` | Depends on #78 base |
| #87 | Bengali/English language switching | `test/test2-main-admin-auth-client-v1` | `fix/ui-english-language-coverage-test2` | Auth branch dependent; app-wide regression needed |
| #86 | Farmer original registration timestamp edit | `test/test2-main-admin-auth-client-v1` | `fix/farmer-edit-registration-time-prefill-test2` | Auth branch dependent |
| #85 | Referral/reward architecture docs | `test/test2-main-admin-auth-client-v1` | `feat/referral-reward-architecture-test2` | Parent base for #91 and #89 |
| #84 | Customer Portal foundation (features OFF) | `test/test2-main-admin-auth-client-v1` | `feat/customer-portal-foundation-v1` | Auth branch dependent; keep features OFF |
| #83 | Customer Module architecture docs | `test/test2-main-admin-auth-client-v1` | `feat/customer-module-architecture-v1` | Auth branch dependent |
| #82 | Branch/Farmer address cascade stabilization | `feat/branch-farmer-edit-update-2026-10-31` | `fix/address-cascade-branch-farmer-v2` | Parent chain #76 |
| #81 | False-positive Farmer save CI fix | `main` | `fix/ci-false-positive-farmer-handler-2026-11-06` | Independent base; verify tests are genuine |
| #79 | TEST 2 isolated preview routing | `main` | `test/test2-main-admin-auth-client-v1` | Auth/client foundation branch |
| #78 | TEST 2 Auth, private photo Storage, Branch/Farmer schema | `main` | `db/test2-auth-storage-branch-farmer-v1` | Base for #88 |
| #77 | Farmer GPS accuracy/freshness validation | `feat/branch-farmer-edit-update-2026-10-31` | `fix/farmer-gps-quality-revalidation-2026-10-31` | Parallel child of #76 |
| #76 | Branch/Farmer safe edit/update workflows | `fix/farmer-branch-gps-save-readback-2026-10-31` | `feat/branch-farmer-edit-update-2026-10-31` | Parent chain #82/#77 |
| #75 | Branch/Farmer GPS metadata persistence/readback | `test/branch-gps-runtime-hardening-2026-10-31` | `fix/farmer-branch-gps-save-readback-2026-10-31` | Parent of #76 |
| #74 | Bangladesh address cache/download schema validation | `feature/bangladesh-address-cascade-v1` | `fix/address-tree-schema-validation-2026-10-31` | Child of #39 |
| #73 | Bangladesh address cascade runtime test | `feature/bangladesh-address-cascade-v1` | `test/address-cascade-runtime-2026-10-31` | Child of #39 |
| #72 | Branch GPS capture/race runtime hardening | `feature/bangladesh-address-cascade-v1` | `test/branch-gps-runtime-hardening-2026-10-31` | Parent of #75 |
| #71 | Farmer read-only SQL diagnostics | `test/farmer-failed-save-retention-runtime-2026-10-31` | `test/farmer-readonly-sql-diagnostics-2026-10-31` | Top of #67–#70 test chain |
| #70 | Farmer failed-save form/photo retention runtime test | `test/farmer-address-picker-runtime-2026-10-31` | `test/farmer-failed-save-retention-runtime-2026-10-31` | Parent of #71 |
| #69 | Farmer address picker exhaustive runtime regression | `test/service-worker-runtime-harness-2026-10-31` | `test/farmer-address-picker-runtime-2026-10-31` | Parent of #70 |
| #68 | Service Worker runtime behavior tests | `fix/farmer-address-offline-cache-resilience-2026-10-31` | `test/service-worker-runtime-harness-2026-10-31` | Parent of #69 |
| #67 | Farmer address offline cache resilience | `main` | `fix/farmer-address-offline-cache-resilience-2026-10-31` | Parent of #68 |
| #66 | Farmer locality selection validation | `main` | `fix/farmer-manual-locality-submit-validation-2026-10-31` | Independent base; overlap review |
| #65 | Farmer duplicate locality picker options | `main` | `fix/farmer-address-duplicate-locality-options-2026-10-31` | Independent base; overlap review |
| #64 | Prevent stale manual locality save | `main` | `fix/farmer-manual-locality-stale-value-2026-10-31` | Independent base; overlap review |
| #63 | Farmer manual locality validation | `main` | `fix/farmer-manual-locality-validation-2026-10-31` | Independent base; overlap review |
| #62 | Clear stale address cascade values | `main` | `fix/farmer-address-cascade-reset-2026-10-31` | Independent base; overlap review |
| #51 | Read-only farmer-code uniqueness diagnostics | `main` | `test/farmer-duplicate-code-diagnostics-2026-10-31` | Independent diagnostics |
| #49 | Farmer module checklist/evidence docs | `main` | `docs/farmer-dev-checklist-register-2026-10-31` | Documentation; reconcile with master checklist |
| #48 | Read-only Farmer schema preflight for TEST | `main` | `test/farmer-schema-preflight-2026-10-31` | Draft diagnostics |
| #46 | Milk Center institution name | `fix/milk-workspace-horizontal-single-page-v1` | `fix/milk-center-brand-copy-2026-10-31` | Branding child; verify final approved copy |
| #41 | Feed top-company list and bilingual Feed module | `fix/login-js-syntax-2026-10-16` | `feature/feed-top10-bilingual-v1` | Older Feed UI; compare with #91/#92 |
| #39 | Bangladesh address cascade and branch GPS | `main` | `feature/bangladesh-address-cascade-v1` | Parent for address/GPS chain |
| #37 | Branch live GPS location setting | `main` | `feature/branch-live-location-v1` | Independent; verify consent, freshness and no background capture |
| #31 | Supabase environment isolation runtime tests | `fix/login-js-syntax-2026-10-16` | `test/supabase-env-isolation-runtime` | Login branch dependent; important TEST2/Production boundary |
| #24 | Milk Collection workspace single-page navigation | `fix/login-js-syntax-2026-10-16` | `fix/milk-workspace-single-active-page-v2` | Older Milk UI branch; verify against current workspace |

### 9.3 Integration policy for these 38 PRs

1. Do not merge by age, PR number, or GitHub's mergeable flag alone. A PR targeting another open PR's head branch must be integrated through its parent dependency first.
2. First establish the actual release/integration base and TEST 2 auth foundation; compare each PR's changed files and commit ancestry against the intended base.
3. For overlapping Farmer address/GPS and Milk workspace changes, choose one canonical implementation after diff/test review; port only missing non-conflicting fixes rather than merging duplicates.
4. For each candidate: inspect full diff, schema/migration effects, RLS/grants, environment routing, changed-file overlap, CI on the current head, and regression tests for existing working features.
5. Integrate in small, reversible TEST 2 steps. Re-run relevant CI after each integration. No Production SQL, deployment, bulk merge, or auto-merge.
6. Close a PR only after proving its changes are already included or superseded, documenting the replacement commit/PR, and obtaining explicit owner approval. Do not close or delete branches just to reduce the count.
7. This inventory records metadata and dependency relationships only; it does not claim every PR's code has been reviewed or tested. Older CI evidence must be rerun against the candidate integrated head before acceptance.


## Latest verification update — 2026-12-05

- PR #92 head commit: `83ba0769cddae7ffc631d96793e67497c5d527ef`.
- Validation workflow run #436 (run ID `47405589420`): **SUCCESS** on the above head commit. This is static validation only; it does not establish real-browser, JWT, RLS, device-offline, or populated-ledger acceptance.
- TEST 2 Browser/Auth workflow run #103 (run ID `47405589500`): **BLOCKED / NOT RUN** at the protected-credentials preflight. The workflow step `Check protected TEST 2 credentials are configured` failed; Playwright dependency install, Chromium install, and read-only browser/JWT checks were skipped.
- Required owner action remains: add repository Actions secrets `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` for a dedicated TEST 2 Main Admin account, then rerun `.github/workflows/test2-browser-auth.yml`. Never share these values in chat or commit them to the repository; do not use Production credentials.
- PR #92 remains Draft, Open, and Unmerged. No application/database changes, PR merge, or Production deployment were performed as part of this verification update.


## Dependency and mergeability audit — 2026-12-05

Read-only GitHub compare audit was performed for the principal integration branches. These are branch ancestry/diff observations, not merge approval:

- PR #92 targets the PR #91 architecture branch. Its compare reports 90 commits ahead and 0 behind; its 22-file diff includes `index.html`, validation/browser workflows, inventory and branch-membership migrations, tests, and project documentation. Treat it as a stacked integration candidate, not a standalone main-branch merge.
- PR #91 compares as 4 commits ahead / 1 behind its referral-architecture base. It adds the Feed/Agro/Veterinary architecture document and TEST 2 preflight SQL test. Recheck its base and full ancestry before any merge.
- PR #79 compares against `main` as diverged (66 ahead / 56 behind) and changes `index.html`, `validate-app.yml`, and TEST 2 migrations/tests. It must not be merged based on its old branch snapshot; first reconcile against the current intended integration base and re-run all gates.
- PR #78 compares against `main` as diverged (3 ahead / 1 behind) and adds TEST 2 Auth/Storage/Branch/Farmer migration plus workflow changes. Schema preflight and actual TEST 2 browser acceptance remain required.
- PR #82 compares against its Branch/Farmer edit parent as diverged (4 ahead / 1 behind), with changes to `index.html` and `validate-app.yml`; rebase/reconciliation and regression validation are required.
- PR #76 is 28 commits ahead of its declared parent and changes `index.html`, workflow and edit-interaction tests. PR #75 is 4 commits ahead of its declared parent and also changes `index.html` and workflow. Preserve their declared sequence; do not flatten or merge out of order.
- PR #39 compares against `main` as diverged (3 ahead / 56 behind), touching `index.html` and a GPS migration. It requires current-main reconciliation before it can be considered.

**Merge policy:** no bulk merge. For each candidate, verify exact base/head, changed-file overlap, merge conflict state, latest CI on the exact head SHA, migration ordering/preflight, and TEST 2 runtime evidence. A successful static workflow alone is insufficient. No branch rebase, migration execution, PR merge, or Production action was performed by this audit.


## TEST 2 read-only environment preflight — 2026-12-05

Project `wpomsmvzylrembojdsxd` was inspected using read-only Supabase metadata/SQL only:

- Project status: `ACTIVE_HEALTHY`; PostgreSQL 17.11.0.011.
- Current TEST 2 counts: Auth users 1; `app_user_roles` 1; `app_users` 0; Branches 1; Farmers 1; Milk Collections 2.
- Feed/Agro/Veterinary Purchase and Sale tables currently contain 0 rows. Therefore no populated-ledger purchase/sale reconciliation can be claimed from current TEST 2 data.
- Private Storage buckets `muhaimin-branch-photos` and `muhaimin-farmer-photos` both exist, are non-public, have 5 MiB limits and allow JPEG/PNG/WebP. Current object counts are 0 in both buckets. Bucket configuration is verified; upload/readback is not.
- Branch-membership tables, helper and assign/revoke functions exist; six private indexes were found. Membership and audit tables currently contain 0 rows. However, the repository migration `20261128010000_branch_membership_authorization_v1.sql` is not present in the TEST 2 migration history. This is a migration-history/schema-drift item requiring careful reconciliation; do not blindly reapply or mark it complete until the live object definitions and migration ledger are reconciled.
- Security/performance advisor findings: leaked-password protection disabled (warning); seven multiple-permissive-policy performance findings (four operational branch/Main Admin SELECT overlaps and three referral SELECT overlaps); six unindexed foreign keys (info); `private.tenant_invitations` has RLS enabled with no policy (info/closed access). These require classification and least-risk remediation; no changes were made.
- TEST 2 Browser/Auth workflow #106 on commit `711244d2949d8ced6e25b48fd903f318508d47d6` again failed only at the protected-secret preflight; Playwright, Chromium and browser/JWT checks were skipped. Validation #439 on the same commit completed **SUCCESS** (static checks only).

**Acceptance status:** Supabase project health and static schema/bucket configuration are verified. Real Auth/JWT session, private photo upload/download, Branch/Farmer save-edit-reload, staff JWT/RLS, and real device offline replay remain unverified. No SQL write, migration, Storage object upload, Auth mutation, PR merge, or Production action was performed during this preflight.


## TEST 2 branch-membership migration drift — detailed read-only comparison (2026-12-05)

**Target:** Supabase TEST 2 only, project `wpomsmvzylrembojdsxd`. Production project `hhqshslzoznwyprhjzia` was not queried or changed during this audit.

The repository migration `supabase/migrations/20261128010000_branch_membership_authorization_v1.sql` was fetched from PR #92 head `48942f540662ae9b376bb11b7a9b61e88f2ec69b` and compared with live PostgreSQL catalog metadata.

| Object | Live TEST 2 evidence | Comparison |
|---|---|---|
| `private.branch_memberships` columns/defaults/nullability | 10 expected columns present, including UUID PK/default, role/status, actor and revoke fields | MATCH |
| `private.branch_membership_audit` columns/defaults/nullability | 8 expected columns present, identity bigint PK, audit fields and timestamp default | MATCH |
| Constraints | Branch/Auth FKs, unique branch-user key, role/status/action checks, revoked timestamp consistency | MATCH |
| Indexes | Membership user/status, branch/status/role, PK/unique; audit branch/time and PK | MATCH |
| RLS | Both private tables have RLS enabled and FORCE RLS enabled | MATCH |
| Private-table policies | Self-or-Main-Admin membership SELECT; Main-Admin-only audit SELECT | MATCH |
| Operational branch-member policies | Branches, Farmers, Milk Collections and Farmer Payments policy expressions match the migration intent | MATCH |
| Private functions | `user_has_branch_role`, `assign_branch_member`, `revoke_branch_member` definitions, SECURITY DEFINER and empty search_path match | MATCH |
| Public RPC wrappers | Both wrappers are SECURITY INVOKER with empty search_path and delegate to private authorization routines | MATCH |
| Table grants | `authenticated` has SELECT only; no client INSERT/UPDATE/DELETE grant on either private table | MATCH |
| Audit identity sequence | Owner is postgres; no client sequence ACL was found | MATCH |
| User triggers on the two private tables | No user-defined triggers returned by information_schema | MATCH |

**Unresolved discrepancy:** Supabase `list_migrations` does not contain version `20261128010000`, although the corresponding schema objects are present. This is a migration-history discrepancy, not evidence that the live schema is missing. The live definitions are substantially aligned with the repository migration, but a direct re-run would drop/recreate policies and replace functions. No migration was reapplied, no migration-history row was inserted manually, and no live schema object was changed.

**Safe next action:** reconcile the migration ledger through a supported migration-repair workflow after confirming the exact CLI/project-link context and repository migration state. Do not use ad-hoc SQL to insert into Supabase's migration-history table. Until the ledger is reconciled, treat this migration as **SCHEMA PRESENT / HISTORY UNRECONCILED**, not as cleanly applied.

**Other acceptance gates remain:** Browser/Auth run #108 was blocked at protected-secret preflight; actual Auth/JWT, Storage upload/download, Branch/Farmer save-edit-reload, staff JWT/RLS, and real-device offline tests are still NOT RUN or unverified. Required repository Actions secrets remain owner-managed and must never be sent in chat.

**Actions taken:** read-only TEST 2 metadata/catalog queries and GitHub file/PR reads only. No SQL writes, migration execution, Auth/Storage mutation, PR merge, Production access/change, or deployment.


## Central administration identity decision — 2026-12-05

The project owner has selected one canonical administration mailbox for future Muhaimin Dairy administration. The mailbox value must be stored only in protected account settings and the GitHub Actions repository secret `TEST2_MAIN_ADMIN_EMAIL`; do not hardcode or publish the address in source code, public documentation, logs, screenshots, or issue comments. The paired `TEST2_MAIN_ADMIN_PASSWORD` must remain a protected secret and must never be shared in chat.

**Current verification (read-only):**
- The connected GitHub identity is still `jui603295-sudo`, with the currently connected account email belonging to the original project Gmail. The repository owner remains `jui603295-sudo`; no ownership transfer or collaborator change was performed.
- Supabase organization `ymcesgoosqknkwcoapnr` is still named `jui603295-sudo's Org` on the Free plan. Both Production (`hhqshslzoznwyprhjzia`) and TEST 2 (`wpomsmvzylrembojdsxd`) are listed under that organization. No organization membership, project ownership, Auth user, role, or Production setting was changed.
- A read-only lookup in TEST 2 found no `auth.users` / `app_user_roles` record for the owner-selected mailbox at verification time. Therefore its Supabase Auth account and `main_admin` role are **NOT ESTABLISHED**.
- GitHub repository Actions secrets cannot be set through the available repository read/write workflow here. The repository owner must configure the protected TEST 2 email and password secrets in GitHub Settings. Never paste the password into chat.
- Vercel account/project ownership has not yet been verified; connect the Vercel integration and verify the existing project before changing team membership or ownership.

**Required safe cutover order:**
1. Verify the selected mailbox can sign in to GitHub, Supabase and Vercel, with recovery methods and two-step verification enabled.
2. Add it as an owner/admin through each provider's supported account/team controls; verify access in a fresh session before removing or downgrading any previous account.
3. Create/confirm the matching TEST 2 Supabase Auth user, then grant `main_admin` through the repository's approved authorization workflow. Do not self-assert a role through editable user metadata or ad-hoc SQL.
4. Set the two TEST 2 repository Actions secrets from the dedicated TEST 2 account, then run the Browser/Auth workflow and require real JWT evidence.
5. Keep Production isolated. No Production role changes, project transfer, SQL, migration, or deployment is authorized by this TEST 2 identity decision.

**Status:** CANONICAL ADMIN MAILBOX SELECTED / PROVIDER OWNERSHIP CUTOVER PENDING / TEST 2 AUTH ROLE NOT ESTABLISHED / BROWSER-AUTH BLOCKED. This is an identity governance record, not proof that any provider account has already been transferred.


## Follow-up verification — 2026-12-05 (PR #92 head 913e80d)

Read-only follow-up performed against the current PR #92 head and TEST 2 only:

- Current PR #92 head observed: `913e80dd694bf255b9bb35e4bbdd2f95edfb5d58`; PR remains **Open / Draft / Unmerged**.
- GitHub Actions validation run #450 (run ID `47411115808`) completed **SUCCESS**. Its static checks, including HTML/PWA validation, Branch/Farmer GPS and edit regressions, private Storage policy/flow tests, Feed/Agro/Veterinary inventory regressions, branch-membership authorization regressions, and browser harness syntax check, all passed. This is static/regression evidence only.
- TEST 2 Browser/Auth run #117 (run ID `47411116066`) is **BLOCKED / NOT RUN**: protected-secret preflight failed. Playwright install, Chromium install, and actual browser/JWT checks were skipped. This is not an Auth or browser PASS.
- A fresh read-only TEST 2 query for the selected administrative mailbox returned 0 matching `auth.users` rows and 0 matching `main_admin` role rows in `app_user_roles`. TEST 2 Auth user and Main Admin role remain **NOT ESTABLISHED**.
- Supabase project inventory reports TEST 2 `wpomsmvzylrembojdsxd` as `ACTIVE_HEALTHY`; Production `hhqshslzoznwyprhjzia` was not queried or changed in this follow-up.

**Next owner-controlled gate:** configure `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` as GitHub Actions repository secrets using a dedicated TEST 2 account, never by sending credentials in chat. Then rerun `.github/workflows/test2-browser-auth.yml`. No password, OTP, token, or secret was accessed or recorded here.

**Actions taken:** read-only GitHub PR/workflow and TEST 2 metadata/SQL checks, plus this documentation-only commit on the existing PR #92 branch. No SQL write, Auth/Storage mutation, migration, PR merge, Production access/change, or deployment was performed.


## Fresh TEST 2 verification — 2026-12-29 (read-only)

**Target:** Supabase TEST 2 project `wpomsmvzylrembojdsxd` only. Production project `hhqshslzoznwyprhjzia` was not accessed or changed in this verification.

### GitHub CI evidence on current recorded PR #92 candidate

- Static validation run `52424470673`: **SUCCESS**. All job steps passed, including HTML/DOM/PWA checks, Branch/Farmer GPS and edit regressions, password recovery redirect regression, Storage policy/upload-flow regressions, Feed/Agro/Veterinary lot/batch UI and RLS regression, branch-membership/Conflict Review regression, and browser harness syntax.
- Browser/Auth run `52424470622`: **FAIL at credential preflight / browser tests NOT RUN**. The step `Check protected TEST 2 credentials are configured` failed; Playwright install, Chromium install and read-only browser/JWT test were skipped. This is not an application browser failure and not a PASS.
- PR #92 was still **Open / Draft / Unmerged** at the latest PR read. Do not merge or deploy based on static validation alone.

### Live TEST 2 schema/security observations

- Fresh schema catalog inspection returned public and private table definitions. RLS was enabled on the listed public tables and on the inspected private membership/audit tables. Catalog metadata is structural evidence only; it does not prove real-user access behavior.
- Fresh Security/Performance/Health issue scan completed. Findings include:
  - **Warning:** Supabase Auth leaked-password protection is disabled. This is an Auth project setting; no available connected action in this session can safely change it. It remains OPEN for owner-controlled settings review and subsequent sign-in regression.
  - **Warning:** seven multiple-permissive-policy findings. The four Branch/Farmer/Milk Collection/Farmer Payment overlaps combine Main Admin access with branch-member SELECT access. The three referral overlaps combine admin access with owner/inviter/invitee SELECT access. PostgreSQL permissive policies are OR-combined; these findings are not automatically authorization bypasses. Preserve the intended access matrix and optimize only after role tests prove equivalent behavior.
  - **Info:** `private.tenant_invitations` has RLS enabled and no policy. This denies direct client access by default; do not add a broad policy merely to silence the advisor. Confirm the intended private RPC-only access model before any change.
  - **Info:** unused-index findings were returned. Do not drop indexes from a low-traffic/empty TEST 2 dataset without workload evidence.
- Read-only catalog review also enumerated SECURITY DEFINER routines and their function settings/ACLs. Examples of intended privileged routines include branch membership assign/revoke, current-role lookup, inventory trigger functions and referral lifecycle routines. No function definition or privilege was changed. Each privileged function still requires least-privilege and role-path verification before release; SECURITY DEFINER itself is not proof of safety.
- The inventory lot, allocation and branch membership structures remain present. The schema list reported zero rows for several operational tables; this cannot substitute for populated business-ledger reconciliation or Auth-scoped data visibility.

### Decision and next work

1. Keep PR #92 Draft/open/unmerged until Main Admin real-browser/JWT acceptance and remaining business acceptance gates are satisfied.
2. Do not repeat the Browser/Auth workflow while the two TEST 2 secrets remain absent. The repository owner must configure `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` directly in GitHub Actions Secrets; credentials must not be sent in chat.
3. Continue work that does not depend on the missing JWT: inspect test harness/code paths, prepare controlled TEST 2 fixture and reconciliation procedure, and audit tenant ownership mapping before proposing any cutover.
4. Keep the seven policy-overlap findings classified, not blindly consolidated. Any policy change requires Main Admin, staff and owner/invitee negative-path tests.
5. Keep leaked-password protection and the private tenant invitation access model as explicit owner/security review items.
6. No TEST 2 SQL write, migration, Auth setting change, data mutation, Storage mutation, PR merge, Production access/change or deployment was performed in this verification.

**Status:** Static validation PASS; Browser/Auth BLOCKED / NOT RUN; Security review IN PROGRESS; populated-ledger/device/staff-JWT acceptance NOT PROVEN; Production UNCHANGED.


### Follow-up execution — TEST 2 preflight and CI completion (2026-12-29)

- The fresh Static Validation workflow run `52426845205` completed **SUCCESS**. All 15 validation/test steps completed successfully, including app shell, Branch/Farmer GPS and edit mapping, password recovery flow regression, Storage helper/upload-flow checks, inventory lot/batch and RLS regression, branch membership/Conflict Review regression, and Browser/Auth harness syntax.
- The corresponding Browser/Auth workflow run `52426845373` completed **FAIL at step 4, credential preflight**. Playwright, Chromium and browser/JWT steps were skipped. This is **BLOCKED / NOT RUN**, not an application E2E result.
- Executed the existing `supabase/tests/tenant_cutover_preflight.sql` logic as a read-only TEST 2 SQL check. Result: **PASS**. Counts: 1 branch, 1 farmer, 2 milk collections, 0 farmer payments, 0 app_settings rows. All expected pre-cutover tables exist, RLS is enabled, no operational `tenant_id` columns exist, the pending tenant/active owner/Main Admin mapping exists, and the checked Branch/Farmer/Collection/Payment references have no orphans.
- Additional read-only aggregate: 2 milk collection rows, 4.00 total liters, 0 missing branch IDs, 0 missing farmer IDs, and 0 missing `client_record_id` values. This small TEST fixture is not representative production volume and does not establish full ledger reconciliation.
- Tenant state remains `pending`; owner membership is `active`; platform role is `main_admin`. The app code still reads `app_settings` using arbitrary `limit(1)` and does not resolve active tenant context before operational queries. Therefore **do not activate the tenant, add operational tenant_id columns, backfill, or change tenant RLS** yet. First implement and verify the server-validated tenant context in every read/write and offline replay path while preserving current Main Admin behavior.
- A read-only metadata query initially referenced a non-existent `milk_collections.quantity` field; the query was corrected to the actual `liters` column and rerun successfully. No database state was changed by either query.

**Current decision:** Continue TEST 2-only development. Static validation is green; browser-auth acceptance remains blocked by missing protected credentials; tenant activation/cutover remains intentionally blocked by incomplete application tenant context. No Production access/change, data mutation, migration, PR merge or deployment occurred.


### Branch authorization SQL test correction — TEST 2, 2026-12-29

- During a fresh rerun, `supabase/tests/branch_membership_authorization.sql` failed to parse at its final anonymous PL/pgSQL block because the block used an invalid single-`$` delimiter (`DO $` / closing `$;`).
- Corrected the block to a matching `DO $$ ... $$;` delimiter and reran the complete SQL test against TEST 2. Result: **PASS** — assignment/revoke RPC, audit events, role isolation, assigned-vs-unassigned branch RLS, and operational write denial all passed. The test's final `ROLLBACK` completed; no test fixture was retained.
- Added a static regression assertion to `scripts/test-branch-membership-authorization.test.cjs` to prevent the malformed delimiter from returning.
- Fix commit: `14b8a9e16ab0214028621001fb57a12c766d5bb6`; static regression assertion commits: `ab0cbd46f6bd05272cfb7faf5bcaa3a403ff7824` and `17cfefcaf9e5e5a3c427679f27e39281323c784e`.
- The GitHub Actions workflow for the latest test-only commit has not yet returned a run record; therefore the direct TEST 2 SQL test is PASS, while the new static assertion still awaits CI confirmation.

**Scope:** TEST 2 only. No Production SQL, schema migration, persistent data change, merge or deployment.


### Inventory schema preflight correction — TEST 2, 2026-12-29

- The inventory preflight initially reported false GAPs because it expected legacy singular `note` and `batch_number` names. Fresh live catalog inspection confirmed the actual schema uses `notes` and `batch_no` consistently in Feed, Agro and Veterinary purchase/sale tables. The corresponding lot tables also use `batch_no`.
- Corrected `supabase/tests/inventory_modules_preflight_test2.sql` to check the real column names and added a static regression test to prevent stale expected names from returning.
- Reran the corrected read-only preflight against TEST 2: all 30 required/planned column checks now **PASS**; all 10 inventory operational tables exist and have RLS enabled. No schema or data changes were made.
- Remaining architecture observation: none of the inspected Feed/Agro/Veterinary catalog, purchase or sale tables has `branch_id`. The preflight reports this as INFO, not a defect. Branch-specific stock ownership is not currently implemented. Before adding it, decide whether inventory is shared centrally or physically owned by a branch; if branch-owned, design location-aware lots, purchase/sale allocation and inter-branch transfer semantics together. Do not add a nullable `branch_id` without defining stock transfer and reconciliation behavior.
- Current CI run `52427496069` was triggered on commit `d9935c1fef5de25a8f3f8707d78ebbcbf90bc47b` after the preflight correction; final result is pending at the time of this note. The additional static guard commit is `1c0c1f4215747c5933518513862dbeeb3829c493`.

**Decision:** The old column-name findings were test-definition errors, not missing database columns. Branch inventory scope remains a real architecture decision, not a schema migration to perform blindly.


### CI result after inventory preflight correction

- Static Validation run `52427517045` on commit `1c0c1f4215747c5933518513862dbeeb3829c493`: **SUCCESS**. All validation steps completed, including the new stale-column-name regression guard.
- Browser/Auth run `52427517013` on the same commit: **FAIL at protected credential preflight**. No Playwright, Chromium or real JWT test executed.
- The subsequent documentation-only commit `a2671dfa076f296daa6828aee46b239530c265f0` has a READY Vercel Preview deployment; this is not a production deployment and does not constitute browser acceptance.


### Tenant resolver preflight correction — TEST 2, 2026-12-29

- The read-only `tenant_context_resolver_access.sql` initially failed because it hard-coded a historical expectation of exactly 22 public RLS policies. Current TEST 2 legitimately has additional policies from inventory lot/allocation and branch membership work; the global count is no longer a valid tenant-cutover guard.
- Replaced the stale count assertion with targeted checks that no operational tenant policy and no operational `tenant_id` column has been introduced before application cutover. This preserves the intended safety boundary without blocking legitimate unrelated policy additions.
- Reran the corrected SQL test against TEST 2: **PASS** for resolver ACL, pending tenant behavior, and pre-cutover guard.
- Added a static regression assertion in `scripts/test-branch-membership-authorization.test.cjs` to prevent a hard-coded global policy count from returning.
- This is a test-definition correction only; no database policy, schema, tenant status or data was changed.


### Final CI check for tenant resolver guard

- Static Validation run `52427642004` on commit `ed20b51aa8be104f6b02aa193d4900e51825e1c4`: **SUCCESS**. The new tenant cutover guard regression test passed with the full static suite.
- Browser/Auth run `52427642020` on the same commit: **FAIL at credential preflight**, with all browser/JWT steps skipped. This remains the only immediate external prerequisite for real Main Admin browser acceptance.


### Latest CI verification — TEST 2 integration branch, 2026-12-29

- Static Validation run `52427707336` on PR #92 head `95f15fdb36f89d40754148d4750a345a862d6b5c`: **SUCCESS**. All 15 validation/test steps completed, including HTML/DOM/PWA, Branch/Farmer GPS and edit mapping, password recovery, private Storage policy/upload flow, inventory lot/batch and RLS regression, branch-membership/Conflict Review regression, and Browser/Auth harness syntax.
- Browser/Auth run `52427707284` on the same head: **BLOCKED / NOT RUN**. The protected credential preflight failed; Playwright installation, Chromium installation and real browser/JWT tests were skipped. Do not interpret this as an application E2E failure or PASS.
- PR #92 remains **OPEN / DRAFT / UNMERGED**; base branch is `feat/feed-agro-veterinary-architecture-test2`. The PR is mergeable according to current metadata, but merge is not authorized because Main Admin browser/JWT and other acceptance gates remain incomplete.
- The branch membership SQL test, inventory schema preflight and tenant resolver preflight corrections are recorded above. Their SQL checks were run against TEST 2; no Production SQL or changes were performed.
- **Next engineering priority:** continue the TEST 2 tenant-aware application integration audit and real business-ledger/offline acceptance preparation without changing tenant ownership or activating tenant state prematurely. Do not rerun Browser/Auth until both protected TEST 2 repository secrets are configured by the repository owner.
- **Boundary:** TEST 2 only. Production remains read-only and unchanged; no PR merge or Production deployment occurred.



### Tenant-aware frontend integration gate — source re-audit, 2026-12-29

- Re-read the current PR #92 branch `index.html` and `docs/TENANT_OWNERSHIP_COMPATIBILITY_MAP.md` after the latest CI result.
- Confirmed in source: `loadAll()` still uses `app_settings.select("*").limit(1).maybeSingle()`; no `tenant-context` invocation or active tenant state is wired into the app; Inventory IndexedDB queue has no tenant identity; shared CRUD and replay remain direct Supabase table operations.
- The TEST 2 `tenant-context` Edge Function is deployed ACTIVE v3 with `verify_jwt=true`, and source review indicates it validates the bearer token with Auth `getUser(token)` before resolving context through a server-only RPC. However, no real-JWT HTTP invocation has been executed; endpoint behavior remains NOT VERIFIED.
- The resolver currently returns `write_authority:false`; the TEST 2 tenant remains `pending` and `can_operate=false`. This is the correct fail-closed boundary while frontend and ownership enforcement are incomplete.
- **Decision:** do not activate tenant, add/backfill operational `tenant_id`, or change operational RLS yet. First build a non-mutating, fail-closed client adapter; prove the resolver with a real TEST 2 JWT; then tenant-scope settings, queue/replay and trusted writes; only after multi-role/cross-tenant negative tests pass should schema cutover be considered.
- No source code or database was changed in this source re-audit. The previous latest CI result remains Static Validation **SUCCESS** and Browser/Auth **BLOCKED / NOT RUN**. TEST 2 remains the only development target; Production unchanged.



### CI after tenant frontend integration gate documentation — 2026-12-29

- Push-triggered Static Validation run `52431135302` on commit `37b116e9b03b63887de904633c0c8728518dbcdd`: **SUCCESS**. All 15 validation/test steps passed, including the lot/batch UI + RLS regression suite and branch-membership/Conflict Review regression suite.
- Browser/Auth run `52431135264` on the same commit: **BLOCKED / NOT RUN** at `Check protected TEST 2 credentials are configured`. Playwright and Chromium installation and the real browser/JWT test were skipped. No application E2E conclusion can be drawn.
- PR #92 remains **OPEN / DRAFT / UNMERGED**. No merge or deployment was performed.
- The source re-audit confirms tenant resolver integration remains a genuine application gap, not a reason to cut over the database. Continue with TEST 2 only; preserve the pending tenant and current RLS until real-JWT resolver and application write-path acceptance are complete.
- No Production access/change, SQL write, schema migration, Auth/Storage mutation or deployment occurred in this CI follow-up.



### Milk Collection integrity preflight — TEST 2, 2026-12-29

- Read-only catalog inspection of TEST 2 `branches`, `farmers`, and `milk_collections` confirmed RLS is enabled on all three tables. Existing Main Admin and branch-member SELECT policy definitions are present; no policy or grant was changed.
- `milk_collections` has a partial unique index on non-null `client_record_id`, and a normalized scale-ticket unique index on (branch_id, collection_date, lower(trim(scale_ticket_no))) for Weighing Scale records. Required foreign keys and positive-liters / nonnegative-rate / quality-status checks are present.
- Live data preflight: **2 rows**, both with client_record_id; **0 duplicate client_record_id**, **0 duplicate normalized scale tickets**, **0 missing branch IDs**, **0 missing farmer IDs**, **0 invalid liters**. Current quality statuses: 1 Pending, 1 Retest Required.
- This is only a small TEST fixture and structural/data preflight. It does not prove real-JWT RLS, queue export/import isolation, duplicate retry behavior, or Main Admin/Manager/Staff role acceptance. The Milk Collection offline replay feature flag remains **disabled**; do not enable it based on these checks.
- **Decision:** preserve the current safe replay-off state. Next Milk Collection gate is controlled disposable TEST 2 transaction/idempotency testing plus real-JWT role tests; do not use Production data and do not mutate existing TEST 2 business rows for this read-only preflight.
- Scope: TEST 2 only. No SQL writes, migration, data mutation, Auth/Storage change, PR merge, or deployment.



### Milk Collection duplicate-retry test harness review — TEST 2, 2026-12-29

- Re-read the checked-in integrity and idempotency migrations. They create the intended partial unique indexes, but their acceptance criteria are comments only; the repository currently has no dedicated executable Milk Collection idempotency test in `supabase/tests/`.
- A first live TEST 2 duplicate-key probe attempted to insert only an existing `client_record_id`. PostgreSQL rejected the probe earlier at the required `branch_id NOT NULL` constraint (SQLSTATE 23502), before the unique index could be exercised. The statement inserted no row. This is a **test-fixture construction failure**, not evidence that the unique index is broken or passed.
- Catalog review confirms `milk_collections.id` is the primary key; `branch_id` and `farmer_id` are required foreign keys; `liters > 0`; collection method, quality status and test-result checks are enforced; reviewer/collector user references are nullable. A valid duplicate-key test must build a complete valid row from a controlled TEST 2 branch/farmer fixture (or clone a valid row while replacing the primary key), then deliberately reuse the idempotency UUID / normalized ticket.
- **Next safe implementation:** add a rollback-only SQL test using a dedicated disposable fixture, explicit `BEGIN` / final `ROLLBACK`, and nested exception blocks that assert the expected unique violation while distinguishing it from NOT NULL, FK and CHECK failures. Include separate-date and separate-branch ticket acceptance, NULL legacy id acceptance, and duplicate UUID rejection. Do not mutate existing business rows or enable Milk Collection queue replay.
- Latest Browser/Auth run `52432198246` has now completed **FAIL at protected credential preflight**. The exact failing step is `Check protected TEST 2 credentials are configured`; Playwright, Chromium and real browser/JWT checks were skipped. It remains **BLOCKED / NOT RUN**, not an app E2E result.
- Scope remains TEST 2 only. No persistent row, schema, policy, Auth/Storage setting, PR merge, Production access/change or deployment occurred in this follow-up.


### Farmer payment / milk ledger baseline — TEST 2, 2026-12-29

- Fresh read-only TEST 2 counts: `milk_collections = 2`; `farmer_payments = 0`. The payment table has required `payment_date`, `farmer_id`, `amount`, `payment_method` and `created_at`, with optional reference/notes.
- **Reconciliation status: NOT TESTABLE with current data.** Zero payment rows means there is no populated payment ledger to compare against farmer collection dues, and the two milk rows alone are insufficient to establish weekly settlement correctness.
- No payment, collection, farmer, or branch rows were inserted/updated/deleted. Next test must use explicitly disposable TEST 2 fixtures and verify collection valuation, commission, payment allocation, remaining farmer balance, duplicate payment prevention (if supported), and audit evidence; never infer settlement correctness from an empty payment table.
