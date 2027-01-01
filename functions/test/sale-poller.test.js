/**
 * sale-poller.test.js — the pure mapping layer of syncSales.
 *
 * The HTTP layer (ebayRequest / fetch) isn't injectable here, so the callables
 * themselves need an emulator / manual smoke test. What IS unit-covered: SKU →
 * product matching, order/receipt → canonical sale fields, status mapping, and
 * that the mapper output flows correctly through recordSaleCore.
 */

"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { FakeFirestore } = require("./helpers/fake-firestore");
const { _internal: poller } = require("../sale_poller");
const { _internal: sales } = require("../sales");

const {
  buildEbaySkuMap, buildEtsyListingMap, ebayOrderToSaleFields,
  etsyReceiptToSales, resolveEbayStatus, ebayBuyerAddress,
  summarizeEbayTransactions, sumEtsyPayments,
} = poller;

const UID = "user_1";
const docs = (map) => Object.entries(map).map(([id, data]) => ({ id, data: () => data }));

// ── SKU / listing matching ─────────────────────────────────────────────────

test("buildEbaySkuMap: single = productId + legacy wonni_ alias; variant = per-variant SKU", () => {
  const map = buildEbaySkuMap(docs({
    p1: { title: "Plain" },
    p2: { hasVariants: true, variants: [
      { id: "vS", sku: "TEE-S" },
      { id: "vM", sku: "TEE-M", ebayVariantSku: "CUSTOM-M" },
    ] },
  }));
  assert.deepEqual(map.get("p1"), { productId: "p1", variantSku: null });
  assert.deepEqual(map.get("wonni_p1"), { productId: "p1", variantSku: null });
  assert.deepEqual(map.get("p2vS"), { productId: "p2", variantSku: "TEE-S" });
  assert.deepEqual(map.get("CUSTOM-M"), { productId: "p2", variantSku: "TEE-M" }, "stored ebayVariantSku wins");
});

test("regression: a product with one choice, posted plain (SKU = product id), still matches", () => {
  const map = buildEbaySkuMap(docs({
    muffler: { variants: [{ id: "v1", sku: "MUF", optionValues: { Style: "Muffler" } }] },
  }));
  assert.deepEqual(map.get("muffler"), { productId: "muffler", variantSku: null });
  assert.deepEqual(map.get("mufflerv1"), { productId: "muffler", variantSku: "MUF" });
});

test("buildEtsyListingMap: product- and variant-level ids, current + legacy keys", () => {
  const map = buildEtsyListingMap(docs({
    p1: { crossPostListingIds: { etsy: 111 } },
    p2: { etsyListingId: "222" },
    p3: { variants: [{ sku: "V", crossPostListingIds: { etsy: 333 } }] },
  }));
  assert.equal(map.get("111").productId, "p1");
  assert.equal(map.get("222").productId, "p2");
  assert.deepEqual(map.get("333"), { productId: "p3", variantSku: "V" });
});

// ── status mapping ─────────────────────────────────────────────────────────

test("resolveEbayStatus: cancellation > fulfillment > tracking > pending", () => {
  assert.equal(resolveEbayStatus({ cancelStatus: { cancelState: "CANCELED" }, orderFulfillmentStatus: "FULFILLED" }, true), "cancelled");
  assert.equal(resolveEbayStatus({ orderFulfillmentStatus: "FULFILLED" }, false), "complete");
  assert.equal(resolveEbayStatus({ orderFulfillmentStatus: "IN_PROGRESS" }, true), "shipped");
  assert.equal(resolveEbayStatus({}, false), "pending");
});

// ── eBay order → sale fields ───────────────────────────────────────────────

const EBAY_ORDER = {
  orderId: "05-12345-67890",
  orderPaymentStatus: "PAID",
  orderFulfillmentStatus: "NOT_STARTED",
  creationDate: "2026-09-01T12:00:00.000Z",
  pricingSummary: {
    priceSubtotal: { value: "24.00", currency: "USD" },
    deliveryCost: { value: "4.50", currency: "USD" },
    total: { value: "28.50", currency: "USD" },
  },
  buyer: { username: "happybuyer" },
  fulfillmentStartInstructions: [
    { shippingStep: { shipTo: { fullName: "A Buyer", contactAddress: {
      addressLine1: "1 Main St", city: "Portland", stateOrProvince: "OR", postalCode: "97201", countryCode: "US",
    } } } },
  ],
  lineItems: [
    { sku: "p1", title: "Plain Tee", quantity: 1, legacyItemId: "1122334455", image: { imageUrl: "https://i.ebayimg.com/x.jpg" } },
  ],
};

