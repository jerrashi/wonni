/** sale-shipping.test.js — sending tracking back to the marketplace. */
"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { markSaleShippedCore } = require("../sale_shipping")._internal;

const sale = (o) => ({ userId: "u", platform: "ebay", platformOrderId: "O1-L1", platformOrder: { orderId: "O1", lineItemId: "L1", share: 1 }, quantity: 2, status: "pending", ...o });
const REQ = { saleId: "s", trackingNumber: "9400 1000-22", carrier: "USPS" };

test("eBay: this line item only, then the sale is shipped; the same tracking again sends nothing", async () => {
  const db = new FakeFirestore({ sales: { s: sale() } });
  const calls = [];
  const request = async (_u, method, path, body) => { calls.push({ method, path, body }); return {}; };
  await markSaleShippedCore(db, "u", REQ, { request, now: () => 0 });
  assert.equal(calls[0].path, "/sell/fulfillment/v1/order/O1/shipping_fulfillment");
  assert.deepEqual(calls[0].body, { lineItems: [{ lineItemId: "L1", quantity: 2 }], shippedDate: "1970-01-01T00:00:00.000Z", shippingCarrierCode: "USPS", trackingNumber: "9400100022" });
  assert.deepEqual([db.peek("sales", "s").status, db.peek("sales", "s").trackingNumber], ["shipped", "9400100022"]);
  assert.equal((await markSaleShippedCore(db, "u", REQ, { request })).alreadySent, true);
  assert.equal(calls.length, 1);
});

test("eBay: an older sale without a line id looks it up, and refuses when there are several", async () => {
  const db = () => new FakeFirestore({ sales: { s: sale({ platformOrder: null, platformOrderId: "O1" }) } });
  const api = (n) => { const posts = []; const f = async (_u, m, _p, b) => { if (m === "POST") posts.push(b); return { lineItems: Array.from({ length: n }, (_, i) => ({ lineItemId: `X${i}` })) }; }; f.posts = posts; return f; };
  const one = api(1);
  await markSaleShippedCore(db(), "u", REQ, { request: one });
  assert.equal(one.posts[0].lineItems[0].lineItemId, "X0");
  const two = api(2);
  await assert.rejects(markSaleShippedCore(db(), "u", REQ, { request: two }), /several items/);
  assert.equal(two.posts.length, 0);
});

test("a refusal leaves the sale unshipped and says why", async () => {
  const db = new FakeFirestore({ sales: { s: sale() } });
  const request = async () => { throw Object.assign(new Error("400"), { ebayErrors: [{ message: "Invalid tracking number" }] }); };
  await assert.rejects(markSaleShippedCore(db, "u", REQ, { request }), /Invalid tracking number/);
  assert.equal(db.peek("sales", "s").status, "pending");
});

test("Etsy: the whole receipt ships; a read-only connection is told to reconnect", async () => {
  const e = (o) => sale({ platform: "etsy", platformOrder: { orderId: "9", lineItemId: "1", share: 0.5 }, ...o });
  const db = new FakeFirestore({ sales: { s: e(), t: e(), other: e({ platformOrder: { orderId: "10" } }), theirs: e({ userId: "x" }) } });
  const getToken = async () => ({ accessToken: "t", shopId: "55", clientId: "c" });
  let sent;
  const r = await markSaleShippedCore(db, "u", REQ, { getToken, fetchImpl: async (url, o) => { sent = { url, body: o.body }; return { ok: true }; } });
  assert.match(sent.url, /shops\/55\/receipts\/9\/tracking$/);
  assert.equal(sent.body, "tracking_code=9400100022&carrier_name=usps");
  assert.deepEqual(r.saleIds.sort(), ["s", "t"]);
  assert.equal(db.peek("sales", "other").status, "pending");
  assert.equal(db.peek("sales", "theirs").status, "pending");
  const db2 = new FakeFirestore({ sales: { s: e() } });
  await assert.rejects(markSaleShippedCore(db2, "u", REQ, { getToken, fetchImpl: async () => ({ ok: false, status: 403, text: async () => "insufficient scope" }) }), /Reconnect Etsy/);
});

test("refuses someone else's sale, a cancelled one, and Mercari", async () => {
  const run = (o, uid = "u") => markSaleShippedCore(new FakeFirestore({ sales: { s: sale(o) } }), uid, REQ, { request: async () => assert.fail("must not call") });
  await assert.rejects(run({}, "x"), /not found/);
  await assert.rejects(run({ status: "cancelled" }), /was cancelled/);
  await assert.rejects(run({ platform: "mercari" }), /Add it in Mercari/);
});
