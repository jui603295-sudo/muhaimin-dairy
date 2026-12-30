# Muhaimin Dairy — Master Architecture Audit & Recovery Register
Audit snapshot: 2026-12-29
Repository: jui603295-sudo/muhaimin-dairy
Feature reference: TEST 2 (`wpomsmvzylrembojdsxd`)
Production: `hhqshslzoznwyprhjzia` — read-only boundary

## 1. Operating rules

- Preserve existing tables, records, business calculations and working features.
- Keep all new feature work isolated from Production.
- Do not run SQL, migrations, data updates or settings changes against Production during this recovery work.
- Do not merge stacked PRs out of dependency order.
- Do not mark skipped, blocked, simulated or unexecuted tests as PASS.
- Every completed task records What / How / Proof / Retest / Status.
- AI remains advisory only for accounting, payments, approvals and access control.

## 2. Observed ecosystem baseline

### GitHub
- Repository: `jui603295-sudo/muhaimin-dairy`.
- Default branch: `fix/login-js-syntax-2026-10-16`.
- Main branch exists but is not the default branch.
- Multiple open PRs are stacked across feature branches; mergeability alone is not a release signal.
- PR #92 is the active TEST 2 inventory integration candidate; PR #93 is a separate Production security candidate.
- Latest TEST 2 validation run `52421383438`: success on `c9b1b17fa8f351598a487c3cd2c755b379a687a9`.
- Latest TEST 2 Browser/Auth run `52421383496`: failed at secret preflight; real browser/JWT checks did not run.

### Supabase
- Production `hhqshslzoznwyprhjzia`: 20 public base tables, no private base tables observed in this catalog snapshot; all listed public tables have RLS enabled.
- TEST 2 `wpomsmvzylrembojdsxd`: 29 public base tables and 5 private base tables; all listed public tables have RLS enabled.
- TEST 2 includes inventory lots/allocations, audit, customer/referral, tenant and branch-membership structures not present in Production.
- Production and TEST 2 schemas are materially different. No bulk schema copy or blind migration is acceptable.
- TEST 1 project identity is not established; do not call Production TEST 1.

### Vercel
- Project `muhaimin-dairy` is connected to the repository.
- A Preview deployment was reported READY for the current feature commit.
- SSO/deployment protection exists; a protected Preview is not proof of public production availability.
- Environment variables and Production Branch must be explicitly verified before release.

## 3. Module gap register

| Domain | Observed foundation | Status | Acceptance still required |
|---|---|---|---|
| Dashboard / navigation | Existing monolithic HTML app and module navigation | PARTIAL | Integrated cross-module totals, role visibility, mobile regression |
| Branches | Table, form/UI and branch membership foundation | PARTIAL | Real staff JWT, assigned/unassigned branch isolation, CRUD readback |
| Farmers | Table, address/GPS/photo/edit foundations | PARTIAL | Real Auth CRUD, duplicate handling, private photo upload/readback, reload |
| Milk Collection | Tables, quality/audit/idempotency migrations and UI | PARTIAL | Real operational workflow, calculations, quality review and ledger reconciliation |
| Farmer Payments | Payment table and UI foundations | PARTIAL | Weekly payment flow, balances, ledger and permission tests |
| Feed | Products, purchases, sales, lot/batch, FEFO and queue code | CODE COMPLETE / SQL TESTED | Real browser, populated ledger, offline device acceptance |
| Veterinary | Products, purchases, sales, lot/batch and FEFO foundation | CODE COMPLETE / SQL TESTED | Real browser, populated ledger, expiry and offline acceptance |
| Agro | Products, purchases, sales, lot/batch and FEFO foundation | CODE COMPLETE / SQL TESTED | Real browser, populated ledger, expiry and offline acceptance |
| Reports / Farmer Ledger | Existing UI/data foundations | PARTIAL | Reconcile totals against source transactions and permission-filtered exports |
| Customer | Customer profile and portal foundation | PARTIAL / FEATURES OFF | Auth, consent, ownership, privacy and portal acceptance |
| Referral / Reward | TEST 2 tables and architecture | FOUNDATION ONLY | Invitation lifecycle, anti-abuse, reward ledger and real-user tests |
| Staff / Branch roles | Branch membership database foundation | PARTIAL | Staff JWT, role matrix, branch isolation and revocation tests |
| Tenant isolation | Private tenant foundation and compatibility mapping | IN PROGRESS | Complete ownership mapping and safe tenant cutover design |
| Offline / Sync | PWA cache, IndexedDB and inventory queue | PARTIAL | Device persistence, retry/idempotency, conflict resolution and queue recovery |
| Audit | Audit tables/triggers/viewer foundations | PARTIAL | Actor identity, immutable coverage, visibility and retention |
| Backup / Recovery | Historical backup evidence exists in project records | NOT ACCEPTED | Current backup inventory, checksum, isolated restore drill and rollback evidence |
| AI Assistant | Architecture/planning only | NOT IMPLEMENTED / OPTIONAL | Advisory-only boundary, no privileged action path |
| Governance / Monitoring | Master checklist and policy docs | PARTIAL | Single canonical status, alerting, release evidence and branch protection |

