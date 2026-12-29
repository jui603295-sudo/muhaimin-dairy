# Muhaimin Dairy — Environment Parity Roadmap
Updated: 2026-12-29
Repository: jui603295-sudo/muhaimin-dairy

## Operating decision

Use TEST 2 as the current feature-reference environment because its live database contains the larger, more developed application schema and the accumulated TEST 2 migrations. Do not replace TEST 2 with TEST 1, and do not copy the TEST 2 schema wholesale. Bring TEST 1 forward only by adding missing capabilities through environment-adapted, versioned migrations after the target identity and compatibility are proven.

This is a development baseline decision, not authorization to run migrations against an ambiguous or production database.

## Directly observed environment state

| Check | User-designated TEST 1 | TEST 2 |
|---|---:|---:|
| Supabase project ref | hhqshslzoznwyprhjzia | wpomsmvzylrembojdsxd |
| Project status | ACTIVE_HEALTHY | ACTIVE_HEALTHY |
| PostgreSQL | 17.12.0.002 | 17.12.0.002 |
| Public base tables | 20 | 29 |
| Private base tables | 0 | 5 |
| Recorded Supabase migrations | 0 | 30 |
| RLS policies (latest catalog query) | 23 | 44 |
| Functions in public/private | 2 | 37 |
| Non-internal triggers in public/private | 6 | 47 |

Counts are catalog snapshots, not proof that every feature works. TEST 1 has no migration history recorded; that does not mean its database is empty or that it can safely be reset.

## TEST 2 is the current feature reference

TEST 2 includes capabilities not yet present in the TEST 1 catalog, including:
- Tenant foundation and private tenant membership structures.
- Customer profile and referral/reward foundations.
- Feed, Agro and Veterinary lot/batch inventory and sale-allocation structures.
- FEFO allocation and stock integrity trigger functions.
- Inventory audit triggers and Main Admin read policies.
- Branch membership authorization foundation and branch membership audit.
- Additional Farmer/Branch metadata, location and photo fields, and audit structures.

The PR #92 implementation and migration files are explicitly TEST 2 scoped. They must not be run unchanged against TEST 1 because the live TEST 1 base schema has different column names and nullability in multiple operational tables.

## Parity method

1. Preserve the TEST 2 feature set and its existing data. Do not recreate or reset it.
2. Compare TEST 1 and TEST 2 table-by-table, column-by-column, including types, nullability, defaults, constraints, indexes, triggers, functions, grants, RLS policies, Storage policies and Auth configuration.
3. For each missing capability, author a new additive migration compatible with the target environment's actual schema. Do not reuse TEST 2-only migration SQL without adaptation.
4. Apply candidate migrations first in a disposable isolated test database or an explicitly verified non-production target. Run rollback/transaction tests, RLS tests, application validation and authenticated browser tests.
5. Apply to TEST 1 only after confirming that hhqshslzoznwyprhjzia is not the Production database and that a verified backup/rollback path exists.
6. Keep TEST 1 and TEST 2 separate for business data, Auth users, Storage objects, credentials and environment variables. Only schema and business logic should converge.
7. Align GitHub default branch, PR base branch and Vercel Production Branch before enabling automatic Production deployment.

## Confirmed release blockers

- PR #92 is open and Draft. Its code describes TEST 2-only inventory and branch authorization work. Its real Browser/Auth acceptance remains blocked until the required protected TEST 2 credentials are available in GitHub Actions; a skipped browser test is NOT RUN, not PASS.
- PR #93 is a Production-specific Main Admin RLS hardening PR. Its latest app validation run #456 and static safety run #8 both passed, but the migration has not been applied. The PR body identifies hhqshslzoznwyprhjzia as Production, conflicting with the user's designation of that same ref as TEST 1.
- GitHub repository default branch is currently fix/login-js-syntax-2026-10-16; PRs and Vercel have separately referenced main. This must be reconciled deliberately, not silently changed.
- Vercel project environment-variable inspection returned no listed variables. Confirm actual project configuration and deployment targets before treating any deployment as Production-ready.

## Acceptance evidence required

For every migration or release, record:
- Exact project ref and environment.
- Migration filename/version and applied status.
- Before/after schema comparison.
- RLS/grant tests for anon, Main Admin and non-admin identities.
- Authenticated browser evidence, including save/edit/reload and failure paths.
- GitHub workflow run IDs and conclusions.
- Vercel deployment ID, commit SHA, target and runtime smoke-test result.
- Backup and rollback evidence.

Never mark a skipped, blocked, simulated-only or unexecuted test as PASS.
