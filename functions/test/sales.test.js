/**
 * sales.test.js — unit coverage for the sale-write + quantity-cascade core.
 *
 * Runs on `node --test`, no emulator. Exercises the pure-ish `_internal`
 * functions from sales.js against the in-memory FakeFirestore. Every test
 * whose name starts "regression:" pins a bug found in review on 2026-09-08
 * (see memory `backend-consolidation`).
 */

"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { FakeFirestore } = require("./helpers/fake-firestore");
const { _internal } = require("../sales");
const { BUILT_IN_SALE_STAGES } = require("../sale_stages");

const {
  applyQuantityDelta, cascade, resolveStock, recordSaleCore, toTimestamp,
  shouldAdvanceStatus, applyMercariFlags, updateSaleStatusCore, reassignSaleStageCore,
} = _internal;

const UID = "user_1";

/** A no-variant product with `quantity` in stock. */
function plainProduct(overrides = {}) {
  return {
    userId: UID,
    title: "Plain Tee",
    images: ["https://cdn.example/tee.jpg"],
    quantity: 3,
    saleStatus: "active",
    crossPostStatus: {},
    ...overrides,
  };
}

/** A 2-variant product (S / M), each with its own quantity + eBay pointers. */
function variantProduct(overrides = {}) {
  return {
    userId: UID,
    title: "Variant Tee",
    hasVariants: true,
    quantityVariesByVariant: true,
    variants: [
      { id: "vS", sku: "TEE-S", quantity: 2, active: true, optionValues: { Size: "S" } },
      { id: "vM", sku: "TEE-M", quantity: 4, active: true, optionValues: { Size: "M" } },
    ],
    saleStatus: "active",
    crossPostStatus: {},
    ...overrides,
  };
}

// ── resolveStock ────────────────────────────────────────────────────────────

test("resolveStock: no-variant product reads product.quantity", () => {
  assert.deepEqual(resolveStock(plainProduct({ quantity: 5 }), null), {
    scope: "product",
    qty: 5,
    variantIndex: -1,
  });
});

test("resolveStock: no-variant product with no quantity defaults to 1", () => {
  const p = plainProduct();
  delete p.quantity;
  assert.equal(resolveStock(p, null).qty, 1);
});

test("resolveStock: variant product resolves the matching sku", () => {
  const r = resolveStock(variantProduct(), "TEE-M");
  assert.equal(r.scope, "variant");
  assert.equal(r.qty, 4);
  assert.equal(r.variantIndex, 1);
});

test("resolveStock: variant product with no sku / unknown sku → qty null", () => {
  assert.equal(resolveStock(variantProduct(), null).qty, null);
  assert.equal(resolveStock(variantProduct(), "TEE-XL").qty, null);
});

test("resolveStock: quantityVariesByVariant:false reads the shared product.quantity regardless of which variant sold", () => {
  const p = variantProduct({ quantity: 2, quantityVariesByVariant: false });
  const r = resolveStock(p, "TEE-M");
  assert.equal(r.scope, "product");
  assert.equal(r.qty, 2);
  assert.equal(r.variantIndex, -1);
});

// ── applyQuantityDelta ──────────────────────────────────────────────────────

test("applyQuantityDelta: decrements a no-variant product and flips status at 0", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct({ quantity: 1 }) } });
  const r = await applyQuantityDelta(db, "p1", UID, null, -1);
  assert.equal(r.previousQuantity, 1);
  assert.equal(r.newQuantity, 0);
  assert.equal(r.soldOut, true);
  assert.equal(db.peek("products", "p1").quantity, 0);
  assert.equal(db.peek("products", "p1").saleStatus, "sold");
});

test("applyQuantityDelta: decrement never goes below zero", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct({ quantity: 0 }) } });
  const r = await applyQuantityDelta(db, "p1", UID, null, -1);
  assert.equal(r.newQuantity, 0);
});

test("applyQuantityDelta: variant decrement only touches its own variant, keeps the array", async () => {
  const db = new FakeFirestore({ products: { p1: variantProduct() } });
  const r = await applyQuantityDelta(db, "p1", UID, "TEE-S", -1);
  assert.equal(r.newQuantity, 1);
  const stored = db.peek("products", "p1");
  assert.ok(Array.isArray(stored.variants), "variants must stay an array");
  assert.equal(stored.variants[0].quantity, 1);
  assert.equal(stored.variants[1].quantity, 4, "other variant untouched");
  assert.equal(stored.saleStatus, "active", "still stock in TEE-M");
});

test("applyQuantityDelta: variant product goes sold only when every active variant hits 0", async () => {
  const db = new FakeFirestore({
    products: { p1: variantProduct({ variants: [
      { id: "vS", sku: "TEE-S", quantity: 1, active: true },
      { id: "vM", sku: "TEE-M", quantity: 0, active: true },
    ] }) },
  });
  const r = await applyQuantityDelta(db, "p1", UID, "TEE-S", -1);
  assert.equal(r.newQuantity, 0);
  assert.equal(db.peek("products", "p1").saleStatus, "sold");
});

test("applyQuantityDelta: rejects a product owned by someone else", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct({ userId: "someone_else" }) } });
  await assert.rejects(() => applyQuantityDelta(db, "p1", UID, null, -1), /Not your product/);
});

test("regression: applyQuantityDelta on a variant product with no sku SKIPS (must not push qty 0)", async () => {
  // Bug 2026-09-08: this returned newQuantity:null which the cascade treated as
  // 0 and pushed to eBay/Etsy, deactivating a live multi-variant listing.
  const db = new FakeFirestore({ products: { p1: variantProduct() } });
  const r = await applyQuantityDelta(db, "p1", UID, null, -1);
  assert.equal(r.skipped, "no-variant-match");
  assert.equal(r.newQuantity, null);
  // nothing written
  assert.deepEqual(db.peek("products", "p1").variants.map((v) => v.quantity), [2, 4]);
});

