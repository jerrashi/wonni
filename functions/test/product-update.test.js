"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { productUpdateCore, objectPathFor, mergeVariantPointers } = require("../product_update")._internal;
const { RequestSchemas } = require("../contracts");

const OURS = "https://storage.googleapis.com/wonni-app.firebasestorage.app/users/u1/p1/a.jpg";
const GONE = "https://storage.googleapis.com/wonni-app.firebasestorage.app/users/u1/p1/0.jpg";

const seed = (data) => new FakeFirestore({ products: { p1: { userId: "u1", title: "Old", listingPrice: 10, ...data } } });
const read = async (db) => (await db.collection("products").doc("p1").get()).data();

function deps({ fail = {}, missing = [] } = {}) {
  const calls = [];
  const mk = (p) => async (id) => { calls.push(`${p}:${id}`); if (fail[p]) throw new Error(fail[p]); };
  return {
    calls,
    deps: {
      now: () => new Date("2026-12-06T12:00:00Z"),
      photoExists: async (path) => !missing.some((m) => m.endsWith(path)),
      updaters: { ebay: mk("ebay"), etsy: mk("etsy"), tiktok: mk("tiktok") },
    },
  };
}
const run = (db, fields, d) => productUpdateCore({ db, uid: "u1", productId: "p1", fields, deps: d });

test("saves the fields and pushes to every live marketplace; Mercari needs the client", async () => {
  const db = seed({ crossPostStatus: { ebay: "active", etsy: "active", mercari: "active" } });
  const { calls, deps: d } = deps();
  const r = await run(db, { title: "New" }, d);
  assert.equal((await read(db)).title, "New");
  assert.deepEqual(calls.sort(), ["ebay:p1", "etsy:p1"]);
  assert.deepEqual(r.changed, ["title"]);
  assert.equal(r.platforms.ebay.state, "updated");
  assert.equal(r.platforms.mercari.state, "needsClient");
  assert.deepEqual(r.warnings, []);
  assert.equal((await read(db)).platformSync.ebay.state, "updated");
});

test("a field no marketplace shows saves without pushing", async () => {
  const db = seed({ crossPostStatus: { ebay: "active" } });
  const { calls, deps: d } = deps();
  const r = await run(db, { sourcePrice: 4 }, d);
  assert.equal(calls.length, 0);
  assert.deepEqual(r.platforms, {});
  assert.equal((await read(db)).sourcePrice, 4);
});

test("a draft saves through the same call and pushes nothing (it is live nowhere)", async () => {
  const db = seed({ isDraft: true });
  const { calls, deps: d } = deps();
  const r = await run(db, { title: "Draft title", brand: null, tags: ["kpop"] }, d);
  const doc = await read(db);
  assert.equal(doc.title, "Draft title");
  assert.equal(doc.brand, null, "a cleared field is cleared, not skipped");
  assert.equal(doc.isDraft, true);
  assert.equal(calls.length, 0);
  assert.deepEqual(r.platforms, {});
});

test("an unchanged save writes and pushes nothing", async () => {
  const db = seed({ crossPostStatus: { ebay: "active" } });
  const { calls, deps: d } = deps();
  const r = await run(db, { title: "Old" }, d);
  assert.deepEqual(r.changed, []);
  assert.equal(calls.length, 0);
});

test("one marketplace failing still updates the others and records why", async () => {
  const db = seed({ crossPostStatus: { ebay: "active", tiktok: "active" } });
  const { deps: d } = deps({ fail: { ebay: "eBay said no" } });
  const r = await run(db, { listingPrice: 12 }, d);
  assert.deepEqual(r.platforms.ebay, { state: "failed", message: "eBay said no" });
  assert.equal(r.platforms.tiktok.state, "updated");
  assert.equal((await read(db)).platformSync.ebay.message, "eBay said no");
});