test("ebayOrderToSaleFields: item price only, shipping split out, address + thumb mapped", () => {
  const f = ebayOrderToSaleFields(EBAY_ORDER, EBAY_ORDER.lineItems[0], { productId: "p1", variantSku: null }, {});
  assert.equal(f.soldPrice, 24, "priceSubtotal, not total");
  assert.equal(f.shippingRevenue, 4.5);
  assert.equal(f.platformOrderId, "05-12345-67890");
  assert.equal(f.platformItemId, "1122334455");
  assert.equal(f.thumbnailUrl, "https://i.ebayimg.com/x.jpg");
  assert.equal(f.buyerAddress.city, "Portland");
  assert.equal(f.status, "pending");
  assert.equal(f.source, "ebay-poll");
});

test("ebayOrderToSaleFields: folds in tracking + finance lookups", () => {
  const f = ebayOrderToSaleFields(EBAY_ORDER, EBAY_ORDER.lineItems[0], { productId: "p1", variantSku: null }, {
    tracking: { trackingNumber: "1Z999", carrier: "UPS" },
    finance: { takeHome: 21.1, labelCost: 3.9 },
  });
  assert.equal(f.trackingNumber, "1Z999");
  assert.equal(f.carrier, "UPS");
  assert.equal(f.takeHome, 21.1);
  assert.equal(f.shippingLabelCost, 3.9);
  assert.equal(f.status, "shipped", "tracking present → shipped");
});

test("ebayBuyerAddress: null when there's no ship-to and no name", () => {
  assert.equal(ebayBuyerAddress({ fulfillmentStartInstructions: [] }), null);
});

// ── eBay/Etsy take-home accuracy fix (regression, 2026-09-11 spec §4) ──────

test("regression: summarizeEbayTransactions sums SALE + REFUND, doesn't stop at the first row", () => {
  const s = summarizeEbayTransactions([
    { orderId: "o1", transactionType: "SALE", amount: { value: "20.00" } },
    { orderId: "o1", transactionType: "REFUND", amount: { value: "-18.50" } },
    { orderId: "other-order", transactionType: "SALE", amount: { value: "999.00" } },
  ], "o1");
  assert.equal(s.takeHome, 1.5, "20 - 18.50, not just the first SALE row");
});

test("regression: summarizeEbayTransactions returns a negative sum as-is (a real loss), not floored to null/0", () => {
  const s = summarizeEbayTransactions([
    { orderId: "o1", transactionType: "SALE", amount: { value: "20.00" } },
    { orderId: "o1", transactionType: "REFUND", amount: { value: "-25.00" } },
  ], "o1");
  assert.equal(s.takeHome, -5, "the seller lost money on this return");
});

test("summarizeEbayTransactions: SHIPPING_LABEL tracked separately from takeHome, still summed across rows", () => {
  const s = summarizeEbayTransactions([
    { orderId: "o1", transactionType: "SALE", amount: { value: "20.00" } },
    { orderId: "o1", transactionType: "SHIPPING_LABEL", amount: { value: "4.10" } },
    { orderId: "o1", transactionType: "SHIPPING_LABEL", amount: { value: "1.00" } },
  ], "o1");
  assert.equal(s.takeHome, 20);
  assert.equal(s.labelCost, 5.1);
});

test("summarizeEbayTransactions: no matching transaction for the order -> takeHome null (found-nothing, not zero)", () => {
  const s = summarizeEbayTransactions([{ orderId: "other", transactionType: "SALE", amount: { value: "20.00" } }], "o1");
  assert.equal(s.takeHome, null);
});

test("regression: sumEtsyPayments sums every payment row (a refund's negative amount_net included)", () => {
  const net = sumEtsyPayments([
    { amount_net: { amount: 1500, divisor: 100 } },
    { amount_net: { amount: -1200, divisor: 100 } },
  ]);
  assert.equal(net, 3, "15.00 - 12.00");
});

test("regression: sumEtsyPayments returns a negative net as-is, not floored to null", () => {
  const net = sumEtsyPayments([
    { amount_net: { amount: 1500, divisor: 100 } },
    { amount_net: { amount: -2000, divisor: 100 } },
  ]);
  assert.equal(net, -5);
});

test("sumEtsyPayments: no rows at all -> null (distinct from a real zero/negative sum)", () => {
  assert.equal(sumEtsyPayments([]), null);
  assert.equal(sumEtsyPayments(null), null);
});

// ── Etsy receipt → sale fields ─────────────────────────────────────────────

