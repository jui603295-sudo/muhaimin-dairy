# TEST 2 — Inventory Browser and Authenticated JWT Runbook

## Purpose

Run a real Chromium browser against the Vercel Preview connected to Supabase TEST 2. The test signs in as the existing TEST 2 Main Admin, verifies the browser-issued Supabase session, reads all six lot/allocation tables through the signed-in client, checks Feed/Agro/Veterinary lot ledgers and batch fields, and opens the server Audit viewer.

The test is read-only. It does not create, update, or delete business records. Access tokens and passwords are never printed.

## Preview URL

The branch Preview URL currently used by the workflow is:

https://muhaimin-dairy-git-fix-feed-agro-vet-busine-f796b6-chatgpt-36f0.vercel.app

The workflow uses this branch Preview URL directly. If Vercel changes the branch alias, update the URL in the workflow and E2E script on this TEST-only branch.

## Required GitHub Actions secrets

In the repository, open **Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret name | Value |
|---|---|
| TEST2_MAIN_ADMIN_EMAIL | Existing TEST 2 Main Admin sign-in email |
| TEST2_MAIN_ADMIN_PASSWORD | Existing TEST 2 Main Admin password |

Do not put credentials in source files, workflow YAML, PR comments, chat messages, screenshots, or logs. Do not use a Production account.

## Run

1. Confirm the Preview banner says **TEST 2 — পরীক্ষামূলক পরিবেশ • Production ডেটা নয়**.
2. Add the two secrets above.
3. Push a new commit to the TEST 2 development branch or run **Actions → TEST 2 Browser and Authenticated JWT → Run workflow**.
4. Review the workflow summary and test output. Missing credentials produce **NOT RUN**, not PASS.

## Troubleshooting — Invalid login credentials

A browser run can reach the TEST 2 Preview and show the TEST 2 banner while Supabase Auth still rejects the sign-in. The 2026-12-29 run returned HTTP 400 with `error_code=invalid_credentials` from the TEST 2 Auth `/token` endpoint. This is not a Vercel SSO failure.

Database-side read-only inspection found one confirmed, non-deleted, non-banned Auth user and one `app_user_roles` row with `role=main_admin` linked to that Auth user. Therefore, do not create another user, insert a duplicate role, or change role/RLS policy to work around the failed sign-in.

The remaining credential check is the pair stored in GitHub Actions secrets `TEST2_MAIN_ADMIN_EMAIL` and `TEST2_MAIN_ADMIN_PASSWORD`. The repository secret values are not readable by the workflow or this audit. Verify that both secrets match the existing TEST 2 Main Admin account exactly; if the password has changed, update the Actions secret through GitHub Settings using the current TEST 2 password. Never paste credentials into chat, source, issues, or logs. The harness now fails promptly with the visible Supabase login message instead of waiting for the app-ready timeout.

## Acceptance criteria

- Supabase browser session exists after sign-in; token value is not exposed.
- app_user_roles resolves the signed-in user as main_admin.
- Main Admin can SELECT all six lot/allocation tables using the real browser session.
- Feed, Agro, and Veterinary lot ledger tables render.
- All three purchase forms show Batch No, Manufacture Date, and Expiry Date.
- Existing purchase rows, when present, can be opened in Edit mode and their batch fields restore.
- Server Audit viewer can read audit_log.
- No browser page-level JavaScript errors.
- Zero business writes are performed by this test.

## Limits

This workflow verifies Main Admin access using a real browser-issued JWT. It does not create a Staff account, test Staff authorization, or prove offline transaction replay. Those remain separate acceptance items. SQL role-claim simulations are useful database tests but are not substitutes for this browser run.

## Safety boundary

TEST 2 only. No Production SQL, no merge, and no deployment are part of this test.
