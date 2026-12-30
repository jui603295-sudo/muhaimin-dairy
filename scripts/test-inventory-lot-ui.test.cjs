"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");

const html = fs.readFileSync("index.html", "utf8");

function extractFunction(name) {
  const match = new RegExp("(?:async )?function " + name + "\\s*\\(").exec(html);
  if (!match) throw new Error("Function not found: " + name);
  const open = html.indexOf("{", match.index);
  let depth = 0, quote = null, escaped = false, lineComment = false, blockComment = false;
  for (let i = open; i < html.length; i++) {
    const ch = html[i], next = html[i + 1];
    if (lineComment) { if (ch === "\n") lineComment = false; continue; }
    if (blockComment) { if (ch === "*" && next === "/") { blockComment = false; i++; } continue; }
    if (quote) {
      if (escaped) { escaped = false; continue; }
      if (ch === "\\") { escaped = true; continue; }
      if (ch === quote) quote = null;
      continue;
    }
    if (ch === "/" && next === "/") { lineComment = true; i++; continue; }
    if (ch === "/" && next === "*") { blockComment = true; i++; continue; }
    if (ch === "'" || ch === '"' || ch === "\`") { quote = ch; continue; }
    if (ch === "{") depth++;
    if (ch === "}" && --depth === 0) return html.slice(match.index, i + 1);
  }
  throw new Error("Unclosed function body: " + name);
}

test("Inventory TEST 2 preflight uses the actual batch and notes column names", () => {
  const preflight = fs.readFileSync("supabase/tests/inventory_modules_preflight_test2.sql", "utf8");
  assert.match(preflight, /'feed_purchases','batch_no'/);
  assert.match(preflight, /'agro_purchases','batch_no'/);
  assert.match(preflight, /'feed_purchases','notes'/);
  assert.match(preflight, /'agro_sales','notes'/);
  assert.doesNotMatch(preflight, /'batch_number'/);
  assert.doesNotMatch(preflight, /'note'/);
});

test("Lot ledgers are mounted for Feed, Agro, and Veterinary", () => {
  for (const id of ["feedLotTable", "agroLotTable", "vetLotTable"]) {
    assert.match(html, new RegExp('id="' + id + '"'));
  }
});

test("loadAll loads all lot and allocation tables and maps them to the matching state arrays", () => {
  const source = extractFunction("loadAll");
  for (const tableName of [
    "feed_inventory_lots", "feed_sale_lot_allocations",
    "agro_inventory_lots", "agro_sale_lot_allocations",
    "vet_inventory_lots", "vet_sale_lot_allocations"
  ]) assert.ok(source.includes('optionalRows("' + tableName + '"'), tableName + " must be loaded");
  assert.match(source, /state\.feedLots\s*,\s*state\.feedAllocations/);
  assert.match(source, /state\.agroLots\s*,\s*state\.agroAllocations/);
  assert.match(source, /state\.vetLots\s*,\s*state\.vetAllocations/);
});

test("Lot ledger renderer sorts by expiry and calculates allocation totals", () => {
  const context = {
    table: (headers, rows) => ({ headers, rows }),
    lang: () => "en",
    n: value => Number(value ?? 0) || 0,
    esc: value => String(value ?? ""),
    dateBN: value => value || "—",
    branchName: id => id === "b1" ? "Branch One" : "Branch Two",
    today: () => "2026-11-28"
  };
  const render = vm.runInNewContext("(" + extractFunction("inventoryLotTable") + ")", context);
  const result = render(
    [{ id: "p1", product_name: "Feed A" }],
    [
      { id: "late", branch_id:"b1", product_id: "p1", batch_no: "LATE", expiry_date: "2027-02-01", received_quantity: 10, remaining_quantity: 6, created_at: "2026-01-01" },
      { id: "expired", branch_id:"b1", product_id: "p1", batch_no: "OLD", expiry_date: "2026-11-27", received_quantity: 4, remaining_quantity: 0, created_at: "2026-01-01" },
      { id: "early", branch_id:"b1", product_id: "p1", batch_no: "EARLY", expiry_date: "2026-12-01", received_quantity: 5, remaining_quantity: 2, created_at: "2026-02-01" }
    ],
    [
      { branch_id:"b1", lot_id: "early", quantity: 2 },
      { branch_id:"b1", lot_id: "early", quantity: 1 },
      { branch_id:"b1", lot_id: "late", quantity: 4 }
    ]
  );
  const rows = Array.from(result.rows, row => Array.from(row));
  assert.deepEqual(rows.map(row => row[2]), ["OLD", "EARLY", "LATE"]);
  assert.equal(rows[0][8], "Expired");
  assert.equal(rows[1][6], 3);
  assert.equal(rows[1][7], 2);
  assert.equal(rows[2][6], 4);
  assert.equal(rows[2][7], 6);
  assert.equal(rows[0][0], "Branch One");
});