test("etsyReceiptToSales: divisor math, status, unmatched receipt still maps", () => {
  const [f] = etsyReceiptToSales({
    receipt_id: 987654,
    status: "completed",
    is_shipped: true,
    total_price: { amount: 1899, divisor: 100 },
    created_timestamp: 1_756_000_000,
    name: "Etsy Buyer",
    first_line: "9 Etsy Rd",
    city: "Austin",
    country_iso: "US",
    transactions: [{ title: "Handmade Thing", listing_id: 333 }],
  }, () => null, 15.25);

  assert.equal(f.soldPrice, 18.99);
  assert.equal(f.status, "complete");
  assert.equal(f.takeHome, 15.25);
  assert.equal(f.productId, null, "no match → still a recordable manual-style row");
  assert.equal(f.platformOrderId, "987654");
  assert.equal(f.buyerAddress.city, "Austin");
});

// ── mapper → recordSaleCore integration ────────────────────────────────────

test("an eBay poll result flows through recordSaleCore: new sale + cascade + dedupe", async () => {
  const product = {
    userId: UID, title: "Plain Tee", quantity: 5,
    images: ["https://storage/x.jpg"], crossPostStatus: { ebay: "active" }, ebayOfferId: "OF-1",
  };
  const db = new FakeFirestore({ products: { p1: product } });

  const fields = ebayOrderToSaleFields(EBAY_ORDER, EBAY_ORDER.lineItems[0], { productId: "p1", variantSku: null }, {
    finance: { takeHome: 20, labelCost: null },
  });

  const first = await sales.recordSaleCore(db, UID, fields, product);
  assert.equal(first.created, true);
  assert.equal(first.saleId, "ebay_05-12345-67890");
  const sale = db.peek("sales", "ebay_05-12345-67890");
  assert.equal(sale.priceSoldFor, 24);
  assert.equal(sale.takeHome, 20);
  assert.equal(sale.source, "ebay-poll");
  assert.equal(db.peek("products", "p1").quantity, 4, "cascade decremented stock once");

  // Re-poll the same order — no second decrement, take-home refresh allowed.
  const again = await sales.recordSaleCore(
    db, UID, { ...fields, takeHome: 19.5 }, db.peek("products", "p1"),
  );
  assert.equal(again.created, false);
  assert.equal(db.peek("products", "p1").quantity, 4, "no double decrement on re-poll");
  assert.equal(db.peek("sales", "ebay_05-12345-67890").takeHome, 19.5, "corrected take-home merged in");
});

// ── scheduled poll helpers ─────────────────────────────────────────────────

const { scheduledSince, uidsWithSalesIntegration, syncSalesForUser } = poller;

test("scheduledSince: never polled → full default window", () => {
  const now = Date.UTC(2026, 10, 12);
  assert.equal(scheduledSince(undefined, now), now - 30 * 24 * 3600 * 1000);
});

test("scheduledSince: reads one hour before the last poll (Timestamp, Date or ms)", () => {
  const now = Date.UTC(2026, 10, 12, 12);
  const last = now - 30 * 60 * 1000;
  const expected = last - 3600 * 1000;
  assert.equal(scheduledSince({ toMillis: () => last }, now), expected);
  assert.equal(scheduledSince(new Date(last), now), expected);
  assert.equal(scheduledSince(last, now), expected);
});

test("scheduledSince: a very stale poll never reaches back past 30 days", () => {
  const now = Date.UTC(2026, 10, 12);
  assert.equal(scheduledSince(now - 90 * 24 * 3600 * 1000, now), now - 30 * 24 * 3600 * 1000);
});

test("uidsWithSalesIntegration: connected eBay/Etsy only, one entry per user", () => {
  const doc = (uid, id, isConnected) => ({
    id, data: () => ({ isConnected }), ref: { parent: { parent: { id: uid } } },
  });
  const uids = uidsWithSalesIntegration([
    doc("a", "ebay", true), doc("a", "etsy", true), doc("b", "tiktok", true),
    doc("c", "etsy", false), doc("d", "etsy", true),
  ]);
  assert.deepEqual(uids.sort(), ["a", "d"]);
});

test("syncSalesForUser: a platform that throws lands in errors, the other still runs", async () => {
  // Both platform reads throw. Neither may escape.
  const db = new FakeFirestore();
  db.doc = () => { throw new Error("integration read failed"); };
  const r = await syncSalesForUser(db, "u1", { sinceFor: () => 0 });
  assert.equal(r.imported, 0);
  assert.deepEqual(r.errors.map((e) => e.platform), ["ebay", "etsy"]);
  const only = await syncSalesForUser(db, "u1", { only: "etsy", sinceFor: () => 0 });
  assert.deepEqual(only.errors.map((e) => e.platform), ["etsy"]);
});