test("regression: zeroAll zeros every active variant (markSoldOutAndCascade path)", async () => {
  // Bug 2026-09-08: markSoldOut on a variant product only zeroed one bucket.
  const db = new FakeFirestore({ products: { p1: variantProduct({ variants: [
    { id: "vS", sku: "TEE-S", quantity: 2, active: true },
    { id: "vM", sku: "TEE-M", quantity: 4, active: true },
    { id: "vL", sku: "TEE-L", quantity: 9, active: false },
  ] }) } });
  const r = await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  assert.equal(r.soldOut, true);
  const stored = db.peek("products", "p1");
  assert.deepEqual(stored.variants.map((v) => v.quantity), [0, 0, 9], "inactive variant left alone");
  assert.equal(stored.saleStatus, "sold");
});

// ── cascade ─────────────────────────────────────────────────────────────────

test("cascade: skips every platform that isn't active", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct() } });
  const r = await cascade(db, UID, plainProduct(), "p1", {
    variantSku: null, newQuantity: 2, soldOut: false, soldOnPlatform: "manual",
  });
  assert.deepEqual(r.platforms, { ebay: "skipped", etsy: "skipped", tiktok: "skipped", mercari: "skipped" });
});

test("regression: a Mercari-origin sale still sets pendingMercariRelist", async () => {
  // Bug 2026-09-08: the cascade for-loop `continue`d on p === soldOnPlatform,
  // so a sale that happened ON Mercari never got its relist flag — dead code.
  const product = plainProduct({ crossPostStatus: { mercari: "active" } });
  const db = new FakeFirestore({ products: { p1: product } });
  const r = await cascade(db, UID, product, "p1", {
    variantSku: null, newQuantity: 2, soldOut: false, soldOnPlatform: "mercari",
  });
  assert.equal(r.platforms.mercari, "pending-manual");
  assert.equal(db.peek("products", "p1").pendingMercariRelist, true);
});

test("cascade: a Mercari listing that sold out gets pendingMercariDeactivation", async () => {
  const product = plainProduct({ crossPostStatus: { mercari: "active" } });
  const db = new FakeFirestore({ products: { p1: product } });
  await cascade(db, UID, product, "p1", {
    variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: "ebay",
  });
  assert.equal(db.peek("products", "p1").pendingMercariDeactivation, true);
});

// ── per-variation Mercari flags (one Mercari listing per size) ───────────────

/** Variant product where each variant is its own Mercari listing. */
function mercariVariantProduct(overrides = {}) {
  return {
    userId: UID, title: "Mercari Variant Tee", hasVariants: true, quantityVariesByVariant: true,
    variants: [
      { id: "vS", sku: "TEE-S", quantity: 2, active: true, crossPostListingIds: { mercari: "m_s" } },
      { id: "vM", sku: "TEE-M", quantity: 4, active: true, crossPostListingIds: { mercari: "m_m" } },
    ],
    crossPostStatus: {}, saleStatus: "active", ...overrides,
  };
}

test("cascade: one variant selling out flags only that variant's Mercari listing", async () => {
  const product = mercariVariantProduct({ variants: [
    { id: "vS", sku: "TEE-S", quantity: 0, active: true, crossPostListingIds: { mercari: "m_s" } },
    { id: "vM", sku: "TEE-M", quantity: 4, active: true, crossPostListingIds: { mercari: "m_m" } },
  ] });
  const db = new FakeFirestore({ products: { p1: product } });
  const r = await cascade(db, UID, product, "p1", {
    variantSku: "TEE-S", newQuantity: 0, soldOut: false, soldOnPlatform: "ebay",
  });
  assert.equal(r.platforms.mercari, "pending-manual");
  const v = db.peek("products", "p1").variants;
  assert.equal(v[0].pendingMercariDeactivation, true);
  assert.equal(v[1].pendingMercariDeactivation, undefined, "in-stock variant untouched");
  assert.equal(db.peek("products", "p1").pendingMercariDeactivation, undefined, "not a whole-product flag");
});

test("cascade: a Mercari-origin variant sale with stock left flags that variant for relist", async () => {
  const product = mercariVariantProduct();
  const db = new FakeFirestore({ products: { p1: product } });
  await cascade(db, UID, product, "p1", {
    variantSku: "TEE-M", newQuantity: 3, soldOut: false, soldOnPlatform: "mercari",
  });
  const v = db.peek("products", "p1").variants;
  assert.equal(v[1].pendingMercariRelist, true);
  assert.equal(v[0].pendingMercariRelist, undefined);
});

test("regression: GUI mark-out-of-stock deactivates EVERY per-variation Mercari listing", async () => {
  // The user flow: "mark out of stock" in the Wonni GUI on a product that's on
  // Mercari must end all of its per-size listings, not just one.
  const product = mercariVariantProduct({ variants: [
    { id: "vS", sku: "TEE-S", quantity: 0, active: true, crossPostListingIds: { mercari: "m_s" } },
    { id: "vM", sku: "TEE-M", quantity: 0, active: true, crossPostListingIds: { mercari: "m_m" } },
  ] });
  const db = new FakeFirestore({ products: { p1: product } });
  await cascade(db, UID, product, "p1", {
    variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null,
  });
  const v = db.peek("products", "p1").variants;
  assert.equal(v[0].pendingMercariDeactivation, true);
  assert.equal(v[1].pendingMercariDeactivation, true);
});

test("applyMercariFlags: no-op when the product/variant has no Mercari listing", () => {
  const upd = {};
  assert.equal(
    applyMercariFlags(variantProduct(), upd, { variantSku: "TEE-S", soldOut: false, soldOnPlatform: "ebay" }),
    "skipped",
  );
  assert.deepEqual(upd, {});
});

test("applyMercariFlags: shared pool flags EVERY Mercari-listed variant, not just the one that sold", () => {
  const p = variantProduct({
    quantityVariesByVariant: false,
    variants: [
      { id: "vS", sku: "TEE-S", quantity: 2, active: true, optionValues: { Size: "S" }, mercariListingId: "m1" },
      { id: "vM", sku: "TEE-M", quantity: 2, active: true, optionValues: { Size: "M" }, mercariListingId: "m2" },
    ],
  });
  const upd = {};
  // Sold on eBay, pool now at 0 — both Mercari variant listings must be
  // flagged for deactivation, even though only "TEE-M" sold.
  const outcome = applyMercariFlags(p, upd, { variantSku: "TEE-M", soldOut: true, soldOnPlatform: "ebay" });
  assert.equal(outcome, "pending-manual");
  assert.equal(upd.variants[0].pendingMercariDeactivation, true);
  assert.equal(upd.variants[1].pendingMercariDeactivation, true);
});

