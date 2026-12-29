"use strict";

const assert = require("node:assert/strict");
const { chromium } = require("playwright");

const baseURL = process.env.TEST2_E2E_BASE_URL || "https://muhaimin-dairy-git-fix-feed-agro-vet-busine-f796b6-chatgpt-36f0.vercel.app";
const email = process.env.TEST2_MAIN_ADMIN_EMAIL;
const password = process.env.TEST2_MAIN_ADMIN_PASSWORD;
const vercelOidcToken = process.env.VERCEL_TRUSTED_OIDC_TOKEN;

async function main() {
  for (const [name, value] of Object.entries({TEST2_E2E_BASE_URL:baseURL,TEST2_MAIN_ADMIN_EMAIL:email,TEST2_MAIN_ADMIN_PASSWORD:password,VERCEL_TRUSTED_OIDC_TOKEN:vercelOidcToken})) {
    if (!value) throw new Error("Required workflow input is missing: " + name);
  }
  const parsed = new URL(baseURL);
  assert.ok(parsed.protocol === "https:", "TEST2_E2E_BASE_URL must be HTTPS");
  assert.ok(!/github\.io|muhaimin-dairy\.vercel\.app$/i.test(parsed.hostname), "Use the TEST 2 PR Preview URL, not GitHub Pages or a Production alias");

  const browser = await chromium.launch({headless:true});
  const context = await browser.newContext();
  // Attach the short-lived OIDC token only to requests for this exact Vercel Preview origin.
  await context.route(parsed.origin + "/**", async route => {
    const headers = {...route.request().headers(), "x-vercel-trusted-oidc-idp-token":vercelOidcToken};
    await route.continue({headers});
  });
  const page = await context.newPage();
  const pageErrors = [];
  page.on("pageerror", error => pageErrors.push(error.message));

  try {
    const response = await page.goto(baseURL, {waitUntil:"domcontentloaded",timeout:60000});
    try {
      await page.locator('[aria-label="TEST environment"]').waitFor({state:"visible",timeout:30000});
    } catch (error) {
      const diagnostics = await page.evaluate(() => ({
        title: document.title,
        url: location.href,
        readyState: document.readyState,
        testBannerCount: document.querySelectorAll('[aria-label="TEST environment"]').length,
        bodyText: (document.body?.innerText || "").replace(/\s+/g," ").slice(0,500)
      })).catch(() => ({url:page.url(),evaluation:"unavailable"}));
      console.error("Preview entry diagnostics:", JSON.stringify({
        httpStatus: response?.status() ?? null,
        finalUrl: page.url(),
        ...diagnostics
      }));
      throw error;
    }
    await page.locator("#loginEmail").fill(email);
    await page.locator("#loginPassword").fill(password);
    await page.locator("#loginBtn").click();
    try {
      await page.waitForFunction(() => {
        const app = document.querySelector("#app");
        return !!app && !app.classList.contains("hidden");
      }, null, {timeout:60000});
    } catch (error) {
      const diagnostics = await page.evaluate(() => ({
        title: document.title,
        url: location.href,
        readyState: document.readyState,
        appPresent: !!document.querySelector("#app"),
        appClass: document.querySelector("#app")?.className || null,
        bodyText: (document.body?.innerText || "").replace(/\\s+/g," ").slice(0,900)
      })).catch(() => ({url:page.url(),evaluation:"unavailable"}));
      console.error("Post-login app diagnostics:", JSON.stringify({finalUrl:page.url(),...diagnostics}));
      throw error;
    }

    const auth = await page.evaluate(async () => {
      const sessionResult = await sb.auth.getSession();
      if (sessionResult.error) return {session:false,error:sessionResult.error.message};
      const session = sessionResult.data?.session;
      if (!session?.access_token || !session.user?.id) return {session:false,error:"No authenticated Supabase session"};
      const roleResult = await sb.from("app_user_roles").select("role").eq("user_id",session.user.id).maybeSingle();
      const tables = [
        "feed_inventory_lots","feed_sale_lot_allocations",
        "agro_inventory_lots","agro_sale_lot_allocations",
        "vet_inventory_lots","vet_sale_lot_allocations"
      ];
      const reads = await Promise.all(tables.map(async table => {
        const result = await sb.from(table).select("id").limit(1);
        return {table,ok:!result.error,error:result.error?.message||null,rows:result.data?.length||0};
      }));
      return {
        session:true,
        role:roleResult.data?.role||null,
        roleError:roleResult.error?.message||null,
        lotReads:reads
      };
    });

    assert.equal(auth.session,true,"Browser did not obtain a Supabase Auth session: "+(auth.error||""));
    assert.equal(auth.role,"main_admin","Authenticated user is not mapped to Main Admin: "+(auth.roleError||""));
    assert.ok(auth.lotReads.every(item=>item.ok),"One or more Main Admin lot-table reads failed: "+JSON.stringify(auth.lotReads));

    const modules = ["feed","agro","vet"];
    const moduleResults = [];
    for (const moduleName of modules) {
      await page.locator('#nav button[data-page="' + moduleName + '"]').click();
      await page.locator("#" + moduleName + ".page.active").waitFor({state:"visible",timeout:15000});
      const table = page.locator("#" + moduleName + "LotTable table");
      await table.waitFor({state:"visible",timeout:15000});
      const form = page.locator("#" + moduleName + "PurchaseForm");
      for (const field of ["batch_no","manufacture_date","expiry_date"]) {
        const input = form.locator('[name="' + field + '"]');
        assert.equal(await input.count(),1,moduleName + " purchase form is missing " + field);
        assert.ok(await input.isVisible(),moduleName + "." + field + " is not visible");
      }

      const editResult = await page.evaluate(module => {
        const rows = module==="feed" ? state.feedPurchases : module==="agro" ? state.agroPurchases : state.vetPurchases;
        if (!rows?.length) return {available:false};
        editInventoryTransaction(module,module+"_purchases",rows[0].id);
        const form = document.getElementById(module+"PurchaseForm");
        const normalizeDate = value => value ? String(value).slice(0,10) : "";
        return {
          available:true,
          recordId:form.dataset.pendingRecordId||"",
          expectedRecordId:String(rows[0].id),
          batch:form.elements.batch_no?.value||"",
          expectedBatch:rows[0].batch_no||"",
          manufacture:normalizeDate(form.elements.manufacture_date?.value),
          expectedManufacture:normalizeDate(rows[0].manufacture_date),
          expiry:normalizeDate(form.elements.expiry_date?.value),
          expectedExpiry:normalizeDate(rows[0].expiry_date)
        };
      },moduleName);
      if (editResult.available) {
        assert.equal(editResult.recordId,editResult.expectedRecordId,moduleName+" edit form must target the selected purchase row");
        assert.equal(editResult.batch,editResult.expectedBatch,moduleName+" batch number did not restore from the selected row");
        assert.equal(editResult.manufacture,editResult.expectedManufacture,moduleName+" manufacture date did not restore from the selected row");
        assert.equal(editResult.expiry,editResult.expectedExpiry,moduleName+" expiry date did not restore from the selected row");
      }
      moduleResults.push({module:moduleName,lotLedgerVisible:true,batchFieldsVisible:true,purchaseEditAvailable:editResult.available});
    }

    await page.locator('#nav button[data-page="audit"]').click();
    await page.locator("#audit.page.active").waitFor({state:"visible",timeout:15000});
    await page.locator("#refreshServerAudit").click();
    await page.waitForFunction(() => {
      const target=document.querySelector("#serverAuditList");
      return !!target && target.textContent.trim() && target.textContent.trim()!=="সার্ভার লগ লোড হচ্ছে…";
    },null,{timeout:30000});
    const auditText = await page.locator("#serverAuditList").innerText();
    assert.ok(!/সার্ভার লগ এখন পড়া যাচ্ছে না/.test(auditText),"Server Audit viewer could not read audit_log under the real JWT");

    // Conflict Review must remain read-only: opening it may only issue SELECT requests.
    await page.locator('#nav button[data-page="settings"]').click();
    await page.locator("#settings.page.active").waitFor({state:"visible",timeout:15000});
    const conflictApiRequests = [];
    const onConflictRequest = request => {
      if (/\/rest\/v1\//.test(request.url())) conflictApiRequests.push({method:request.method(),url:request.url().split("?")[0]});
    };
    page.on("request",onConflictRequest);
    await page.locator("#reviewInventoryConflicts").click();
    await page.waitForFunction(() => {
      const panel=document.querySelector("#inventoryConflictReview");
      return !!panel && panel.textContent.trim().length>0;
    },null,{timeout:30000});
    const conflictPanel = page.locator("#inventoryConflictReview");
    const conflictText = await conflictPanel.innerText();
    const conflictCards = await conflictPanel.locator("details").count();
    assert.ok(
      conflictText.includes("যাচাই/সমাধানের অপেক্ষায়") || conflictCards>0,
      "Conflict Review did not render a no-conflict state or review cards: "+conflictText
    );
    if (conflictCards>0) {
      assert.ok(await conflictPanel.locator("[data-copy-inventory-conflict]").count()>=conflictCards,
        "Each conflict card must expose local-payload copy for recovery");
    }
    await page.waitForTimeout(500);
    page.off("request",onConflictRequest);
    assert.ok(conflictApiRequests.every(item=>item.method==="GET"),
      "Conflict Review must be read-only; observed non-GET API requests: "+JSON.stringify(conflictApiRequests));
    const conflictReviewResult = {
      opened:true,
      cards:conflictCards,
      state:conflictCards===0?"no_pending_conflicts":"review_cards_rendered",
      apiMethods:[...new Set(conflictApiRequests.map(item=>item.method))]
    };

    assert.deepEqual(pageErrors,[],"Browser JavaScript errors occurred: "+pageErrors.join(" | "));
    console.log(JSON.stringify({
      result:"PASS",
      authSession:"real Supabase browser session verified (token not logged)",
      role:auth.role,
      lotTableReads:auth.lotReads,
      modules:moduleResults,
      auditViewer:"readable",
      conflictReview:conflictReviewResult,
      pageErrors:0,
      writesPerformed:0
    },null,2));
  } finally {
    await context.close();
    await browser.close();
  }
}

main().catch(error => {
  console.error("TEST 2 browser/Auth E2E failed:",error.message);
  process.exitCode=1;
});
