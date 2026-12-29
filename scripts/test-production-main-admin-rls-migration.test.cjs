const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');

const migration = fs.readFileSync(
  'supabase/migrations/20261229000100_production_main_admin_rls_hardening_v1.sql',
  'utf8'
);
const rollback = fs.readFileSync(
  'supabase/rollbacks/20261229000100_production_main_admin_rls_hardening_v1_rollback.sql',
  'utf8'
);

test('migration is transactional and guards the confirmed Main Admin before changing policies', () => {
  assert.match(migration, /\bbegin;/i);
  assert.match(migration, /commit;\s*$/i);
  assert.match(migration, /join auth\.users/i);
  assert.match(migration, /email_confirmed_at is not null/i);
  assert.match(migration, /v_main_admin_count <> 1/i);
});

test('all operational tables receive a database-backed Main Admin policy', () => {
  for (const table of [
    'agro_products', 'agro_purchases', 'agro_sales', 'app_settings',
    'branches', 'farmers', 'farmer_payments', 'feed_products',
    'feed_purchases', 'feed_sales', 'hub_payments', 'issues',
    'milk_collections', 'targets', 'vet_companies', 'vet_products',
    'vet_purchases', 'vet_sales'
  ]) {
    assert.ok(migration.includes(`'${table}'`), `missing table: ${table}`);
  }
  assert.match(migration, /r\.user_id = \(select auth\.uid\(\)\)/);
  assert.match(migration, /r\.role = ''main_admin''/);
  assert.doesNotMatch(migration, /using\s*\(\s*true\s*\)/i);
  assert.doesNotMatch(migration, /with check\s*\(\s*true\s*\)/i);
});

test('public product reads are preserved while writes are Main Admin-only', () => {
  assert.doesNotMatch(migration, /drop policy[^;]*Anyone can view products/i);
  assert.match(migration, /muhaimin_main_admin_insert_products/i);
  assert.match(migration, /muhaimin_main_admin_update_products/i);
  assert.match(migration, /muhaimin_main_admin_delete_products/i);
});

test('migration does not mutate business rows and includes an explicit rollback', () => {
  assert.doesNotMatch(migration, /\binsert\s+into\s+public\./i);
  assert.doesNotMatch(migration, /\bupdate\s+public\./i);
  assert.doesNotMatch(migration, /\bdelete\s+from\s+public\./i);
  assert.match(rollback, /restores the previous broad authenticated-user write policies/i);
  assert.match(rollback, /drop policy if exists muhaimin_main_admin_only on public\.farmers/i);
  assert.match(rollback, /create policy "authenticated users can manage products"/i);
});