test("regression: photos that were never uploaded save but push nothing (Avatar PS2, 2026-12-06)", async () => {
  const db = seed({ crossPostStatus: { ebay: "active" } });
  const { calls, deps: d } = deps({ missing: ["users/u1/p1/0.jpg"] });
  const r = await run(db, { images: [GONE, OURS] }, d);
  assert.equal(calls.length, 0);
  assert.equal(r.platforms.ebay.state, "skipped");
  assert.match(r.warnings[0], /1 photo isn't uploaded/);
  assert.deepEqual((await read(db)).images, [GONE, OURS]);
});

test("photos outside our bucket aren't checked", async () => {
  const db = seed({ crossPostStatus: { ebay: "active" } });
  const { calls, deps: d } = deps({ missing: ["anything"] });
  const r = await run(db, { images: ["https://i.ebayimg.com/x.jpg"] }, d);
  assert.deepEqual(r.warnings, []);
  assert.deepEqual(calls, ["ebay:p1"]);
});

test("regression: a variant sent without its marketplace pointers keeps them (iOS syncVariants dropped them)", async () => {
  const db = seed({ variants: [{ id: "v1", quantity: 1, ebayOfferId: "o1", tiktokSkuId: "t1" }] });
  const { deps: d } = deps();
  await run(db, { variants: [{ id: "v1", quantity: 3 }, { id: "v2", quantity: 1 }] }, d);
  const v = (await read(db)).variants;
  assert.deepEqual(v[0], { id: "v1", quantity: 3, ebayOfferId: "o1", tiktokSkuId: "t1" });
  assert.deepEqual(v[1], { id: "v2", quantity: 1 });
});

test("server-owned fields and dotted paths are refused", async () => {
  const db = seed({});
  const { deps: d } = deps();
  await assert.rejects(run(db, { crossPostStatus: { ebay: "active" } }, d), /can't be edited directly: crossPostStatus/);
  await assert.rejects(run(db, { "variants.0.price": 3 }, d), /variants\.0\.price/);
  await assert.rejects(run(db, { isDraft: false }, d), /can't be edited directly: isDraft/, "only publishing makes a draft a listing");
});

test("someone else's product is refused", async () => {
  const db = new FakeFirestore({ products: { p1: { userId: "other" } } });
  const { deps: d } = deps();
  await assert.rejects(run(db, { title: "x" }, d), /Not your product/);
});

test("contract: wrong types are refused before the handler runs", () => {
  const ok = RequestSchemas.productUpdate.safeParse({ productId: "p1", fields: { title: "x", mercariTitleTokens: ["a"] } });
  assert.equal(ok.success, true);
  assert.equal(ok.data.fields.mercariTitleTokens[0], "a"); // other fields pass through
  assert.equal(RequestSchemas.productUpdate.safeParse({ productId: "p1", fields: { listingPrice: -1 } }).success, false);
  assert.equal(RequestSchemas.productUpdate.safeParse({ productId: "p1", fields: { variants: [{ price: 1 }] } }).success, false);
});

test("objectPathFor reads both URL styles of our bucket", () => {
  assert.equal(objectPathFor(OURS), "users/u1/p1/a.jpg");
  assert.equal(
    objectPathFor("https://firebasestorage.googleapis.com/v0/b/wonni-app.firebasestorage.app/o/users%2Fu1%2Fb.jpg?alt=media&token=t"),
    "users/u1/b.jpg",
  );
  assert.equal(objectPathFor("https://example.com/x.jpg"), null);
});

test("mergeVariantPointers never overwrites a pointer the app sent", () => {
  assert.deepEqual(mergeVariantPointers([{ id: "a", ebayOfferId: "new" }], [{ id: "a", ebayOfferId: "old" }]), [{ id: "a", ebayOfferId: "new" }]);
});

// ── listings/{id} kept in step (One Edit screen step 3, 2026-12-10) ─────────
const { listingMirrorPatch, toAppCondition } = require("../listing_shape");

function seedWithListing(product, listing) {
  return new FakeFirestore({
    products: { p1: { userId: "u1", title: "Old", listingPrice: 10, ...product } },
    listings: { p1: { userId: "u1", customTitle: "Old", price: 10, status: "active", ...listing } },
  });
}
const readListing = async (db) => (await db.collection("listings").doc("p1").get()).data();

test("a save updates the app's listing copy too, in the app's spelling", async () => {
  const db = seedWithListing({}, { condition: "good", brand: "Sony" });
  const { deps: d } = deps();
  await run(db, { title: "New", listingPrice: 12, condition: "likenew", brand: null, tags: ["wii"], quantity: 2 }, d);
  const l = await readListing(db);
  assert.equal(l.customTitle, "New");
  assert.equal(l.price, 12);
  assert.equal(l.condition, "likeNew", "the app can't decode 'likenew'");
  assert.equal(l.brand, null);
  assert.deepEqual(l.tags, ["wii"]);
  assert.equal(l.quantity, 2);
  assert.equal(l.status, "active", "status is not the save's to change");
});

test("a draft (no listings doc) saves without creating one", async () => {
  const db = seed({ isDraft: true });
  const { deps: d } = deps();
  await run(db, { title: "Draft" }, d);
  assert.equal((await db.collection("listings").doc("p1").get()).exists, false);
});

test("a field the listing doesn't show leaves the listing alone", async () => {
  const db = seedWithListing({}, {});
  const { deps: d } = deps();
  await run(db, { sourcePrice: 3 }, d);
  assert.equal((await readListing(db)).sourcePrice, undefined);
});

test("mirror: a shipping change keeps the listing's own values the product never had", () => {
  const listing = { shippingInfo: { buyerPaysShipping: false, handlingFee: 2, estimatedShippingDays: 5, weightLbs: 1, packageDimensions: { lengthIn: 7, widthIn: 5, heightIn: 1 }, handlingTimeDays: 2 } };
  const m = listingMirrorPatch(["weightLbs"], { weightLbs: 0.5 }, listing);
  assert.deepEqual(m.shippingInfo, { ...listing.shippingInfo, weightLbs: 0.5 });
  const cleared = listingMirrorPatch(["lengthIn"], { lengthIn: null }, listing);
  assert.equal(cleared.shippingInfo.packageDimensions, null, "a box needs all three sides");
});

test("mirror: photos become photoPaths + cover; untouched keys aren't written", () => {
  const m = listingMirrorPatch(["images"], { images: ["a", "b"], title: "T" }, {});
  assert.deepEqual(m, { photoPaths: ["a", "b"], coverPhotoPath: "a" });
});

test("app condition spelling covers every canonical value", () => {
  assert.deepEqual(["new", "likenew", "good", "fair", "forparts"].map(toAppCondition), ["new", "likeNew", "good", "fair", "forParts"]);
  assert.equal(toAppCondition(null), null);
});

test("security: someone else's listing at the same id is never written", async () => {
  const db = seedWithListing({}, { userId: "someone-else", customTitle: "Theirs" });
  const { deps: d } = deps();
  await run(db, { title: "Mine" }, d);
  assert.equal((await readListing(db)).customTitle, "Theirs");
  assert.equal((await read(db)).title, "Mine", "the caller's own product still saves");
});

test("a marketplace that no longer has the listing is marked deleted on both docs", async () => {
  const db = new FakeFirestore({
    products: { p1: { userId: "u1", title: "Old", crossPostStatus: { ebay: "active", etsy: "active", mercari: "active" } } },
    listings: { p1: { userId: "u1", crossPostStatus: { ebay: "posted", mercari: "posted" } } },
  });
  const { deps: d } = deps({ fail: { ebay: "eBay listing not found", etsy: "rate limited" } });
  const r = await run(db, { title: "New" }, d);
  assert.equal(r.platforms.ebay.state, "failed");
  assert.deepEqual((await read(db)).crossPostStatus, { ebay: "deleted", etsy: "active", mercari: "active" });
  assert.deepEqual(db.peek("listings", "p1").crossPostStatus, { ebay: "deleted", mercari: "posted" });
});

test("someone else's listing at the id is never marked", async () => {
  const db = new FakeFirestore({
    products: { p1: { userId: "u1", title: "Old", crossPostStatus: { ebay: "active" } } },
    listings: { p1: { userId: "u2", crossPostStatus: { ebay: "posted" } } },
  });
  const { deps: d } = deps({ fail: { ebay: "Not found" } });
  await run(db, { title: "New" }, d);
  assert.equal(db.peek("listings", "p1").crossPostStatus.ebay, "posted");
});
