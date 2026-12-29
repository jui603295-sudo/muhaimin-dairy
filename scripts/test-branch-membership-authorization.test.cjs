"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");

const migration = fs.readFileSync("supabase/migrations/20261128010000_branch_membership_authorization_v1.sql","utf8");
const sqlTest = fs.readFileSync("supabase/tests/branch_membership_authorization.sql","utf8");
const browserTest = fs.readFileSync("scripts/test2-inventory-browser-auth.cjs","utf8");
const tenantResolverSql = fs.readFileSync("supabase/tests/tenant_context_resolver_access.sql","utf8");

test("branch memberships are private, RLS-protected, and cannot be directly mutated by clients", () => {
  assert.match(migration,/create table if not exists private\.branch_memberships/i);
  assert.match(migration,/references public\.branches\(id\)/i);
  assert.match(migration,/references auth\.users\(id\)/i);
  assert.match(migration,/enable row level security/i);
  assert.match(migration,/force row level security/i);
  assert.match(migration,/revoke all on private\.branch_memberships, private\.branch_membership_audit from public, anon, authenticated/i);
  assert.doesNotMatch(migration,/grant\s+(?:insert|update|delete|all)\s+on\s+private\.branch_memberships/i);
});

test("branch role helpers and admin RPCs enforce server-side identity and least privilege", () => {
  assert.match(migration,/private\.user_has_branch_role[\s\S]*?auth\.uid\(\)/i);
  assert.match(migration,/private\.assign_branch_member[\s\S]*?private\.current_app_role\(\)\s+is distinct from 'main_admin'/i);
  assert.match(migration,/private\.revoke_branch_member[\s\S]*?private\.current_app_role\(\)\s+is distinct from 'main_admin'/i);
  assert.match(migration,/create or replace function public\.assign_branch_member[\s\S]*?security invoker/i);
  assert.match(migration,/create or replace function public\.revoke_branch_member[\s\S]*?security invoker/i);
  assert.match(migration,/revoke all on function public\.assign_branch_member[\s\S]*?from public, anon/i);
  assert.match(migration,/grant execute on function public\.assign_branch_member[\s\S]*?to authenticated/i);
  assert.match(migration,/branch_membership_audit/);
  assert.match(migration,/action in \('assigned','role_updated','revoked'\)/);
});

test("operational branch policies grant SELECT only and remain branch-role scoped", () => {
  for (const table of ["branches","farmers","milk_collections","farmer_payments"]) {
    const policyStart = migration.toLowerCase().indexOf("create policy "+table+"_branch_");
    assert.ok(policyStart >= 0, "missing branch-scoped SELECT policy for "+table);
    const policyEnd = migration.indexOf(";",policyStart);
    const policy = migration.slice(policyStart,policyEnd+1);
    assert.match(policy,/for select to authenticated/i);
    assert.match(policy,/private\.user_has_branch_role/i);
  }
  assert.doesNotMatch(migration,/create policy [a-z_]+ on public\.(?:branches|farmers|milk_collections|farmer_payments)[\s\S]*?for (?:insert|update|delete|all)/i);
});

test("SQL authorization test covers assignment, revoke, role isolation, RLS read and write denial", () => {
  assert.match(sqlTest,/public\.assign_branch_member/);
  assert.match(sqlTest,/public\.revoke_branch_member/);
  assert.match(sqlTest,/set role='customer'/);
  assert.match(sqlTest,/set local role authenticated/i);
  assert.match(sqlTest,/unassigned branch/i);
  assert.match(sqlTest,/unexpectedly updated branch data/i);
  assert.match(sqlTest,/rollback;/i);
  assert.ok(sqlTest.includes("do " + "$$" + String.fromCharCode(10) + "declare v_branch uuid; v_user uuid;"),"second DO block must use a valid $$ delimiter");
  assert.ok(!sqlTest.includes("do " + "$" + String.fromCharCode(10) + "declare v_branch uuid; v_user uuid;"),"malformed single-$ DO delimiter must not return");
});

test("tenant cutover guard does not rely on a stale global RLS policy count", () => {
  assert.match(tenantResolverSql,/tenant_id/);
  assert.match(tenantResolverSql,/policyname ilike '%tenant%'/i);
  assert.doesNotMatch(tenantResolverSql,/count\(\*\)\s+from\s+pg_policies[\s\S]*?<>\s*22/i);
});

test("real-browser Conflict Review test asserts read-only API behavior", () => {
  assert.match(browserTest,/reviewInventoryConflicts/);
  assert.match(browserTest,/inventoryConflictReview/);
  assert.match(browserTest,/conflictApiRequests\.every\(item=>item\.method==="GET"\)/);
  assert.match(browserTest,/conflictReview:/);
});
