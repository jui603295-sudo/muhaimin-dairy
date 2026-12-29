# Muhaimin Dairy — Environment Identity and Parity Roadmap
Updated: 2026-12-29
Repository: jui603295-sudo/muhaimin-dairy

## Environment identity — authoritative safety boundary

| Environment | Supabase project ref | Current interpretation | Allowed work |
|---|---|---|---|
| Production | `hhqshslzoznwyprhjzia` | User-designated LIVE project | Read-only inspection only until a separately approved release |
| TEST 2 | `wpomsmvzylrembojdsxd` | Active feature-reference test project | Isolated development and controlled tests |
| TEST 1 | Not verified | No distinct project ref established by this audit | Do not target any project until identified |

**Correction:** Earlier versions of this document incorrectly labelled `hhqshslzoznwyprhjzia` as TEST 1. It is Production according to the user's established environment instructions. Do not use the old TEST 1 label, and do not run TEST-1 migrations against this ref.

## Directly observed schema snapshot

| Check | Production | TEST 2 |
|---|---:|---:|
| Project status | ACTIVE_HEALTHY | ACTIVE_HEALTHY |
| Public base tables | 20 | 29 |
| Private base tables | 0 | 5 |
| RLS enabled on listed public tables | Yes | Yes |
| Migration history | No entries returned by current inspection | 30 entries in prior recorded inspection |
| Feature reference | Legacy/base schema | More developed feature schema |

These are structural observations, not proof of feature acceptance or data equivalence. Table row counts returned by schema metadata are not reliable evidence of business data totals under all RLS/visibility conditions.

## TEST 2 is the current feature reference

TEST 2 contains additional structures, including:
- Tenant foundation and private tenant membership structures.
- Customer profile and referral/reward foundations.
- Feed, Agro and Veterinary lot/batch inventory and sale-allocation structures.
- FEFO allocation and stock-integrity triggers.
- Inventory audit triggers and Main Admin read policies.
- Branch membership authorization and branch membership audit.
- Additional Farmer/Branch metadata, location and photo fields.

TEST 2-only migrations must not be applied unchanged to Production. The operational schemas have materially different column names, nullability and legacy tables. Production-only tables and columns must be preserved.

## Parity method

1. Keep TEST 2 data and schema intact; do not reset or recreate it.
2. Identify the actual TEST 1 project separately. Never infer it from the Production ref.
3. Compare schemas table-by-table and column-by-column, including types, nullability, defaults, constraints, indexes, triggers, functions, grants, RLS policies, Storage policies and Auth settings.
4. For every target, prepare an environment-specific additive migration. Never transplant TEST 2 SQL blindly.
5. Run candidate migrations in an isolated disposable test database or explicitly verified non-production project.
6. Apply to any live environment only after exact project identity, verified backup, restore test, rollback and explicit release approval.
7. Keep business data, Auth users, Storage objects, credentials and environment variables separate between environments.
8. Reconcile GitHub default branch, PR base branches and Vercel Production Branch before enabling automatic Production deployment.

## Confirmed release blockers

- PR #92 remains open and Draft. Its scope is TEST 2 Feed/Agro/Veterinary inventory and branch authorization. Browser/Auth acceptance is blocked because GitHub Actions reported both required TEST 2 repository secrets empty.
- Latest Browser/Auth run `52421383496` failed at credential preflight. Playwright and Chromium/browser/JWT tests did not execute. This is BLOCKED / NOT RUN, not an application test failure and not PASS.
- Latest validation run `52421383438` succeeded on commit `c9b1b17fa8f351598a487c3cd2c755b379a687a9`. This is static/regression evidence only.
- PR #93 is Production-specific Main Admin RLS hardening. Static safety checks passed, but no Production migration is authorized by this audit. Its SQL must remain unapplied until backup, exact live role verification, migration review and explicit release approval.
- GitHub default branch is `fix/login-js-syntax-2026-10-16`, while several PRs and Vercel references use `main`. Do not silently change the default branch.
- Vercel project is connected and has a READY Preview deployment, but deployment protection/SSO and production target semantics require separate verification.

## Current public-schema differences

The current inspection found 29 public base tables in TEST 2 and 20 in Production. TEST 2 includes lot/allocation, customer/referral, audit and app-user structures not present in Production. Production retains `hub_payments`, `issues`, `products`, and `targets`; preserve these legacy tables and their consumers.

Shared operational tables differ materially:
- Feed/Agro/Veterinary product, purchase and sale columns differ.
- TEST 2 uses per-unit purchase/sale price columns in Agro/Vet and batch/manufacture/expiry fields.
- Branches and Farmers have additional address hierarchy, GPS, registration and photo metadata in TEST 2.
- Milk Collections have additional quality/lab/client-idempotency metadata in TEST 2.
- Production Farmer Payments has a `payment_time` field not present in TEST 2.

This is a schema-difference inventory, not a migration script. A separate compatibility design must preserve Production-only data and columns.

## Acceptance evidence

For each migration or release, record:
- Exact project ref and environment.
- Migration filename/version and applied status.
- Before/after schema and data reconciliation.
- RLS/grant tests for anon, Main Admin and non-admin identities.
- Authenticated browser evidence including save/edit/reload and denied paths.
- GitHub workflow run IDs and conclusions.
- Vercel deployment ID, commit SHA, target and runtime smoke-test result.
- Backup, restore and rollback evidence.

Never mark a skipped, blocked, simulated-only or unexecuted test as PASS.