// ── recordSaleCore ──────────────────────────────────────────────────────────

test("recordSaleCore: new sale writes the canonical doc + decrements stock", async () => {
  const product = plainProduct({ quantity: 3, tags: ["kpop", "tee"] });
  const db = new FakeFirestore({ products: { p1: product } });
  const { saleId, created, cascade: casc } = await recordSaleCore(db, UID, {
    platform: "manual",
    productId: "p1",
    soldPrice: 25,
    quantity: 1,
    source: "manual",
    cascade: true,
  }, product);

  assert.equal(created, true);
  const sale = db.peek("sales", saleId);
  assert.equal(sale.priceSoldFor, 25);
  assert.equal(sale.userId, UID);
  assert.equal(sale.listingTitle, "Plain Tee");
  assert.equal(sale.thumbnailUrl, "https://cdn.example/tee.jpg");
  assert.deepEqual(sale.productTags, ["kpop", "tee"]);
  assert.equal(sale.status, "pending");
  assert.equal(sale.source, "manual");
  assert.equal(db.peek("products", "p1").quantity, 2);
  assert.equal(casc.previousQuantity, 3);
  assert.equal(casc.newQuantity, 2);
});

test("recordSaleCore: dedupes on platform + platformOrderId", async () => {
  const product = plainProduct({ quantity: 3 });
  const db = new FakeFirestore({ products: { p1: product } });
  const first = await recordSaleCore(db, UID, {
    platform: "mercari", productId: "p1", soldPrice: 20, platformOrderId: "ORD9", cascade: true,
  }, product);
  const second = await recordSaleCore(db, UID, {
    platform: "mercari", productId: "p1", soldPrice: 20, platformOrderId: "ORD9", cascade: true,
  }, db.peek("products", "p1"));

  assert.equal(first.created, true);
  assert.equal(second.created, false);
  assert.equal(first.saleId, "mercari_ORD9");
  assert.equal(db.peek("products", "p1").quantity, 2, "second call must NOT decrement again");
});

test("regression: re-recording a sale is merge-ADD only", async () => {
  // Bug 2026-09-08: lifecycle fields written unconditionally reset shipped→pending.
  // Fix 2026-09-09: a re-record backfills snapshots, overwrites mutable fields
  // only when it carries a value, and never nulls stored data.
  const product = plainProduct({ quantity: 3 });
  const db = new FakeFirestore({
    products: { p1: product },
    sales: {
      mercari_ORD1: {
        userId: UID, productId: "p1", platform: "mercari", platformOrderId: "ORD1",
        priceSoldFor: 20, quantity: 1, status: "shipped", source: "mercari-scan",
        createdAt: "T0", trackingNumber: "1Z-EXISTING", carrier: "USPS",
        listingTitle: "Frozen Title",
      },
    },
  });
  const res = await recordSaleCore(db, UID, {
    platform: "mercari", productId: "p1", soldPrice: 22, platformOrderId: "ORD1", cascade: true,
  }, product);

  assert.equal(res.created, false);
  const sale = db.peek("sales", "mercari_ORD1");
  assert.equal(sale.status, "shipped", "lifecycle status preserved");
  assert.equal(sale.source, "mercari-scan", "source preserved");
  assert.equal(sale.createdAt, "T0", "createdAt preserved");
  assert.equal(sale.trackingNumber, "1Z-EXISTING", "blank pass does NOT null stored tracking");
  assert.equal(sale.carrier, "USPS");
  assert.equal(sale.listingTitle, "Frozen Title", "snapshot fields are not refreshed once set");
  assert.equal(sale.priceSoldFor, 22, "a value the pass carries still overwrites");
});

test("re-record: a pass WITH a value overwrites; forward status advances; backfills fill gaps", async () => {
  const db = new FakeFirestore({
    sales: {
      ebay_A1: {
        userId: UID, productId: "p1", platform: "ebay", platformOrderId: "A1",
        priceSoldFor: 40, quantity: 1, status: "pending", source: "ebay-poll", createdAt: "T0",
      },
    },
  });
  await recordSaleCore(db, UID, {
    platform: "ebay", productId: "p1", soldPrice: 40, platformOrderId: "A1",
    trackingNumber: "1Z999", carrier: "UPS", takeHome: 33.5, status: "shipped",
    listingTitle: "Backfilled Title",
  }, null);

  const sale = db.peek("sales", "ebay_A1");
  assert.equal(sale.status, "shipped", "pending → shipped advances");
  assert.equal(sale.trackingNumber, "1Z999");
  assert.equal(sale.takeHome, 33.5);
  assert.equal(sale.listingTitle, "Backfilled Title", "snapshot backfilled because it was absent");
});

test("re-record: status never moves backward or out of a terminal state", async () => {
  const db = new FakeFirestore({
    sales: {
      ebay_A1: { userId: UID, platform: "ebay", platformOrderId: "A1", priceSoldFor: 10, status: "complete" },
      ebay_A2: { userId: UID, platform: "ebay", platformOrderId: "A2", priceSoldFor: 10, status: "cancelled" },
    },
  });
  await recordSaleCore(db, UID, { platform: "ebay", soldPrice: 10, platformOrderId: "A1", status: "shipped" }, null);
  await recordSaleCore(db, UID, { platform: "ebay", soldPrice: 10, platformOrderId: "A2", status: "shipped" }, null);
  assert.equal(db.peek("sales", "ebay_A1").status, "complete", "no backward move");
  assert.equal(db.peek("sales", "ebay_A2").status, "cancelled", "terminal state sticks");
});

test("re-record: a sale that reappears through sync is un-deleted", async () => {
  const db = new FakeFirestore({
    sales: {
      ebay_A1: {
        userId: UID, platform: "ebay", platformOrderId: "A1", priceSoldFor: 10,
        status: "pending", isDeleted: true, deletedAt: "T0",
      },
    },
  });
  await recordSaleCore(db, UID, { platform: "ebay", soldPrice: 10, platformOrderId: "A1" }, null);
  const sale = db.peek("sales", "ebay_A1");
  assert.equal(sale.isDeleted, undefined);
  assert.equal(sale.deletedAt, undefined);
});