## 4. Ordered execution backlog

### G0 — Identity and release safety
1. Confirm exact TEST 2 project, Vercel Preview and GitHub branch/commit before every test.
2. Keep Production read-only.
3. Resolve TEST 1 project identity without guessing.
4. Preserve PR dependency chains and avoid bulk merging.

### G1 — TEST 2 authenticated browser acceptance
1. Repository owner configures `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD` as GitHub Actions repository secrets for the TEST 2 Main Admin only.
2. Never send the values in chat or commit them.
3. Rerun `TEST 2 Browser and Authenticated JWT`.
4. Confirm actual Playwright browser steps executed, authenticated role resolved as Main Admin, all six inventory lot/allocation reads work, lot/batch UI and audit viewer load, and no JS errors occur.
5. If failed, fix only the demonstrated issue and rerun relevant regression checks.

### G2 — Inventory business acceptance
1. Prepare approved, isolated TEST 2 fixtures.
2. Verify purchase, batch, manufacture/expiry dates, purchase edit and lot ledger.
3. Verify FEFO sale allocation, sale edit, stock restoration and concurrent oversell.
4. Reconcile populated purchase/sale amounts, due amounts, lot received/allocated/remaining quantities and allocation totals.
5. Test offline purchase, permitted offline sale, close/reopen, reconnect replay, lost-response retry and duplicate prevention on a real device.
6. Verify conflict review never overwrites server data automatically.

### G3 — Core dairy workflows
1. Branch and Farmer authenticated save/edit/reload.
2. Private photo upload/readback and branch GPS metadata.
3. Milk Collection: measured quantity, CLR, quality states, reviewer identity, idempotency and audit.
4. Farmer payments: weekly settlement, balances and ledger reconciliation.
5. Reports must reconcile to source transaction records.

### G4 — Authorization and tenant safety
1. Real Main Admin and staff JWT tests.
2. Assigned vs unassigned branch read tests and denied write tests.
3. Role revocation and audit event verification.
4. Complete historical tenant ownership mapping; stop on ambiguous records.
5. Keep staff offline replay disabled until staff JWT and branch isolation acceptance passes.

### G5 — Reliability and release
1. Verify current backup and retention configuration.
2. Restore to an isolated TEST target and reconcile schema/data.
3. Document RPO/RTO, rollback and incident response.
4. Align GitHub default branch, PR targets and Vercel Production Branch.
5. Complete security and performance review.
6. Obtain explicit Production release approval before any live migration or deployment.

## 5. Evidence format

Each task must include:
- **What:** requirement, module and exact behavior.
- **How:** branch, commit, files, migration and test method.
- **Proof:** workflow ID/URL, SQL result, browser evidence, counts and expected-vs-actual.
- **Retest:** when to rerun and affected regression scope.
- **Status:** PLANNED / IN PROGRESS / CODE COMPLETE / TEST PASSED / LOCKED / BLOCKED.
- **Residual risk:** any known limitation.

## 6. Immediate blockers

- Browser/Auth E2E remains blocked by missing GitHub Actions secrets. This requires repository-owner action; do not bypass the credential gate or weaken the test.
- Staff real-JWT tests are not established.
- Populated inventory-ledger reconciliation is not proven; prior financial mismatch checks were on empty tables.
- Offline queue acceptance on a real device is not proven.
- TEST 1 project identity remains unresolved.
- Backup/restore evidence is not current enough to authorize a release.
- Production RLS PR #93 must not be applied without verified backup, exact policy review, role testing and explicit release approval.

## 7. Current decision

Continue isolated TEST 2 development and acceptance. Keep Production unchanged. Keep PR #92 open until its real browser/JWT and remaining acceptance gates pass. Do not merge the stacked feature chain or deploy Production merely because static CI or Preview is green.


## 8. TEST 2 inventory validation update — 2026-12-29 (commit ebabc9c)

