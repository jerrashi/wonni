"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { armedState, dropPatch, isRunning, mercariPriceItems, mercariPriceWithout, autoLowerTick, DAY, HOUR } = require("../auto_lower")._internal;
const { productUpdateCore, pushSavedProduct } = require("../product_update")._internal;
const { planMercariState } = require("../mercari_state")._internal;
const { RequestSchemas } = require("../contracts");

const T0 = Date.parse("2026-12-30T12:00:00Z");
const auto = { amount: 2, everyDays: 3, minPrice: 27 };
const live = (over = {}) => ({
  userId: "u1", title: "Camera", listingPrice: 40, isDraft: false, quantity: 1,
  crossPostStatus: { ebay: "active" }, autoLower: auto, ...over,
});
const dbWith = (product, listing) => new FakeFirestore({ products: { p1: product }, ...(listing ? { listings: { p1: listing } } : {}) });
const peek = (db) => db.peek("products", "p1");

function pusher(db, fail = {}) {
  const calls = [];
  const mk = (p) => async () => { calls.push(p); if (fail[p]) throw new Error(fail[p]); };
  const deps = { now: () => new Date(T0), photoExists: async () => true, updaters: { ebay: mk("ebay"), etsy: mk("etsy"), tiktok: mk("tiktok") } };
  return { calls, fail, deps, tick: (nowMs) => autoLowerTick({ db, productId: "p1", nowMs, deps: { now: deps.now, push: (a) => pushSavedProduct({ db, uid: "u1", deps, ...a }) } }) };
}

test("whole run: waits a full interval, drops every 3 days, lands on the minimum, stops", async () => {
  const db = dbWith(live(), { userId: "u1", price: 40 });
  const { calls, tick } = pusher(db);
  await tick(T0);
  assert.equal(peek(db).listingPrice, 40, "nothing on the first tick");
  assert.equal(peek(db).autoLowerState.nextAt, T0 + 3 * DAY);
  assert.equal(peek(db).autoLowerState.nextPrice, 38);
  await tick(T0 + 3 * DAY - 1);
  assert.equal(peek(db).listingPrice, 40);

  const seen = [];
  for (let h = 0; h <= 24 * 60; h += 1) {
    const before = peek(db).listingPrice;
    await tick(T0 + h * HOUR);
    const after = peek(db).listingPrice;
    if (after !== before) seen.push([h / 24, after]);
  }
  assert.deepEqual(seen, [[3, 38], [6, 36], [9, 34], [12, 32], [15, 30], [18, 28], [21, 27]]);
  assert.equal(calls.length, 7, "one eBay update per drop");
  assert.equal(peek(db).autoLowerState.nextAt, null);
  assert.equal(db.peek("listings", "p1").price, 27, "the app's copy follows");
});

test("a price changed by the seller restarts the wait, even if a drop was due", async () => {
  const db = dbWith(live());
  const { tick } = pusher(db);
  await tick(T0);
  await db.collection("products").doc("p1").update({ listingPrice: 50 });
  await tick(T0 + 4 * DAY);
  assert.equal(peek(db).listingPrice, 50);
  assert.equal(peek(db).autoLowerState.nextAt, T0 + 7 * DAY);
});

test("a new amount or minimum keeps the date; a lower minimum restarts a finished one", () => {
  const p = live();
  p.autoLowerState = armedState(p, T0);
  assert.equal(armedState(p, T0 + DAY), undefined);
  const changed = armedState({ ...p, autoLower: { ...auto, amount: 5 } }, T0 + DAY);
  assert.deepEqual([changed.nextAt, changed.nextPrice], [T0 + 3 * DAY, 35]);
  const done = live({ listingPrice: 27 });
  done.autoLowerState = armedState(done, T0);
  assert.equal(done.autoLowerState.nextAt, null);
  assert.equal(armedState({ ...done, autoLower: { ...auto, minPrice: 20 } }, T0 + DAY).nextAt, T0 + 4 * DAY);
});

test("drafts, sold out, unlisted and auctions don't run, and lose their clock", () => {
  for (const over of [
    { isDraft: true }, { saleStatus: "sold" }, { quantity: 0 }, { crossPostStatus: {} }, { crossPostStatus: { ebay: "deleted" } },
    { ebayListingFormat: "AUCTION" }, { autoLower: null }, { autoLower: { amount: "2", everyDays: 3, minPrice: 1 } },
  ]) {
    assert.equal(isRunning(live(over)), false, JSON.stringify(over));
    assert.equal(armedState(live({ ...over, autoLowerState: { key: "x" } }), T0), null);
  }
  assert.equal(isRunning(live({ crossPostStatus: { wonni: "active" } })), true);
  assert.equal(isRunning(live({ quantity: 0, quantityVariesByVariant: true })), true);
});

test("sizes with their own price drop by the same amount, none under the minimum", () => {
  const p = live({
    variationPrices: { Hoodie: 60, Keychain: 28 },
    variants: [{ id: "a", price: 45, ebayOfferId: "o1" }, { id: "b", price: null }, { id: "c", price: 20 }],
  });
  const patch = dropPatch(p);
  assert.deepEqual(patch.variationPrices, { Hoodie: 58, Keychain: 27 });
  assert.deepEqual(patch.variants, [{ id: "a", price: 43, ebayOfferId: "o1" }, { id: "b", price: null }, { id: "c", price: 20 }]);
  assert.deepEqual(Object.keys(dropPatch({ ...p, priceVariesByVariant: false })), ["listingPrice"]);
  assert.equal(dropPatch(live({ listingPrice: 30.3, autoLower: { ...auto, amount: 0.1 } })).listingPrice, 30.2);
});