test("re-record: soldAt is not overwritten by a pass that omits it", async () => {
  const original = toTimestamp("2026-01-01T00:00:00.000Z");
  const db = new FakeFirestore({
    sales: {
      ebay_A1: {
        userId: UID, platform: "ebay", platformOrderId: "A1", priceSoldFor: 10,
        status: "pending", soldAt: { _seconds: original.seconds, _nanoseconds: 0 },
      },
    },
  });
  await recordSaleCore(db, UID, { platform: "ebay", soldPrice: 10, platformOrderId: "A1" }, null);
  assert.equal(db.peek("sales", "ebay_A1").soldAt._seconds, original.seconds, "original sold time kept");
});

test("shouldAdvanceStatus: forward-only, terminal-wins", () => {
  assert.equal(shouldAdvanceStatus("pending", "shipped"), true);
  assert.equal(shouldAdvanceStatus("shipped", "pending"), false);
  assert.equal(shouldAdvanceStatus("pending", "cancelled"), true);
  assert.equal(shouldAdvanceStatus("complete", "shipped"), false);
  assert.equal(shouldAdvanceStatus("cancelled", "shipped"), false);
  assert.equal(shouldAdvanceStatus("pending", null), false);
  assert.equal(shouldAdvanceStatus("pending", "bogus"), false);
});

test("regression: recordSaleCore on a variant product with no sku records the sale but skips the cascade", async () => {
  const product = variantProduct();
  const db = new FakeFirestore({ products: { p1: product } });
  const { created, cascade: casc } = await recordSaleCore(db, UID, {
    platform: "manual", productId: "p1", soldPrice: 30, cascade: true,
  }, product);

  assert.equal(created, true);
  assert.equal(casc.newQuantity, null, "no bucket to decrement");
  assert.deepEqual(db.peek("products", "p1").variants.map((v) => v.quantity), [2, 4], "stock untouched");
});

test("recordSaleCore: cascade:false records the sale without touching stock", async () => {
  const product = plainProduct({ quantity: 3 });
  const db = new FakeFirestore({ products: { p1: product } });
  const { created, cascade: casc } = await recordSaleCore(db, UID, {
    platform: "manual", productId: "p1", soldPrice: 10, cascade: false,
  }, product);
  assert.equal(created, true);
  assert.equal(casc, null);
  assert.equal(db.peek("products", "p1").quantity, 3);
});

test("recordSaleCore: a manual sale with no product still writes a row", async () => {
  const db = new FakeFirestore({});
  const { saleId, created } = await recordSaleCore(db, UID, {
    platform: "manual", productId: null, soldPrice: 15, listingTitle: "Yard-sale mug", cascade: true,
  }, null);
  assert.equal(created, true);
  assert.equal(db.peek("sales", saleId).listingTitle, "Yard-sale mug");
  assert.equal(db.peek("sales", saleId).productId, null);
});

// ── toTimestamp ─────────────────────────────────────────────────────────────

test("toTimestamp: accepts null (→ now), epoch ms, and ISO strings", () => {
  assert.ok(toTimestamp(null));
  assert.equal(toTimestamp(1_700_000_000_000).toMillis(), 1_700_000_000_000);
  assert.equal(toTimestamp("2026-01-02T03:04:05.000Z").toDate().toISOString(), "2026-01-02T03:04:05.000Z");
});

// ── updateSaleStatusCore ─────────────────────────────────────────────────────
// The manual stage-board move (docs/specs/2026-09-11-stage-board-and-revenue-
// accounting.md §1/§6) — kanban drag or spreadsheet dropdown.

test("updateSaleStatusCore: moves a sale to a built-in bucket", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "pending" } },
    users: { [UID]: {} }, // no custom saleStages yet → falls back to built-ins
  });
  const result = await updateSaleStatusCore(db, UID, { saleId: "s1", status: "shipped" });
  assert.deepEqual(result, { success: true });
  assert.equal(db.peek("sales", "s1").status, "shipped");
});

test("updateSaleStatusCore: accepts a user's custom bucket key", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "pending" } },
    users: { [UID]: { saleStages: [...BUILT_IN_SALE_STAGES, { key: "awaiting_parts", label: "Awaiting Parts" }] } },
  });
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "awaiting_parts" });
  assert.equal(db.peek("sales", "s1").status, "awaiting_parts");
});

test("updateSaleStatusCore: rejects a status that isn't one of the user's stages", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "pending" } },
    users: { [UID]: {} },
  });
  await assert.rejects(
    () => updateSaleStatusCore(db, UID, { saleId: "s1", status: "made_up_bucket" }),
    /isn't one of your sale stages/,
  );
  assert.equal(db.peek("sales", "s1").status, "pending", "unchanged");
});

test("updateSaleStatusCore: rejects a sale owned by someone else", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: "someone_else", status: "pending" } },
    users: { [UID]: {} },
  });
  await assert.rejects(
    () => updateSaleStatusCore(db, UID, { saleId: "s1", status: "shipped" }),
    /Not your sale/,
  );
});

test("updateSaleStatusCore: rejects a missing sale", async () => {
  const db = new FakeFirestore({ users: { [UID]: {} } });
  await assert.rejects(
    () => updateSaleStatusCore(db, UID, { saleId: "ghost", status: "shipped" }),
    /Sale not found/,
  );
});

test("updateSaleStatusCore: allows moving to the permanent cancelled/returned keys even after relabeling", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "delivered" } },
    users: { [UID]: {
      saleStages: BUILT_IN_SALE_STAGES.map((s) => (s.key === "returned" ? { ...s, label: "Sent Back" } : s)),
    } },
  });
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "returned" });
  assert.equal(db.peek("sales", "s1").status, "returned");
});

// ── reassignSaleStageCore ────────────────────────────────────────────────────
// Settings' "delete a custom bucket" flow — bulk-move every sale out of a
// bucket before it's removed from saleStages.