### Static validation
- Commit: `ebabc9c09641a4b97e3da09f997e224a8eb039a5`.
- Static Validation workflow run: `52479368569`.
- Result: **SUCCESS**.
- The static inventory regression suite now asserts offline queue branch-envelope persistence, missing-branch rejection, cross-branch requeue rejection, replay mismatch review state, and branch-scoped offline sale reservation.
- This is code/static evidence only; it does not prove live browser, Auth, JWT, or real-device behavior.

### Browser/Auth run
- Workflow run: `52479368570`; job `162349853322`.
- Result: **FAILURE — deployment access blocker**, not an application authentication result.
- Repository secret preflight passed; Playwright and Chromium installation passed.
- Browser navigation returned HTTP 200 but redirected to Vercel SSO login at `vercel.com/login`.
- The expected TEST environment banner was absent because the app Preview was not reached. The browser test timed out waiting for the banner.
- No Main Admin login, authenticated JWT, Branch Staff JWT, inventory UI, or browser-side RLS checks were executed.
- Do not interpret this as Supabase credential failure or as a pass.

### Required access prerequisite
A narrowly scoped Vercel Trusted Sources rule for GitHub Actions could allow the intended Preview-only E2E workflow to reach the protected Preview without disabling Deployment Protection globally. This is an access-control change and is **not authorized or applied** in this update. Before implementation, obtain explicit owner approval for the exact scope:
- Repository: `jui603295-sudo/muhaimin-dairy`.
- Workflow: `TEST 2 Browser and Authenticated JWT`.
- Branch: `fix/feed-agro-vet-business-workflows-2026-11-28`.
- Environment: Preview only.
- No Production bypass and no global protection weakening.

### Current release gate
- Static Validation: **PASS** for commit `ebabc9c`.
- Real browser/Auth E2E: **BLOCKED** by Vercel SSO access.
- Branch Staff real JWT: **NOT TESTED**.
- Offline queue real-device replay: **NOT TESTED**.
- PR #92 remains open and unmerged.
- TEST1 and Production remain untouched.

### Next work after access is approved
1. Configure only the approved Preview Trusted Sources rule.
2. Rerun Browser/Auth E2E and inspect the actual browser step outputs.
3. Fix demonstrated application defects only; rerun relevant static and browser tests.
4. Continue populated inventory reconciliation and offline replay acceptance in TEST2.


## 9. Protected Preview E2E access — scoped GitHub OIDC integration, 2026-12-29

Owner authorization was given to continue the app's development, including the narrowly scoped Preview access prerequisite. The following implementation was applied to the TEST 2 project only:

### Vercel project policy
- Project: `muhaimin-dairy` (`prj_pdqw4QdSWrtsasQEqvzJj1Yoxuzk`), team `chatgpt-36f0`.
- Configured Trusted Sources provider: `https://token.actions.githubusercontent.com`.
- Required claims in one rule:
  - `aud = https://github.com/jui603295-sudo`
  - `repository = jui603295-sudo/muhaimin-dairy`
  - `workflow = TEST 2 Browser and Authenticated JWT`
  - `ref = refs/heads/fix/feed-agro-vet-business-workflows-2026-11-28`
- Destination Vercel environment: `preview` only.
- Vercel SSO protection was left enabled; no password bypass, Trusted IP, Production allowance, or global protection relaxation was configured.
- The project update API accepted the configuration. Its response did not echo the Trusted Sources object, so policy read-back is not independently confirmed by the returned project summary.

### GitHub Actions changes
- Workflow now requests `id-token: write` and obtains a short-lived GitHub OIDC token through `actions/github-script`.
- Browser automation attaches `x-vercel-trusted-oidc-idp-token` only to requests matching the exact TEST 2 Preview origin. It is not attached to Supabase or other origins.
- OIDC token is masked in GitHub Actions and is not written to repository files or logs.
- Browser/Auth workflow is now triggered by pushes to the one authorized feature branch and manual dispatch. The pull_request trigger was removed because GitHub's pull-request ref does not match the exact branch claim; this avoids broadening the Vercel trust rule.
- Main Admin credentials remain GitHub repository secrets and are never printed.

### Commits
- `ad1aad9b8786b66f3dc563818ba92e23e76b4271` — workflow OIDC token request and permission.
- `41cb450127c496d16387fd1d7e3cc40aa6ec76d9` — Preview-origin-only header injection.
- `549952a2b0df949a943a3404496d60ee039597ba` — clearer missing-input diagnostic.

### Verification status
- Configuration/API update accepted: **APPLIED**.
- SSO remains enabled according to the project update response.
- Trusted Sources policy read-back: **NOT CONFIRMED** by the summary response.
- End-to-end browser run on the new OIDC path: **PENDING**.
- No Supabase database, TEST1, Production database, Production deployment, or PR merge was performed.
