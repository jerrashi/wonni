"use strict";
// One stock number per variation (quantityVariesBySubVariation === false):
// a sale of one size moves every size under the same variation, on the doc and
// on every platform, and the platform the sale came from still gets the siblings.
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { _internal } = require("../sales");
const { applyQuantityDelta, cascade, applyMercariFlags, setEbayRequest } = _internal;
const tiktok = require("../tiktok_listing");

const UID = "user_1";

// Hanni/Hyein × S/M, 3 Hanni shirts in any size, 1 Hyein.
function pooled(overrides = {}) {
  const v = (m, s, q, extra = {}) => ({
    id: `${m}${s}`, sku: `${m}-${s}`, quantity: q, active: true, optionValues: { Member: m, Size: s }, ...extra,
  });
  return {
    userId: UID, title: "Tee", hasVariants: true, saleStatus: "active", crossPostStatus: {},
    quantityVariesByVariant: true, quantityVariesBySubVariation: false,
    options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M"] }],
    variants: [v("Hanni", "S", 3), v("Hanni", "M", 3), v("Hyein", "S", 1), v("Hyein", "M", 1)],
    ...overrides,
  };
}

test("a sale of Hanni S moves Hanni M too; Hyein untouched", async () => {
  const db = new FakeFirestore({ products: { p1: pooled() } });
  const r = await applyQuantityDelta(db, "p1", UID, "Hanni-S", -1);
  assert.equal(r.newQuantity, 2);
  const stored = db.peek("products", "p1");
  assert.deepEqual(stored.variants.map((v) => v.quantity), [2, 2, 1, 1]);
  assert.equal(stored.saleStatus, "active");
});

test("selling the last Hyein zeroes both Hyein sizes", async () => {
  const db = new FakeFirestore({ products: { p1: pooled() } });
  const r = await applyQuantityDelta(db, "p1", UID, "Hyein-M", -1);
  assert.equal(r.soldOut, true);
  assert.deepEqual(db.peek("products", "p1").variants.map((v) => v.quantity), [3, 3, 0, 0]);
});

test("regression: sizes still vary on their own when the flag is unset", async () => {
  const p = pooled();
  delete p.quantityVariesBySubVariation;
  const db = new FakeFirestore({ products: { p1: p } });
  await applyQuantityDelta(db, "p1", UID, "Hanni-S", -1);
  assert.deepEqual(db.peek("products", "p1").variants.map((v) => v.quantity), [2, 3, 1, 1]);
});

test("cascade: an eBay sale of Hanni S still pushes Hanni M to eBay (eBay only moved S)", async () => {
  const sent = [];
  setEbayRequest(async (_uid, method, path, body) => { sent.push({ path, body }); return { responses: [] }; });
  try {
    const product = pooled({ crossPostStatus: { ebay: "active" } });
    product.variants = product.variants.map((v) => ({ ...v, ebayOfferId: `O-${v.id}`, ebayVariantSku: `E${v.id}` }));
    product.variants[0].quantity = 2; product.variants[1].quantity = 2;
    const db = new FakeFirestore({ products: { p1: product } });
    const res = await cascade(db, UID, product, "p1", { variantSku: "Hanni-S", newQuantity: 2, soldOut: false, soldOnPlatform: "ebay" });
    assert.equal(res.platforms.ebay, "updated");
    const reqs = sent.find((c) => c.path.endsWith("/bulk_update_price_quantity")).body.requests;
    assert.deepEqual(reqs.map((r) => r.offers[0].offerId), ["O-HanniS", "O-HanniM"]);
    assert.ok(reqs.every((r) => r.offers[0].availableQuantity === 2));
  } finally {
    setEbayRequest(null);
  }
});

test("Mercari: every Hanni listing is flagged, no Hyein one", () => {
  const p = pooled();
  p.variants = p.variants.map((v) => ({ ...v, mercariListingId: `m-${v.id}` }));
  const upd = {};
  applyMercariFlags(p, upd, { variantSku: "Hanni-M", soldOut: true, soldOnPlatform: "ebay" });
  assert.deepEqual(upd.variants.map((v) => !!v.pendingMercariDeactivation), [true, true, false, false]);
});

test("TikTok: the stock update covers every Hanni SKU", async () => {
  const p = pooled({ tiktokProductId: "T1", tiktokWarehouseId: "W" });
  p.variants = p.variants.map((v) => ({ ...v, tiktokSkuId: `tt-${v.id}` }));
  const calls = [];
  await tiktok._internal.pushTiktokQuantity(UID, p, { variantSku: "Hanni-S", newQuantity: 2 }, {
    client: { request: async (_m, _p, { body }) => { calls.push(body); return {}; } },
  });
  assert.deepEqual(calls[0].skus.map((s) => s.id), ["tt-HanniS", "tt-HanniM"]);
});