test("reassignSaleStageCore: moves every matching sale, leaves others untouched", async () => {
  const db = new FakeFirestore({
    sales: {
      s1: { userId: UID, status: "awaiting_parts" },
      s2: { userId: UID, status: "awaiting_parts" },
      s3: { userId: UID, status: "pending" },
    },
    users: { [UID]: { saleStages: [...BUILT_IN_SALE_STAGES, { key: "awaiting_parts", label: "Awaiting Parts" }] } },
  });
  const result = await reassignSaleStageCore(db, UID, { fromKey: "awaiting_parts", toKey: "pending" });
  assert.deepEqual(result, { success: true, count: 2 });
  assert.equal(db.peek("sales", "s1").status, "pending");
  assert.equal(db.peek("sales", "s2").status, "pending");
  assert.equal(db.peek("sales", "s3").status, "pending", "already there, untouched value same");
});

test("reassignSaleStageCore: zero matches still succeeds with count 0", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "pending" } },
    users: { [UID]: {} },
  });
  const result = await reassignSaleStageCore(db, UID, { fromKey: "awaiting_parts", toKey: "pending" });
  assert.deepEqual(result, { success: true, count: 0 });
});

test("reassignSaleStageCore: rejects fromKey === toKey", async () => {
  const db = new FakeFirestore({ users: { [UID]: {} } });
  await assert.rejects(
    () => reassignSaleStageCore(db, UID, { fromKey: "pending", toKey: "pending" }),
    /must be different/,
  );
});

test("reassignSaleStageCore: rejects a toKey that isn't one of the user's current sale stages", async () => {
  const db = new FakeFirestore({ users: { [UID]: {} } });
  await assert.rejects(
    () => reassignSaleStageCore(db, UID, { fromKey: "awaiting_parts", toKey: "made_up" }),
    /isn't one of your sale stages/,
  );
});

test("reassignSaleStageCore: fromKey need not still be a current stage (normal mid-delete)", async () => {
  // By the time this runs the client hasn't saved the trimmed saleStages yet,
  // so fromKey ("awaiting_parts") is still technically present — but even if
  // it weren't, this call shouldn't care; only toKey is checked.
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "awaiting_parts" } },
    users: { [UID]: {} }, // fromKey isn't even in the (built-in-only) list here
  });
  const result = await reassignSaleStageCore(db, UID, { fromKey: "awaiting_parts", toKey: "returned" });
  assert.deepEqual(result, { success: true, count: 1 });
  assert.equal(db.peek("sales", "s1").status, "returned");
});

test("regression: reassignSaleStageCore never touches another user's sales", async () => {
  const db = new FakeFirestore({
    sales: {
      s1: { userId: UID, status: "awaiting_parts" },
      s2: { userId: "someone_else", status: "awaiting_parts" },
    },
    users: { [UID]: {} },
  });
  const result = await reassignSaleStageCore(db, UID, { fromKey: "awaiting_parts", toKey: "pending" });
  assert.equal(result.count, 1);
  assert.equal(db.peek("sales", "s2").status, "awaiting_parts", "other user's sale untouched");
});

// ── auto re-poll on terminal-status move (spec §4) ─────────────────────────

test("regression: moving an eBay sale to returned triggers a take-home refetch", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "delivered", platform: "ebay", platformOrderId: "05-1" } },
    users: { [UID]: {} },
  });
  const calls = [];
  const refetchTakeHome = async (_db, uid, saleRef, sale) => {
    calls.push({ uid, saleId: saleRef.id, platform: sale.platform });
    return null;
  };
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "returned" }, { refetchTakeHome });
  assert.equal(calls.length, 1);
  assert.deepEqual(calls[0], { uid: UID, saleId: "s1", platform: "ebay" });
});

test("regression: moving an Etsy sale to cancelled triggers a take-home refetch", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "shipped", platform: "etsy", platformOrderId: "999" } },
    users: { [UID]: {} },
  });
  let calls = 0;
  const refetchTakeHome = async () => { calls++; return null; };
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "cancelled" }, { refetchTakeHome });
  assert.equal(calls, 1);
});

test("regression: a non-terminal move (e.g. to a custom bucket) never triggers a take-home refetch", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "pending", platform: "ebay", platformOrderId: "05-1" } },
    users: { [UID]: { saleStages: [...BUILT_IN_SALE_STAGES, { key: "awaiting_parts", label: "Awaiting Parts" }] } },
  });
  let calls = 0;
  const refetchTakeHome = async () => { calls++; return null; };
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "awaiting_parts" }, { refetchTakeHome });
  assert.equal(calls, 0);
});

test("regression: a Mercari/manual sale moving to returned never triggers a refetch (no take-home API)", async () => {
  const db = new FakeFirestore({
    sales: {
      s1: { userId: UID, status: "delivered", platform: "mercari", platformOrderId: "m-1" },
      s2: { userId: UID, status: "delivered", platform: "manual" },
    },
    users: { [UID]: {} },
  });
  let calls = 0;
  const refetchTakeHome = async () => { calls++; return null; };
  await updateSaleStatusCore(db, UID, { saleId: "s1", status: "returned" }, { refetchTakeHome });
  await updateSaleStatusCore(db, UID, { saleId: "s2", status: "cancelled" }, { refetchTakeHome });
  assert.equal(calls, 0);
});

test("regression: a failed take-home refetch never undoes the status move that already landed", async () => {
  const db = new FakeFirestore({
    sales: { s1: { userId: UID, status: "delivered", platform: "ebay", platformOrderId: "05-1" } },
    users: { [UID]: {} },
  });
  const refetchTakeHome = async () => { throw new Error("network blip"); };
  const result = await updateSaleStatusCore(db, UID, { saleId: "s1", status: "returned" }, { refetchTakeHome });
  assert.deepEqual(result, { success: true });
  assert.equal(db.peek("sales", "s1").status, "returned");
});

// ── listings/{id} mirror (the iOS app's Sold Out section reads this doc) ─────

function appListing(overrides = {}) {
  return { userId: UID, status: "active", quantity: 3, ...overrides };
}

test("regression: mark sold out moves the app's listing to sold with quantity 0", async () => {
  // Bug 2026-11-18: only products/{id} was written, so the listing stayed in
  // the app's active list at its old quantity.
  const db = new FakeFirestore({ products: { p1: plainProduct() }, listings: { p1: appListing() } });
  await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  const listing = db.peek("listings", "p1");
  assert.equal(listing.status, "sold");
  assert.equal(listing.quantity, 0);
  assert.ok(listing.soldAt instanceof Date);
});

