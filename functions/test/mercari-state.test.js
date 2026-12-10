"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { mercariStateCore } = require("../mercari_state")._internal;
const { RequestSchemas } = require("../contracts");

const seed = ({ product = {}, listing = {}, noProduct, noListing, listingOwner = "u1" } = {}) => new FakeFirestore({
  ...(noProduct ? {} : { products: { p1: { userId: "u1", crossPostStatus: { ebay: "active" }, ...product } } }),
  ...(noListing ? {} : { listings: { p1: { userId: listingOwner, crossPostStatus: { ebay: "posted" }, ...listing } } }),
});
const run = (db, req) => mercariStateCore({ db, uid: "u1", productId: "p1", ...req });
const P = (db) => db.peek("products", "p1");
const L = (db) => db.peek("listings", "p1");

test("posted: both docs in their own words, other platforms kept", async () => {
  const db = seed();
  const r = await run(db, { action: "posted", mercariId: "m123", smartPricingLeftOn: true });
  assert.deepEqual(P(db).crossPostStatus, { ebay: "active", mercari: "active" });
  assert.equal(P(db).crossPostListingIds.mercari, "m123");
  assert.equal(P(db).crossPostUrls.mercari, "https://www.mercari.com/us/item/m123/");
  assert.deepEqual(L(db).crossPostStatus, { ebay: "posted", mercari: "posted" });
  assert.equal(L(db).crossPostListingIds.mercari, "m123");
  assert.equal(L(db).mercariSmartPricingOn, true);
  assert.equal(r.status, "posted");
});

test("posted without Smart Pricing left on clears the warning", async () => {
  const db = seed({ listing: { mercariSmartPricingOn: true } });
  await run(db, { action: "posted", mercariId: "m1" });
  assert.equal(L(db).mercariSmartPricingOn, undefined);
});

test("pending never overwrites a live status that arrived first", async () => {
  const db = seed({ product: { crossPostStatus: { mercari: "active" } }, listing: { crossPostStatus: { mercari: "posted" } } });
  const r = await run(db, { action: "pending" });
  assert.equal(P(db).crossPostStatus.mercari, "active");
  assert.equal(L(db).crossPostStatus.mercari, "posted");
  assert.equal(r.status, "posted");
});

test("pending, then timed out, leaves no Mercari status", async () => {
  const db = seed();
  assert.equal((await run(db, { action: "pending" })).status, "pending");
  assert.equal(L(db).crossPostStatus.mercari, "pending");
  await run(db, { action: "pendingTimedOut" });
  assert.deepEqual(P(db).crossPostStatus, { ebay: "active" });
  assert.deepEqual(L(db).crossPostStatus, { ebay: "posted" });
});

test("a timed-out pending never removes a real post", async () => {
  const db = seed({ listing: { crossPostStatus: { mercari: "posted" } } });
  await run(db, { action: "pendingTimedOut" });
  assert.equal(L(db).crossPostStatus.mercari, "posted");
});

test("unlink drops every Mercari pointer and reminder; includeSizes clears the sizes", async () => {
  const db = seed({
    product: {
      crossPostStatus: { ebay: "active", mercari: "active" }, crossPostListingIds: { mercari: "m1" },
      crossPostUrls: { mercari: "u" }, pendingMercariDeactivation: true,
      variants: [
        { id: "a", sku: "A", crossPostListingIds: { mercari: "ma" }, crossPostStatus: { mercari: "posted" }, mercariUrl: "x", pendingMercariRelist: true },
        { id: "b", sku: "B", quantity: 2 },
      ],
    },
    listing: { crossPostStatus: { ebay: "posted", mercari: "posted" }, crossPostListingIds: { mercari: "m1" }, mercariSmartPricingOn: true, pendingMercariDeactivation: true },
  });
  const r = await run(db, { action: "unlink", includeSizes: true });
  assert.deepEqual(P(db).crossPostStatus, { ebay: "active" });
  assert.deepEqual(P(db).crossPostListingIds, {});
  assert.equal(P(db).pendingMercariDeactivation, undefined);
  assert.deepEqual(P(db).variants[0], { id: "a", sku: "A", crossPostListingIds: {}, crossPostStatus: {} });
  assert.deepEqual(P(db).variants[1], { id: "b", sku: "B", quantity: 2 }, "a size not on Mercari is untouched");
  assert.deepEqual(L(db).crossPostStatus, { ebay: "posted" });
  assert.equal(L(db).mercariSmartPricingOn, undefined);
  assert.equal(L(db).pendingMercariDeactivation, undefined);
  assert.equal(r.status, null);
});