test("a refused marketplace keeps the reason and is tried again the next day, without a second drop", async () => {
  const db = dbWith(live({ crossPostStatus: { ebay: "active", etsy: "active" } }));
  const { calls, fail, tick } = pusher(db, { ebay: "eBay said no" });
  await tick(T0);
  const at = T0 + 3 * DAY;
  await tick(at);
  assert.deepEqual(calls, ["ebay", "etsy"]);
  assert.equal(peek(db).autoLowerState.error, "ebay: eBay said no");
  await tick(at + HOUR);
  assert.equal(calls.length, 2);
  delete fail.ebay;
  await tick(at + DAY);
  assert.equal(calls.length, 4);
  assert.equal(peek(db).listingPrice, 38);
  assert.equal(peek(db).autoLowerState.error, undefined);
  assert.equal(peek(db).autoLowerState.retryAt, undefined);
  assert.equal(peek(db).autoLowerState.nextAt, T0 + 6 * DAY);
});

test("a crash before the push is picked up an hour later", async () => {
  const db = dbWith(live());
  const { calls, tick } = pusher(db);
  await tick(T0);
  await assert.rejects(autoLowerTick({ db, productId: "p1", nowMs: T0 + 3 * DAY, deps: { now: () => new Date(), push: async () => { throw new Error("killed"); } } }));
  assert.equal(peek(db).listingPrice, 38);
  await tick(T0 + 3 * DAY + HOUR);
  assert.deepEqual(calls, ["ebay"]);
  assert.equal(peek(db).listingPrice, 38);
});

test("Mercari prices are queued per listing in whole dollars, never under the minimum", async () => {
  const db = dbWith(live({
    listingPrice: 30.5, crossPostStatus: { mercari: "active" }, crossPostListingIds: { mercari: "m1" },
    variants: [
      { id: "a", price: 41, crossPostListingIds: { mercari: "m2" } },
      { id: "b", crossPostListingIds: { mercari: "m3" }, crossPostStatus: { mercari: "deleted" } },
    ],
  }));
  const { tick } = pusher(db);
  await tick(T0);
  assert.equal(peek(db).mercariPrice, undefined);
  await tick(T0 + 3 * DAY);
  assert.deepEqual(peek(db).mercariPrice, { pending: true, items: [
    { mercariId: "m1", variantId: null, price: 29 }, { mercariId: "m2", variantId: "a", price: 39 },
  ] });
});

test("the app reports each Mercari price; an outdated report leaves the newer price queued", () => {
  const mercariPrice = { pending: true, items: [{ mercariId: "m1", price: 38 }, { mercariId: "m2", price: 20 }] };
  assert.equal(mercariPriceWithout(mercariPrice, "m1", 40), undefined);
  assert.deepEqual(mercariPriceWithout(mercariPrice, "m1", 38).items, [{ mercariId: "m2", price: 20 }]);
  assert.equal(mercariPriceWithout({ items: [{ mercariId: "m1", price: 38 }] }, "m1", 37.5), null);
  const product = { ...live(), crossPostListingIds: { mercari: "m1" }, mercariPrice };
  assert.equal(planMercariState({ product, listing: null, action: "priceUpdated", mercariId: "m1", price: 38 }).product.mercariPrice.items.length, 1);
  assert.equal(planMercariState({ product, listing: null, action: "unlink" }).product.mercariPrice.items[0].mercariId, "m2");
  assert.ok(RequestSchemas.mercariListingState.safeParse({ productId: "p1", action: "priceUpdated", mercariId: "m1", price: 38 }).success);
});

test("saving starts the clock at once, turning it off stops it, and a queued Mercari price follows the save", async () => {
  const db = dbWith(live({ autoLower: undefined, crossPostStatus: { mercari: "active" }, crossPostListingIds: { mercari: "m1" }, mercariPrice: { pending: true, items: [{ mercariId: "m1", variantId: null, price: 38 }] } }));
  const { deps } = pusher(db);
  const save = (fields) => productUpdateCore({ db, uid: "u1", productId: "p1", fields, deps });
  const before = Date.now();
  await save({ autoLower: auto });
  assert.ok(peek(db).autoLowerState.nextAt >= before + 3 * DAY);
  await save({ listingPrice: 60 });
  assert.equal(peek(db).autoLowerState.nextPrice, 58);
  assert.equal(peek(db).mercariPrice.items[0].price, 60);
  await save({ autoLower: null });
  assert.equal(peek(db).autoLowerState, undefined);
  await assert.rejects(save({ autoLowerState: {} }), /can't be edited/);
});

test("the contract takes the setting, null, and only eBay's intervals", () => {
  const ok = (autoLower) => RequestSchemas.productUpdate.safeParse({ productId: "p1", fields: { autoLower } }).success;
  assert.equal(ok(auto), true);
  assert.equal(ok(null), true);
  assert.equal(ok({ ...auto, everyDays: 1 }), false);
  assert.equal(ok({ ...auto, amount: 0 }), false);
});

test("mercariPriceItems skips a product that isn't on Mercari", () => assert.deepEqual(mercariPriceItems(live()), []));