test("Purchase forms expose batch, manufacture, and expiry fields; sale forms do not", () => {
  for (const moduleName of ["feed", "agro", "vet"]) {
    const purchaseId = moduleName + "PurchaseForm";
    const saleId = moduleName + "SaleForm";
    const purchase = html.match(new RegExp('<form id="' + purchaseId + '"[\\s\\S]*?<\\/form>'));
    const sale = html.match(new RegExp('<form id="' + saleId + '"[\\s\\S]*?<\\/form>'));
    assert.ok(purchase, purchaseId + " must exist");
    assert.ok(sale, saleId + " must exist");
    for (const field of ["batch_no", "manufacture_date", "expiry_date"]) {
      assert.match(purchase[0], new RegExp('name="' + field + '"'));
      assert.doesNotMatch(sale[0], new RegExp('name="' + field + '"'));
    }
  }
});

test("Purchase edit restores batch metadata without adding batch metadata to sale edits", () => {
  const source = extractFunction("editInventoryTransaction");
  assert.match(source, /\.\.\.\(isPurchase\?\{batch_no:row\.batch_no\|\|""\,manufacture_date:row\.manufacture_date\|\|""\,expiry_date:row\.expiry_date\|\|""\}:\{\}\)/);
});

test("Browser E2E verifies purchase edit restores exact persisted batch metadata", () => {
  const browser = fs.readFileSync("scripts/test2-inventory-browser-auth.cjs", "utf8");
  assert.match(browser, /recordId:form\.dataset\.pendingRecordId/);
  assert.match(browser, /expectedRecordId:String\(rows\[0\]\.id\)/);
  assert.match(browser, /assert\.equal\(editResult\.batch,editResult\.expectedBatch/);
  assert.match(browser, /assert\.equal\(editResult\.manufacture,editResult\.expectedManufacture/);
  assert.match(browser, /assert\.equal\(editResult\.expiry,editResult\.expectedExpiry/);
});

test("Feed, Agro, and Veterinary purchase writes persist batch metadata and validate date order", () => {
  assert.match(html, /const payload=\{purchase_date:[\s\S]*?batch_no:String\(f\.batch_no\|\|""\)\.trim\(\)\|\|null,manufacture_date:manufactureDate,expiry_date:expiryDate/);
  const generic = html.slice(html.indexOf("const bindInventoryTransaction="), html.indexOf("// Operational workflows"));
  assert.match(generic, /row\.batch_no=String\(f\.batch_no\|\|""\)\.trim\(\)\|\|null/);
  assert.match(generic, /row\.manufacture_date=manufactureDate/);
  assert.match(generic, /row\.expiry_date=expiryDate/);
  assert.match(generic, /expiryDate<manufactureDate/);
});

test("Feed, Agro, and Veterinary Purchase/Sale use the durable IndexedDB queue when offline", () => {
  for (const table of ["feed_purchases","feed_sales","agro_purchases","agro_sales","vet_purchases","vet_sales"]) {
    assert.ok(html.includes(table), table + " must be mapped for offline queueing");
  }
  assert.match(html, /indexedDB\.open\("muhaimin-milk-collection-queue",2\)/);
  assert.match(html, /createObjectStore\("inventory_pending",\{keyPath:"queue_key"\}\)/);
  assert.match(html, /async function saveInventoryTransaction\(/);
  assert.match(html, /crypto\.randomUUID\(\)/);
  assert.match(html, /form\?\.dataset\.pendingRecordId/);
  assert.match(html, /async function insertInventoryTransaction\(table,row,form\)/);
  assert.match(html, /Reconciled duplicate INSERT/);
  assert.match(html, /queueInventoryTransaction\(table,operation,id,row,formId,error\)/);
  assert.match(html, /await syncInventoryTransactionQueue\(\)/);
  assert.match(html, /window\.addEventListener\("online",\(\)=>\{[\s\S]*?syncInventoryTransactionQueue\(\)/);
  assert.match(html, /role\.data\?\.role!=="main_admin"/);
  assert.match(html, /status:"needs_review"/);
  assert.match(html, /একই ID-তে ভিন্ন সার্ভার রেকর্ড পাওয়া গেছে/);
  assert.match(html, /inventoryPayloadMatches\(existing\.data,item\.payload\)/);
  assert.match(html, /id="inventoryQueueStatus"/);
});

test("Offline sales reserve cached non-expired lot stock and do not allow offline sale edits", () => {
  assert.ok(html.includes("const saleDate=row.sale_date||today(),product=products.find") && html.includes("expiryTracking=product?.expiry_tracking===true") && html.includes("x.expiry_date?String(x.expiry_date)>=saleDate:!expiryTracking"), "Offline sale availability must follow product expiry-tracking rules and exclude expired/untracked lots.");
  assert.match(html, /const reserved=queued\.filter\(x=>x\.user_id===userId&&x\.table===table/);
  assert.match(html, /if\(available-reserved<requested\)throw new Error/);
  assert.match(html, /if\(operation==="update"\)throw new Error\("অফলাইনে বিদ্যমান Sale সম্পাদনা স্থগিত রাখা হয়েছে/);
});

test("Inventory reconciliation compares purchase, sale, lot, allocation, total, and due values", () => {
  assert.ok(html.includes('id="inventoryReconciliationStatus"'));
  assert.match(extractFunction("loadAll"), /renderInventoryReconciliationStatus\(\)/);
  const state = {
    inventoryDataComplete: true,
    feedPurchases: [{ id:"p1", branch_id:"b1", product_id:"f1", quantity_kg:10, purchase_price_per_kg:10, total_amount:100, paid_amount:50, due_amount:50 }],
    feedSales: [{ id:"s1", branch_id:"b1", product_id:"f1", quantity_kg:4, sale_price_per_kg:15, total_amount:60, paid_amount:20, due_amount:40 }],
    feedLots: [{ id:"l1", branch_id:"b1", product_id:"f1", received_quantity:10, remaining_quantity:6 }],
    feedAllocations: [{ branch_id:"b1", lot_id:"l1", quantity:4 }],
    agroPurchases:[], agroSales:[], agroLots:[], agroAllocations:[],
    vetPurchases:[], vetSales:[], vetLots:[], vetAllocations:[]
  };
  const summaryFn = vm.runInNewContext("(" + extractFunction("inventoryReconciliationSummary") + ")", { state, navigator:{onLine:true} });
  const good = summaryFn();
  assert.equal(good.verified,true);
  assert.equal(good.stockMismatches,0);
  assert.equal(good.amountMismatches,0);
  assert.equal(good.transactionRows,2);
  state.feedLots[0].remaining_quantity=5;
  state.feedPurchases[0].due_amount=49;
  const bad = summaryFn();
  assert.equal(bad.stockMismatches,1);
  assert.equal(bad.amountMismatches,1);
  const offline = vm.runInNewContext("(" + extractFunction("inventoryReconciliationSummary") + ")", { state, navigator:{onLine:false} })();
  assert.equal(offline.verified,false);
});

test("Inventory queue replay allowlists tables, operations, record IDs and pending status", () => {
  const sync = extractFunction("syncInventoryTransactionQueue");
  assert.match(sync, /x\.status==="pending"/);
  assert.match(sync, /hasOwnProperty\.call\(INVENTORY_TABLE_STATE,item\.table\)/);
  assert.match(sync, /\["insert","update"\]\.includes\(item\.operation\)/);
  assert.match(sync, /String\(item\.payload\?\.id\)!==String\(item\.record_id\)/);
  assert.match(sync, /status:"needs_review"/);
  assert.match(sync, /last_error:.*স্বয়ংক্রিয় Sync বন্ধ।"}\);\s*break;/, "An invalid queue item must stop later replay to preserve transaction order.");
});

test("Inventory IndexedDB queue resolves writes only after the transaction commits", () => {
  const source = extractFunction("inventoryQueueAction");
  assert.match(source, /request\.onsuccess=\(\)=>\{result=request\.result;\}/);
  assert.match(source, /tx\.oncomplete=\(\)=>\{db\.close\(\);resolve\(result\);\}/);
  assert.match(source, /tx\.onabort=\(\)=>\{db\.close\(\);reject\(/);
  assert.doesNotMatch(source, /request\.onsuccess=\(\)=>resolve\(request\.result\)/);
});

test("Server Audit viewer reads the audit_log table written by the server trigger", () => {
  assert.match(html, /sb\.from\("audit_log"\)\.select\("id,table_name,record_id,action,actor_user_id,changed_at"\)/);
  assert.doesNotMatch(html, /sb\.from\("audit_events"\)/);
});

test("Lot and allocation RLS migration limits client reads to Main Admin and grants no client writes", () => {
  const migration = fs.readFileSync("supabase/migrations/20261128003016_inventory_lot_main_admin_read_policies_v1.sql", "utf8");
  assert.match(migration, /private\.current_app_role\(\)\s*=\s*''main_admin''/);
  assert.match(migration, /for select to authenticated/);
  assert.match(migration, /grant select on public\./);
  assert.doesNotMatch(migration, /grant\s+(?:insert|update|delete|all)\b/i);
  for (const moduleName of ["feed", "agro", "vet"]) {
    assert.ok(migration.includes("'" + moduleName + "'"), moduleName + " policy loop must exist");
  }
});


test("Inventory conflict review compares local/server snapshots and only allows explicit local-queue discard", () => {
  assert.match(html, /id="inventoryConflictReview"/);
  assert.match(html, /id="reviewInventoryConflicts"/);
  const review = extractFunction("loadInventoryConflictReview");
  assert.match(review, /status==="needs_review"/);
  assert.match(review, /sb\.from\(item\.table\)\.select\("\*"\)\.eq\("id",item\.record_id\)/);
  assert.match(review, /navigator\.clipboard\.writeText/);
  assert.match(review, /window\.confirm/);
  assert.match(review, /Server record পুনরায় যাচাই করা যায়নি/);
  assert.match(review, /inventoryQueueAction\("delete",key\)/);
  assert.doesNotMatch(review, /\.from\(current\.table\)\.update\(/);
  assert.doesNotMatch(review, /\.from\(current\.table\)\.delete\(/);
  assert.match(review, /!\["insert","update"\]\.includes\(current\.operation\)/);
});


test("All six Inventory transaction forms require a branch and populate it from authorized branches", () => {
  for (const formId of ["feedPurchaseForm","feedSaleForm","agroPurchaseForm","agroSaleForm","vetPurchaseForm","vetSaleForm"]) {
    const form = html.match(new RegExp('<form id="' + formId + '"[\\s\\S]*?<\\/form>'));
    assert.ok(form, formId + " must exist");
    assert.match(form[0], /name="branch_id"/);
    assert.match(form[0], /required/);
    assert.match(form[0], new RegExp('id="' + formId.replace("Form","Branch") + '"'));
  }
  assert.match(extractFunction("render"), /feedPurchaseBranch/);
  assert.match(extractFunction("editInventoryTransaction"), /branch_id:row\.branch_id/);
});

test("Inventory stock, lot ledger, offline sale reservation and reconciliation are branch-scoped", () => {
  const stock = extractFunction("stockTable");
  assert.match(stock, /String\(x\.branch_id\)===String\(branch\.id\)/);
  const lot = extractFunction("inventoryLotTable");
  assert.match(lot, /branchName\(lot\.branch_id\)/);
  assert.match(lot, /a\.branch_id\)===String\(lot\.branch_id/);
  const save = extractFunction("saveInventoryTransaction");
  assert.match(save, /String\(x\.branch_id\)===String\(row\.branch_id\)/);
  assert.match(save, /String\(x\.payload\.branch_id\)===String\(row\.branch_id\)/);
  const recon = extractFunction("inventoryReconciliationSummary");
  assert.match(recon, /branchProductKeys/);
  assert.match(recon, /String\(x\.branch_id\)===branchId/);
});

test("Branch-wise Inventory migration adds branch scope, composite integrity, FEFO and RLS", () => {
  const migration = fs.readFileSync("supabase/migrations/20261229075238_branch_wise_inventory_architecture_v1.sql","utf8");
  for (const moduleName of ["feed","agro","vet"]) {
    for (const table of ["purchases","sales","inventory_lots","sale_lot_allocations"]) {
      assert.match(migration,new RegExp(moduleName+"_"+table+" add column if not exists branch_id"));
    }
    assert.match(migration,/m\|\|\'_lots_branch_fefo_idx\'/);
    assert.match(migration,/m\|\|\'_allocations_sale_branch_fkey\'/);
    assert.match(migration,/m\|\|\'_allocations_lot_branch_fkey\'/);
  }
  assert.match(migration,/where branch_id=\$1 and product_id=\$2/);
  assert.match(migration,/private\.user_has_branch_role\(branch_id/);
  assert.match(migration,/t\|\|\'_branch_manager_insert\'/);
  assert.match(migration,/t\|\|\'_branch_manager_update\'/);
  assert.match(migration,/prevent_inventory_branch_transfer/);
});


test("Main Admin can assign, list and revoke branch members through audited RPCs", () => {
  assert.match(html,/id="branchMembershipAdminPanel"/);
  assert.match(html,/id="branchMembershipForm"/);
  assert.match(html,/name="branch_id"/);
  assert.match(html,/name="email"/);
  for(const role of ["branch_manager","accountant","collection_staff","viewer"])assert.ok(html.includes('value="'+role+'"'),role);
  assert.match(html,/sb\.rpc\("assign_branch_member_by_email"/);
  assert.match(html,/sb\.rpc\("list_branch_memberships"/);
  assert.match(html,/sb\.rpc\("revoke_branch_member"/);
  assert.match(html,/state\.currentRole!=="main_admin"/);
  const migration=fs.readFileSync("supabase/migrations/20261229075529_branch_membership_admin_rpc_v1.sql","utf8");
  assert.match(migration,/private\.assign_branch_member/);
  assert.match(migration,/private\.revoke_branch_member/);
  assert.match(migration,/current_app_role\(\) is distinct from 'main_admin'/);
  assert.match(migration,/grant execute .* to authenticated/i);
});

test("TEST2 branch inventory RLS evidence covers branch manager and viewer roles", () => {
  const rls=fs.readFileSync("supabase/tests/branch_inventory_rls_test2.sql","utf8");
  assert.match(rls,/set local role authenticated/);
  assert.match(rls,/branch_manager/);
  assert.match(rls,/viewer/);
  assert.match(rls,/insufficient_privilege/);
  for(const moduleName of ["feed","agro","vet"])assert.ok(rls.includes("'"+moduleName+"'"));
});


test("Public branch membership RPCs are invoker-only and Main Admin authorization stays private", () => {
  const hardening=fs.readFileSync("supabase/migrations/20261229075653_branch_membership_rpc_invoker_hardening_v1.sql","utf8");
  assert.match(hardening,/function public\.list_branch_memberships[\s\S]*?security invoker/i);
  assert.match(hardening,/function public\.assign_branch_member_by_email[\s\S]*?security invoker/i);
  assert.match(hardening,/function public\.revoke_branch_member[\s\S]*?security invoker/i);
  assert.match(hardening,/function private\.assign_branch_member_by_email[\s\S]*?security definer/i);
  assert.match(hardening,/function private\.revoke_branch_member_rpc[\s\S]*?security definer/i);
  const testSql=fs.readFileSync("supabase/tests/branch_membership_admin_rpc_test2.sql","utf8");
  assert.match(testSql,/set local role authenticated/);
  assert.match(testSql,/assign_branch_member_by_email/);
  assert.match(testSql,/list_branch_memberships/);
  assert.match(testSql,/revoke_branch_member/);
  assert.match(testSql,/rollback;/i);
});


test("Offline Inventory queue persists a branch envelope and rejects cross-branch requeue/replay", () => {
  const queue = extractFunction("queueInventoryTransaction");
  assert.match(queue, /if\(!payload\.branch_id\)/);
  assert.match(queue, /branch_id:String\(payload\.branch_id\)/);
  assert.match(queue, /const existingBranchId=existing\?\.branch_id\|\|existing\?\.payload\?\.branch_id/);
  assert.match(queue, /if\(existingBranchId&&String\(existingBranchId\)!==String\(payload\.branch_id\)\)/);

  const replay = extractFunction("syncInventoryTransactionQueue");
  assert.match(replay, /!item\.branch_id\|\|!item\.payload\?\.branch_id\|\|String\(item\.branch_id\)!==String\(item\.payload\.branch_id\)/);
  assert.match(replay, /status:"needs_review"/);
  assert.match(replay, /স্বয়ংক্রিয় Sync বন্ধ।"\}\);\s*break;/);

  const save = extractFunction("saveInventoryTransaction");
  assert.match(save, /String\(x\.branch_id\)===String\(row\.branch_id\)/);
  assert.match(save, /String\(x\.payload\.branch_id\)===String\(row\.branch_id\)/);
});