test("syncSalesForUser: the button run adds TikTok; the scheduled run (no tiktokSync) does not", async () => {
  const db = new FakeFirestore();
  db.doc = () => ({ get: async () => ({ data: () => undefined }) }); // eBay/Etsy not connected
  const calls = [];
  const tiktokSync = async (_db, uid) => { calls.push(uid); return { imported: 2, skipped: 1, saleIds: ["s1", "s2"] }; };

  const button = await syncSalesForUser(db, "u1", { sinceFor: () => 0, tiktokSync });
  assert.deepEqual([button.imported, button.skipped, button.saleIds], [2, 1, ["s1", "s2"]]);

  const scheduled = await syncSalesForUser(db, "u1", { sinceFor: () => 0 });
  assert.equal(scheduled.imported, 0);
  assert.deepEqual(calls, ["u1"]);

  await syncSalesForUser(db, "u1", { only: "ebay", sinceFor: () => 0, tiktokSync });
  assert.deepEqual(calls, ["u1"], "only: ebay skips TikTok");
});

test("syncSalesForUser: a TikTok failure lands in errors, never throws", async () => {
  const db = new FakeFirestore();
  db.doc = () => ({ get: async () => ({ data: () => undefined }) });
  const r = await syncSalesForUser(db, "u1", {
    sinceFor: () => 0,
    tiktokSync: async () => { throw new Error("Reconnect TikTok Shop"); },
  });
  assert.deepEqual(r.errors, [{ platform: "tiktok", message: "Reconnect TikTok Shop" }]);
});

// ── several items in one order (2026-12-31) ────────────────────────────────

const { syncEbay, syncEtsy, saleIdsForLines } = poller;
const money = (v) => ({ value: String(v), currency: "USD" });
const TWO_LINE = {
  ...EBAY_ORDER,
  orderId: "77-1", creationDate: new Date(Date.now() - 3600e3).toISOString(),
  pricingSummary: { priceSubtotal: money(40), deliveryCost: money(4) },
  lineItems: [
    { lineItemId: "L1", sku: "p1", title: "A", quantity: 2, lineItemCost: money(30) },
    { lineItemId: "L2", sku: "p2", title: "B", quantity: 1, lineItemCost: money(10) },
  ],
};
const ebayApi = (orders) => {
  const paths = [];
  const fn = async (_uid, _m, path) => {
    paths.push(path);
    if (path.includes("/transaction")) return { transactions: orders.map((o) => ({ orderId: o.orderId, transactionType: "SALE", amount: money(32) })) };
    if (path.includes("shipping_fulfillment")) return { fulfillments: [] };
    const offset = Number(/offset=(\d+)/.exec(path)[1]);
    return { orders: orders.slice(offset, offset + 50) };
  };
  fn.paths = paths;
  return fn;
};
const ebayDb = (extra = {}) => new FakeFirestore({
  "users/user_1/integrations": {
    ebay: { isConnected: true, grantedScopes: "https://api.ebay.com/oauth/api_scope/sell.fulfillment https://api.ebay.com/oauth/api_scope/sell.finances" },
    etsy: { isConnected: true },
  },
  products: { p1: { userId: UID, quantity: 5 }, p2: { userId: UID, quantity: 5 } }, ...extra,
});
async function runEbay(db, orders) {
  const snap = await db.collection("products").where("userId", "==", UID).get();
  const request = ebayApi(orders);
  return { ...(await syncEbay(db, UID, snap.docs, new Map(snap.docs.map((d) => [d.id, d.data()])), 0, { request })), request };
}

test("regression: each item of a multi-item eBay order is its own sale and leaves stock", async () => {
  const db = ebayDb();
  assert.equal((await runEbay(db, [TWO_LINE])).imported, 2);
  assert.equal(db.peek("products", "p1").quantity, 3);
  assert.equal(db.peek("products", "p2").quantity, 4);
  const a = db.peek("sales", "ebay_77-1-L1");
  const b = db.peek("sales", "ebay_77-1-L2");
  assert.deepEqual([a.priceSoldFor, a.quantity, a.takeHome, a.shippingRevenue], [15, 2, 24, 3], "per unit; order money split 30:10");
  assert.deepEqual([b.priceSoldFor, b.quantity, b.takeHome, b.shippingRevenue], [10, 1, 8, 1]);
  assert.equal((await runEbay(db, [TWO_LINE])).imported, 0, "re-poll adds nothing");
  assert.equal(db.peek("products", "p1").quantity, 3);
});