test("listing mirror: a sale that leaves stock updates quantity and stays active", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct() }, listings: { p1: appListing() } });
  await applyQuantityDelta(db, "p1", UID, null, -1);
  const listing = db.peek("listings", "p1");
  assert.equal(listing.status, "active");
  assert.equal(listing.quantity, 2);
  assert.equal(listing.soldAt, undefined);
});

test("listing mirror: the last unit sold moves it to sold", async () => {
  const db = new FakeFirestore({
    products: { p1: plainProduct({ quantity: 1 }) },
    listings: { p1: appListing({ quantity: 1 }) },
  });
  await applyQuantityDelta(db, "p1", UID, null, -1);
  assert.equal(db.peek("listings", "p1").status, "sold");
});

test("listing mirror: restock returns a sold listing to active and clears soldAt", async () => {
  const db = new FakeFirestore({
    products: { p1: plainProduct({ quantity: 0, saleStatus: "sold" }) },
    listings: { p1: appListing({ status: "sold", quantity: 0, soldAt: new Date(0) }) },
  });
  await applyQuantityDelta(db, "p1", UID, null, 0, { force: 4 });
  const listing = db.peek("listings", "p1");
  assert.equal(listing.status, "active");
  assert.equal(listing.quantity, 4);
  assert.equal("soldAt" in listing, false);
});

test("listing mirror: per-variant stock mirrors the total left across active variants", async () => {
  const db = new FakeFirestore({ products: { p1: variantProduct() }, listings: { p1: appListing({ quantity: 6 }) } });
  await applyQuantityDelta(db, "p1", UID, "TEE-S", -1);
  const listing = db.peek("listings", "p1");
  assert.equal(listing.quantity, 5);
  assert.equal(listing.status, "active");
});

test("listing mirror: a draft keeps its draft status", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct() }, listings: { p1: appListing({ status: "draft" }) } });
  await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  const listing = db.peek("listings", "p1");
  assert.equal(listing.status, "draft");
  assert.equal(listing.quantity, 0);
});

test("listing mirror: a product with no listing doc still works (web-only product)", async () => {
  const db = new FakeFirestore({ products: { p1: plainProduct() } });
  const r = await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  assert.equal(r.soldOut, true);
  assert.equal(db.peek("listings", "p1"), undefined);
});

test("listing mirror: never writes a listing doc owned by someone else", async () => {
  const db = new FakeFirestore({
    products: { p1: plainProduct() },
    listings: { p1: appListing({ userId: "someone_else" }) },
  });
  await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  const listing = db.peek("listings", "p1");
  assert.equal(listing.status, "active");
  assert.equal(listing.quantity, 3);
});

// ── eBay push during mark-sold-out (2026-11-19) ──────────────────────────────
// Live logs 2026-11-17/18: both mark-sold-out runs hit eBay 25002 "You are not
// allowed to revise an ended item" (the items had sold on Mercari and the eBay
// listings were already ended), the failure was swallowed, and Wonni kept
// showing eBay as active.

const ENDED_BODY = {
  responses: [{
    statusCode: 400, sku: "p1", offerId: "311390543011",
    errors: [{ errorId: 25002, message: 'A user error has occurred. You are not allowed to revise an ended item "137841529712".' }],
  }],
};

function ebayProduct(overrides = {}) {
  return plainProduct({
    quantity: 0,
    ebayOfferId: "311390543011",
    ebayListingId: "137841529712",
    crossPostStatus: { ebay: "active", mercari: "active" },
    crossPostListingIds: { ebay: "137841529712", mercari: "m1" },
    ...overrides,
  });
}

function withEbay(fn) {
  _internal.setEbayRequest(fn);
  return () => _internal.setEbayRequest(null);
}

test("regression: an ended eBay listing counts as already sold out and stops showing as live", async () => {
  const restore = withEbay(async () => {
    const e = new Error("eBay API error (400)");
    e.body = ENDED_BODY;
    throw e;
  });
  try {
    const product = ebayProduct();
    const db = new FakeFirestore({ products: { p1: product } });
    const r = await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null });
    assert.equal(r.platforms.ebay, "ended");
    assert.deepEqual(r.errors, {});
    const stored = db.peek("products", "p1");
    assert.equal(stored.crossPostStatus.ebay, undefined);
    assert.equal(stored.crossPostListingIds.ebay, undefined);
    assert.equal(stored.ebayListingId, undefined);
    assert.equal(stored.ebayOfferId, "311390543011", "offer pointer kept for a re-post");
    assert.equal(stored.crossPostStatus.mercari, "active", "other platforms untouched");
  } finally { restore(); }
});

test("regression: a per-item bulk error inside an HTTP 200 is a failure, not 'updated'", async () => {
  const restore = withEbay(async () => ({
    responses: [{ statusCode: 500, errors: [{ errorId: 25001, message: "System error" }] }],
  }));
  try {
    const product = ebayProduct();
    const db = new FakeFirestore({ products: { p1: product } });
    const r = await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null });
    assert.equal(r.platforms.ebay, "failed");
    assert.equal(r.errors.ebay, "System error");
    assert.equal(db.peek("products", "p1").crossPostStatus.ebay, "active", "a real failure keeps the listing live");
  } finally { restore(); }
});

test("cascade: skipPlatforms leaves eBay and Mercari alone", async () => {
  let called = false;
  const restore = withEbay(async () => { called = true; return { responses: [] }; });
  try {
    const product = ebayProduct();
    const db = new FakeFirestore({ products: { p1: product } });
    const r = await cascade(db, UID, product, "p1", {
      variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null, skipPlatforms: ["ebay", "mercari"],
    });
    assert.equal(called, false);
    assert.equal(r.platforms.ebay, "skipped");
    assert.equal(r.platforms.mercari, "skipped");
    assert.equal(db.peek("products", "p1").pendingMercariDeactivation, undefined);
  } finally { restore(); }
});