test("a size's link sets that variant only (whole array) and the listing's marker follows", async () => {
  const db = seed({ product: { variants: [{ id: "a", sku: "A" }, { id: "b", sku: "B", crossPostListingIds: { mercari: "mb" } }] } });
  await run(db, { action: "posted", variantId: "a", mercariId: "ma" });
  assert.equal(P(db).variants[0].crossPostListingIds.mercari, "ma");
  assert.equal(P(db).variants[0].crossPostStatus.mercari, "posted");
  assert.equal(P(db).variants[1].crossPostListingIds.mercari, "mb");
  assert.equal(L(db).crossPostStatus.mercari, "posted");
  assert.equal(P(db).crossPostStatus.mercari, undefined, "the product's own Mercari listing is separate");

  await run(db, { action: "unlink", variantId: "a" });
  assert.equal(L(db).crossPostStatus.mercari, "posted", "size b is still on Mercari");
  await run(db, { action: "unlink", variantId: "b" });
  assert.deepEqual(L(db).crossPostStatus, { ebay: "posted" });
});

test("an unknown size is refused", async () => {
  const db = seed({ product: { variants: [{ id: "a" }] } });
  await assert.rejects(run(db, { action: "posted", variantId: "zz", mercariId: "m" }), /size/);
});

test("handled clears only the named reminder", async () => {
  const db = seed({ product: { pendingMercariDeactivation: true, pendingMercariRelist: true }, listing: { pendingMercariDeactivation: true } });
  await run(db, { action: "handled", flags: ["deactivation"] });
  assert.equal(P(db).pendingMercariDeactivation, undefined);
  assert.equal(P(db).pendingMercariRelist, true);
  assert.equal(L(db).pendingMercariDeactivation, undefined);
});

test("smartPricing sets and clears the listing's warning only", async () => {
  const db = seed();
  await run(db, { action: "smartPricing", smartPricingLeftOn: true });
  assert.equal(L(db).mercariSmartPricingOn, true);
  assert.equal(P(db).mercariSmartPricingOn, undefined);
  await run(db, { action: "smartPricing", smartPricingLeftOn: false });
  assert.equal(L(db).mercariSmartPricingOn, undefined);
});

test("someone else's listing at the same id is never written", async () => {
  const db = seed({ listingOwner: "u2" });
  await run(db, { action: "posted", mercariId: "m1" });
  assert.equal(P(db).crossPostStatus.mercari, "active");
  assert.equal(L(db).crossPostStatus.mercari, undefined);
});

test("someone else's product is refused; nothing at all is not-found", async () => {
  const db = new FakeFirestore({ products: { p1: { userId: "u2" } } });
  await assert.rejects(run(db, { action: "pending" }), /Not your product/);
  await assert.rejects(run(new FakeFirestore({}), { action: "pending" }), /not found/);
});

test("a listing with no product doc still gets the app's copy", async () => {
  const db = seed({ noProduct: true });
  await run(db, { action: "posted", mercariId: "m1" });
  assert.equal(L(db).crossPostStatus.mercari, "posted");
  assert.equal(db.peek("products", "p1"), undefined);
});

test("posted needs an id; the contract refuses an unknown action", async () => {
  await assert.rejects(run(seed(), { action: "posted" }), /item id/);
  assert.equal(RequestSchemas.mercariListingState.safeParse({ productId: "p1", action: "delete" }).success, false);
  assert.equal(RequestSchemas.mercariListingState.safeParse({ productId: "p1", action: "posted", mercariId: "m1" }).success, true);
});

test("productUpdate copies the listing's Smart Pricing choice onto listings/{id}", () => {
  const { listingMirrorPatch } = require("../listing_shape");
  assert.deepEqual(listingMirrorPatch(["mercariSmartPricing"], { mercariSmartPricing: true }, {}), { mercariSmartPricing: true });
  assert.deepEqual(listingMirrorPatch(["mercariSmartPricing"], { mercariSmartPricing: null }, {}), { mercariSmartPricing: null });
});

test("remind sets the named reminder on both docs; it needs flags", async () => {
  const db = seed();
  await run(db, { action: "remind", flags: ["relist"] });
  assert.equal(P(db).pendingMercariRelist, true);
  assert.equal(L(db).pendingMercariRelist, true);
  assert.equal(P(db).pendingMercariDeactivation, undefined);
  await assert.rejects(run(db, { action: "remind" }), /flags/);
});