test("a multi-item order recorded the old way: its item keeps its sale, only the missed one is added", async () => {
  const db = ebayDb({ sales: { "ebay_77-1": { userId: UID, platform: "ebay", productId: "p1", variantSku: null, quantity: 2, priceSoldFor: 40, status: "pending" } } });
  assert.equal((await runEbay(db, [TWO_LINE])).imported, 1);
  assert.equal(db.peek("products", "p1").quantity, 5, "not taken again");
  assert.equal(db.peek("products", "p2").quantity, 4);
  assert.equal(db.peek("sales", "ebay_77-1").priceSoldFor, 15, "corrected to its own price");
  assert.equal((await runEbay(db, [TWO_LINE])).imported, 0);
});

test("saleIdsForLines: one line keeps the order id; two equal lines never share an id", () => {
  assert.deepEqual(saleIdsForLines("O", [{ lineId: "1" }], null), ["O"]);
  const same = [{ lineId: "1", productId: "p", variantSku: null }, { lineId: "2", productId: "p", variantSku: null }];
  assert.deepEqual(saleIdsForLines("O", same, { productId: "p", variantSku: null }), ["O", "O-2"]);
});

test("eBay: a later cancellation reaches the recorded sale; an unrecorded cancelled or old order takes no stock", async () => {
  const one = { ...TWO_LINE, orderId: "88-1", lineItems: [TWO_LINE.lineItems[1]] };
  const cancelled = { ...one, orderPaymentStatus: "FULLY_REFUNDED", cancelStatus: { cancelState: "CANCELED" } };
  const db = ebayDb();
  await runEbay(db, [one]);
  await runEbay(db, [cancelled]);
  assert.equal(db.peek("sales", "ebay_88-1").status, "cancelled");

  const fresh = ebayDb();
  const old = { ...one, orderId: "88-2", creationDate: new Date(Date.now() - 90 * 86400e3).toISOString() };
  assert.equal((await runEbay(fresh, [cancelled, old])).imported, 0);
  assert.equal(fresh.peek("products", "p2").quantity, 5);
});

test("eBay: reads every page", async () => {
  const many = Array.from({ length: 51 }, (_, i) => ({ ...TWO_LINE, orderId: `m-${i}`, lineItems: [{ lineItemId: "x", sku: "none", quantity: 1 }] }));
  const { request } = await runEbay(ebayDb(), many);
  assert.equal(request.paths.filter((p) => p.includes("/order?")).length, 2);
  assert.match(request.paths[0], /lastmodifieddate/);
});

test("regression: each item of an Etsy receipt is its own sale, with its quantity and its variant by SKU", async () => {
  const db = ebayDb({ products: {
    p1: { userId: UID, quantity: 5, etsyListingId: "1" },
    tee: { userId: UID, etsyListingId: "2", hasVariants: true, quantityVariesByVariant: true, variants: [{ id: "a", sku: "S", quantity: 4 }, { id: "b", sku: "M", quantity: 4 }] },
  } });
  const usd = (n) => ({ amount: n * 100, divisor: 100 });
  const receipt = {
    receipt_id: 9, status: "Paid", created_timestamp: Math.floor(Date.now() / 1000), total_price: usd(40),
    transactions: [
      { transaction_id: 91, listing_id: 1, quantity: 2, price: usd(10), title: "A" },
      { transaction_id: 92, listing_id: 2, quantity: 1, price: usd(20), sku: "M", title: "Tee" },
    ],
  };
  const fetchImpl = async (url) => ({ ok: true, json: async () => ({ results: url.includes("/payments") ? [{ amount_net: usd(36) }] : [receipt] }) });
  const snap = await db.collection("products").where("userId", "==", UID).get();
  const r = await syncEtsy(db, UID, snap.docs, new Map(snap.docs.map((d) => [d.id, d.data()])), 0,
    { getToken: async () => ({ accessToken: "t", shopId: "s", clientId: "c" }), fetchImpl });
  assert.equal(r.imported, 2);
  assert.equal(db.peek("products", "p1").quantity, 3);
  assert.deepEqual(db.peek("products", "tee").variants.map((v) => v.quantity), [4, 3]);
  const a = db.peek("sales", "etsy_9-91");
  assert.deepEqual([a.priceSoldFor, a.quantity, a.takeHome], [10, 2, 18]);
});