test("regression: mark-sold-out on a per-variant product zeroes every variant's eBay offer", async () => {
  // Before: variantSku null fell through to a productId SKU lookup that doesn't
  // exist for a multi-variant listing, so eBay was silently skipped.
  const sent = [];
  const restore = withEbay(async (_uid, _m, _p, body) => { sent.push(...body.requests); return { responses: [] }; });
  try {
    const product = plainProduct({
      hasVariants: true, quantityVariesByVariant: true,
      variants: [
        { id: "vS", sku: "TEE-S", quantity: 0, active: true, ebayOfferId: "o1", ebayVariantSku: "p1vS" },
        { id: "vM", sku: "TEE-M", quantity: 0, active: true, ebayOfferId: "o2", ebayVariantSku: "p1vM" },
      ],
    });
    assert.equal(await _internal.pushEbayQuantity(UID, product, "p1", null, 0), "updated");
    assert.deepEqual(sent.map((r) => [r.offers[0].offerId, r.offers[0].availableQuantity]), [["o1", 0], ["o2", 0]]);
  } finally { restore(); }
});

test("regression: shared pool — an eBay sale of one size drops every other size on that eBay listing", async () => {
  // Before 2026-11-27 the cascade skipped the platform the sale came from, so the
  // sizes that didn't sell kept the old shared count on eBay (stock 15 → 14 in
  // Wonni, the other sizes still offered 15 on eBay).
  const sent = [];
  const restore = withEbay(async (_uid, _m, _p, body) => { sent.push(...body.requests); return { responses: [] }; });
  try {
    const product = plainProduct({
      hasVariants: true, quantityVariesByVariant: false, quantity: 14,
      crossPostStatus: { ebay: "active" }, crossPostListingIds: { ebay: "1" },
      variants: [
        { id: "vS", sku: "TEE-S", active: true, ebayOfferId: "o1", ebayVariantSku: "p1vS" },
        { id: "vM", sku: "TEE-M", active: true, ebayOfferId: "o2", ebayVariantSku: "p1vM" },
      ],
    });
    const db = new FakeFirestore({ products: { p1: product } });
    const r = await cascade(db, UID, product, "p1", { variantSku: "TEE-M", newQuantity: 14, soldOut: false, soldOnPlatform: "ebay" });
    assert.equal(r.platforms.ebay, "updated");
    assert.deepEqual(sent.map((q) => [q.offers[0].offerId, q.offers[0].availableQuantity]), [["o1", 14], ["o2", 14]]);
  } finally { restore(); }
});

test("per-variant stock: an eBay sale still leaves eBay alone (eBay already decremented that variant)", async () => {
  let called = false;
  const restore = withEbay(async () => { called = true; return { responses: [] }; });
  try {
    const product = plainProduct({
      hasVariants: true, quantityVariesByVariant: true,
      crossPostStatus: { ebay: "active" }, crossPostListingIds: { ebay: "1" },
      variants: [
        { id: "vS", sku: "TEE-S", quantity: 3, active: true, ebayOfferId: "o1", ebayVariantSku: "p1vS" },
        { id: "vM", sku: "TEE-M", quantity: 2, active: true, ebayOfferId: "o2", ebayVariantSku: "p1vM" },
      ],
    });
    const db = new FakeFirestore({ products: { p1: product } });
    const r = await cascade(db, UID, product, "p1", { variantSku: "TEE-M", newQuantity: 2, soldOut: false, soldOnPlatform: "ebay" });
    assert.equal(r.platforms.ebay, "skipped");
    assert.equal(called, false);
  } finally { restore(); }
});

test("regression: mark sold out remembers the stock so a restock starts from it (muffler 15 → 1)", async () => {
  const db = new FakeFirestore({
    products: { p1: plainProduct({ quantity: 15, quantityVariesByVariant: false }) },
    listings: { p1: { userId: UID, status: "active", quantity: 1 } },
  });
  const r = await applyQuantityDelta(db, "p1", UID, null, 0, { zeroAll: true });
  assert.equal(r.previousQuantity, 15);
  assert.equal(db.peek("products", "p1").quantityBeforeSoldOut, 15);
  assert.equal(db.peek("products", "p1").quantity, 0);
  assert.equal(db.peek("listings", "p1").quantityBeforeSoldOut, 15, "the app's copy carries it for the restock sheet");
  assert.equal(db.peek("listings", "p1").status, "sold");
});

// ── eBay sold-out setting (2026-12-03): "zero" (default) vs "end" ─────────────

function withEbayEnd(fn) {
  _internal.setEbayEnd(fn);
  return () => _internal.setEbayEnd(null);
}

const endSetting = (action) => ({ "users/user_1/sellingSettings": { default: { ebaySoldOutAction: action } } });

test("eBay sold-out setting: unset means quantity 0 (today's behavior)", async () => {
  const db = new FakeFirestore({});
  assert.equal(await _internal.ebaySoldOutAction(db, UID), "zero");
  const db2 = new FakeFirestore(endSetting("end"));
  assert.equal(await _internal.ebaySoldOutAction(db2, UID), "end");
});

test("eBay 'End listing': mark sold out withdraws the listing, keeps the offer, and flags it for restock", async () => {
  const ended = [];
  const restoreEnd = withEbayEnd(async (_uid, _product, productId) => { ended.push(productId); });
  let quantityPushed = false;
  const restore = withEbay(async () => { quantityPushed = true; return { responses: [] }; });
  try {
    const product = ebayProduct({ saleStatus: "sold" });
    const db = new FakeFirestore({ products: { p1: product }, ...endSetting("end") });
    const r = await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null });
    assert.deepEqual(ended, ["p1"]);
    assert.equal(quantityPushed, false, "no quantity push when the listing is ended");
    assert.equal(r.platforms.ebay, "ended");
    const stored = db.peek("products", "p1");
    assert.equal(stored.crossPostStatus.ebay, undefined);
    assert.equal(stored.ebayOfferId, "311390543011", "offer kept so the re-post reuses it");
    assert.equal(stored.ebayEndedWhenSoldOut, true);
  } finally { restore(); restoreEnd(); }
});

test("eBay 'End listing': the last unit selling ON eBay still ends the listing", async () => {
  const ended = [];
  const restoreEnd = withEbayEnd(async (_u, _p, id) => { ended.push(id); });
  try {
    const product = ebayProduct({ saleStatus: "sold" });
    const db = new FakeFirestore({ products: { p1: product }, ...endSetting("end") });
    const r = await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: "ebay" });
    assert.deepEqual(ended, ["p1"]);
    assert.equal(r.platforms.ebay, "ended");
  } finally { restoreEnd(); }
});

test("eBay 'End listing': one size running out on a per-size listing only zeroes that size", async () => {
  const ended = [];
  const restoreEnd = withEbayEnd(async (_u, _p, id) => { ended.push(id); });
  const sent = [];
  const restore = withEbay(async (_uid, _m, _p, body) => { sent.push(...body.requests); return { responses: [] }; });
  try {
    const product = plainProduct({
      hasVariants: true, quantityVariesByVariant: true, saleStatus: "active",
      crossPostStatus: { ebay: "active" }, crossPostListingIds: { ebay: "1" },
      variants: [
        { id: "vS", sku: "TEE-S", quantity: 0, active: true, ebayOfferId: "o1", ebayVariantSku: "p1vS" },
        { id: "vM", sku: "TEE-M", quantity: 2, active: true, ebayOfferId: "o2", ebayVariantSku: "p1vM" },
      ],
    });
    const db = new FakeFirestore({ products: { p1: product }, ...endSetting("end") });
    const r = await cascade(db, UID, product, "p1", { variantSku: "TEE-S", newQuantity: 0, soldOut: true, soldOnPlatform: "etsy" });
    assert.deepEqual(ended, []);
    assert.equal(r.platforms.ebay, "updated");
    assert.deepEqual(sent.map((q) => [q.offers[0].offerId, q.offers[0].availableQuantity]), [["o1", 0]]);
  } finally { restore(); restoreEnd(); }
});

test("eBay 'End listing': a failed withdraw is a failure and the listing stays live", async () => {
  const restoreEnd = withEbayEnd(async () => { throw new Error("eBay down"); });
  try {
    const product = ebayProduct({ saleStatus: "sold" });
    const db = new FakeFirestore({ products: { p1: product }, ...endSetting("end") });
    const r = await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null });
    assert.equal(r.platforms.ebay, "failed");
    assert.equal(r.errors.ebay, "eBay down");
    assert.equal(db.peek("products", "p1").crossPostStatus.ebay, "active");
    assert.equal(db.peek("products", "p1").ebayEndedWhenSoldOut, undefined);
  } finally { restoreEnd(); }
});

test("'Set quantity to 0': eBay closing the listing at 0 also flags it for restock", async () => {
  const restore = withEbay(async () => { const e = new Error("eBay API error (400)"); e.body = ENDED_BODY; throw e; });
  try {
    const product = ebayProduct({ saleStatus: "sold" });
    const db = new FakeFirestore({ products: { p1: product } });
    await cascade(db, UID, product, "p1", { variantSku: null, newQuantity: 0, soldOut: true, soldOnPlatform: null });
    assert.equal(db.peek("products", "p1").ebayEndedWhenSoldOut, true);
  } finally { restore(); }
});

test("restock re-posts an eBay listing that ended when it sold out, once", async () => {
  const reposted = [];
  _internal.setEbayRepost(async (_uid, id) => { reposted.push(id); return { listingId: "1" }; });
  try {
    const db = new FakeFirestore({
      products: { p1: plainProduct({ quantity: 0, saleStatus: "sold", ebayOfferId: "o", ebayEndedWhenSoldOut: true, crossPostStatus: {} }) },
    });
    const r = await _internal.restockCore(db, UID, { productId: "p1", quantity: 4 });
    assert.equal(r.ebay, "relisted");
    assert.deepEqual(reposted, ["p1"]);
    assert.equal(db.peek("products", "p1").ebayEndedWhenSoldOut, undefined, "flag cleared");
    await _internal.restockCore(db, UID, { productId: "p1", quantity: 5 });
    assert.deepEqual(reposted, ["p1"], "no second re-post");
  } finally { _internal.setEbayRepost(null); }
});

test("restock leaves eBay alone when the listing was removed by hand (no flag)", async () => {
  let called = false;
  _internal.setEbayRepost(async () => { called = true; });
  try {
    const db = new FakeFirestore({ products: { p1: plainProduct({ quantity: 0, saleStatus: "sold", crossPostStatus: {} }) } });
    const r = await _internal.restockCore(db, UID, { productId: "p1", quantity: 2 });
    assert.equal(called, false);
    assert.equal(r.ebay, null);
  } finally { _internal.setEbayRepost(null); }
});

// ── cancelled / returned give their stock back (syncSaleStock) ──────────────

test("syncSaleStock: entering cancelled/returned gives the units back once; leaving takes them again", async () => {
  const { FakeFirestore } = require("./helpers/fake-firestore");
  const { _internal } = require("../sales");
  const db = new FakeFirestore();
  const ref = db.collection("sales").doc("s1");
  const moves = [];
  const deps = { shiftStock: async (d) => moves.push(d) };
  let sale = { userId: "u", productId: "p", quantity: 2, status: "pending" };
  await ref.set(sale);

  assert.equal(await _internal.syncSaleStock(db, "u", ref, sale, "cancelled", deps), true);
  assert.deepEqual(moves, [2]);
  sale = (await ref.get()).data();
  assert.equal(sale.stockRestored, true);

  assert.equal(await _internal.syncSaleStock(db, "u", ref, { ...sale, status: "cancelled" }, "returned", deps), false); // cancelled -> returned: still not holding
  assert.deepEqual(moves, [2]);

  assert.equal(await _internal.syncSaleStock(db, "u", ref, { ...sale, status: "cancelled" }, "pending", deps), true);
  assert.deepEqual(moves, [2, -2]);
  assert.equal((await ref.get()).data().stockRestored, undefined);
});

test("syncSaleStock: a legacy cancelled sale (no flag) is never restocked again; no product = nothing to do", async () => {
  const { FakeFirestore } = require("./helpers/fake-firestore");
  const { _internal } = require("../sales");
  const db = new FakeFirestore();
  const ref = db.collection("sales").doc("s2");
  const moves = [];
  const deps = { shiftStock: async (d) => moves.push(d) };
  assert.equal(await _internal.syncSaleStock(db, "u", ref, { productId: "p", quantity: 1, status: "cancelled" }, "cancelled", deps), false);
  assert.equal(await _internal.syncSaleStock(db, "u", ref, { productId: null, quantity: 1, status: "pending" }, "cancelled", deps), false);
  assert.deepEqual(moves, []);
});
