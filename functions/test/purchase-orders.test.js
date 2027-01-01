/**
 * purchase-orders.test.js — AliExpress restock orders.
 */

"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { FakeFirestore } = require("./helpers/fake-firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const { _internal: P } = require("../purchase_orders");
const { _internal: S } = require("../sales");

const ADDRESS = { fullName: "Jerry S", phone: "+1 (555) 123-4567", line1: "1 Main St", city: "LA", state: "CA", zip: "90001" };
const FRESH = { price: 7.5, currency: "USD", variants: [
  { skuId: "11", skuAttr: "14:1#Color:Black", price: 7.5, stock: 50 },
  { skuId: "12", skuAttr: "14:2#Color:Pink", price: 8, stock: 0 },
] };

function db0(extra = {}) {
  return new FakeFirestore({ products: {
    plain: { userId: "u", source: "aliexpress", aliexpressProductId: "100", quantity: 2 },
    tee: { userId: "u", source: "aliexpress", aliexpressProductId: "100", hasVariants: true, quantityVariesByVariant: true,
      variants: [{ id: "a", sku: "A", sourceVariantId: "11", quantity: 1 }, { id: "b", sku: "B", sourceVariantId: "12", quantity: 0 }] },
    weverse: { userId: "u", source: "weverse", sourceId: "9" },
    ...extra,
  } });
}

const api = (result = { is_success: true, order_list: { number: [8001] } }) => {
  const calls = [];
  const fn = async (method, params) => { calls.push({ method, params }); return { aliexpress_ds_order_create_response: { result } }; };
  fn.calls = calls;
  return fn;
};

test("createRestockOrderCore: places one order for the variant's AliExpress SKU to the seller's address", async () => {
  const db = db0();
  const callApi = api();
  const r = await P.createRestockOrderCore(db, "u", { productId: "tee", variantSku: "A", quantity: 3, address: ADDRESS },
    { callApi, fetchProduct: async () => FRESH, now: () => 1000 });
  assert.deepEqual(r.aeOrderIds, ["8001"]);
  assert.equal(callApi.calls[0].method, "aliexpress.ds.order.create");
  const dto = JSON.parse(callApi.calls[0].params.param_place_order_request4_open_api_d_t_o);
  assert.deepEqual(dto.product_items, [{ product_id: 100, product_count: 3, sku_attr: "14:1#Color:Black" }]);
  assert.equal(dto.logistics_address.mobile_no, "5551234567");
  assert.equal(dto.out_order_id, r.purchaseOrderId);
  const po = db.peek("purchaseOrders", r.purchaseOrderId);
  assert.deepEqual([po.status, po.quantity, po.unitPrice, po.variantSku, po.sourceVariantId], ["placed", 3, 7.5, "A", "11"]);
  assert.equal(db.peek("users/u/settings", "aliexpressRestock").address.zip, "90001");
});

test("createRestockOrderCore: refuses bad input before calling AliExpress", async () => {
  const callApi = api();
  const deps = { callApi, fetchProduct: async () => FRESH };
  const run = (req) => P.createRestockOrderCore(db0(), "u", { productId: "tee", variantSku: "A", quantity: 1, address: ADDRESS, ...req }, deps);
  await assert.rejects(run({ quantity: 0 }), /Quantity/);
  await assert.rejects(run({ address: { ...ADDRESS, zip: "" } }), /missing: zip/);
  await assert.rejects(run({ productId: "weverse" }), /wasn't imported from AliExpress/);
  await assert.rejects(run({ variantSku: null }), /Pick which variant/);
  await assert.rejects(run({ variantSku: "B" }), /Out of stock on AliExpress/);
  await assert.rejects(P.createRestockOrderCore(db0(), "intruder", { productId: "tee", variantSku: "A", quantity: 1, address: ADDRESS }, deps), (e) => e.code === "not-found");
  assert.equal(callApi.calls.length, 0);
});

test("createRestockOrderCore: AliExpress's refusal is readable, kept as failed, and can be retried", async () => {
  const db = db0();
  let id;
  await assert.rejects(P.createRestockOrderCore(db, "u", { productId: "plain", quantity: 1, address: ADDRESS },
    { callApi: api({ is_success: false, error_msg: "SKU_NOT_AVAILABLE" }), fetchProduct: async () => FRESH }),
    (e) => { id = e.details.purchaseOrderId; return /SKU_NOT_AVAILABLE/.test(e.message); });
  assert.equal(db.peek("purchaseOrders", id).status, "failed");
  const retry = api();
  const r = await P.retryPurchaseOrderCore(db, "u", { purchaseOrderId: id }, { callApi: retry, fetchProduct: async () => FRESH });
  assert.equal(r.status, "placed");
  assert.notEqual(JSON.parse(retry.calls[0].params.param_place_order_request4_open_api_d_t_o).out_order_id, id, "a new reference per attempt");
});

test("the same tap sent twice orders once", async () => {
  const db = db0();
  const callApi = api();
  const req = { productId: "plain", quantity: 1, address: ADDRESS, requestId: "tap-12345" };
  const deps = { callApi, fetchProduct: async () => FRESH };
  const [a, b] = [await P.createRestockOrderCore(db, "u", req, deps), await P.createRestockOrderCore(db, "u", req, deps)];
  assert.deepEqual(a, b);
  assert.equal(callApi.calls.length, 1);
});

test("never asks AliExpress to pay", async () => {
  const callApi = api();
  await P.createRestockOrderCore(db0(), "u", { productId: "plain", quantity: 1, address: ADDRESS }, { callApi, fetchProduct: async () => FRESH });
  assert.deepEqual(Object.keys(callApi.calls[0].params), ["param_place_order_request4_open_api_d_t_o"]);
  assert.doesNotMatch(JSON.stringify(callApi.calls), /pay|ds_extend_request/i);
});

// ── no clear answer ─────────────────────────────────────────────────────────

test("a timeout is `unknown`: never re-sent until the seller says what AliExpress shows", async () => {
  for (const callApi of [
    async () => { throw new TypeError("fetch failed"); },
    async () => { throw new HttpsError("unavailable", "non-JSON response (HTTP 504)"); },
    async () => { throw new HttpsError("failed-precondition", "AliExpress failed: busy", { aliexpressCode: "isp.service-timeout" }); },
    async () => ({}),
    async () => ({ aliexpress_ds_order_create_response: { result: { is_success: true } } }),
  ]) {
    const db = db0();
    let id;
    await assert.rejects(P.createRestockOrderCore(db, "u", { productId: "plain", quantity: 1, address: ADDRESS }, { callApi, fetchProduct: async () => FRESH }),
      (e) => { id = e.details.purchaseOrderId; return /may have gone through/.test(e.message); });
    const again = api();
    await assert.rejects(P.retryPurchaseOrderCore(db, "u", { purchaseOrderId: id }, { callApi: again }), /may have gone through/);
    assert.equal(await P.placePurchaseOrderCore(db, id, { callApi: again }), null);
    await assert.rejects(P.cancelPurchaseOrderCore(db, "u", { purchaseOrderId: id }), /may have gone through/);
    assert.equal(again.calls.length, 0);
    assert.equal((await P.resolvePurchaseOrderCore(db, "u", { purchaseOrderId: id, aeOrderIds: ["8001234567"] })).status, "placed");
    await assert.rejects(P.resolvePurchaseOrderCore(db, "u", { purchaseOrderId: id, aeOrderIds: [] }), /doesn't need checking/);
  }
});

test("sync: a `placing` record whose worker died becomes `unknown`", async () => {
  const db = new FakeFirestore({ purchaseOrders: { a: { userId: "u", status: "placing", updatedAt: 0 }, b: { userId: "u", status: "placing", updatedAt: 3600e3 } } });
  await P.syncPurchaseOrdersForUser(db, "u", { callApi: async () => assert.fail("no call"), now: () => 3600e3 });
  assert.deepEqual([db.peek("purchaseOrders", "a").status, db.peek("purchaseOrders", "b").status], ["unknown", "placing"]);
});

// ── a sale orders what it needs ─────────────────────────────────────────────

const NOW = Date.now();
const sell = (db, over = {}) => S.recordSaleCore(db, "u", {
  platform: "ebay", productId: "plain", soldPrice: 30, quantity: 1, platformOrderId: "E1", status: "pending", soldAt: NOW, cascade: false, ...over,
}, db.peek("products", over.productId ?? "plain"));
const withAddress = (extra) => { const db = db0(extra); db.collection("users/u/settings").doc("aliexpressRestock").set({ address: ADDRESS }); return db; };
const poOf = (db) => db.all("purchaseOrders");

test("a marketplace sale queues one purchase, placed once however often the trigger fires", async () => {
  const db = withAddress();
  const { saleId } = await sell(db);
  await sell(db); // re-poll
  const [po, ...rest] = poOf(db);
  assert.equal(rest.length, 0);
  assert.deepEqual([po.status, po.kind, po.saleId, po.quantity], ["queued", "sale", saleId, 1]);
  const callApi = api();
  const deps = { callApi, fetchProduct: async () => FRESH };
  await Promise.all([P.placePurchaseOrderCore(db, po.id, deps), P.placePurchaseOrderCore(db, po.id, deps)]);
  assert.equal(callApi.calls.length, 1);
  assert.equal(poOf(db)[0].status, "placed");
});

test("no purchase for a hand-logged, shipped, old, held or non-AliExpress sale", async () => {
  for (const over of [{ platform: "manual", platformOrderId: null }, { status: "shipped" }, { trackingNumber: "1Z" }, { soldAt: NOW - 8 * 86400e3 }, { productId: "weverse" }, { productId: "held" }]) {
    const db = withAddress({ held: { userId: "u", source: "aliexpress", aliexpressProductId: "1", orderOnSale: false } });
    await sell(db, over);
    assert.equal(poOf(db).length, 0, JSON.stringify(over));
  }
});

test("units that already arrived are used first; only the shortfall is ordered", async () => {
  const db = withAddress();
  await db.collection("purchaseOrders").doc("old").set({ userId: "u", productId: "plain", variantSku: null, kind: "restock", status: "received", quantity: 2, receivedQuantity: 2, totalCost: 10 });
  const a = await sell(db);
  assert.equal(poOf(db).length, 1);
  assert.deepEqual([db.peek("sales", a.saleId).sourcing.status, db.peek("sales", a.saleId).actualCostPaid], ["in-hand", 5]);
  const b = await sell(db, { platformOrderId: "E2", quantity: 3 });
  const po = poOf(db).find((x) => x.kind === "sale");
  assert.equal(po.quantity, 2);
  assert.equal(db.peek("sales", b.saleId).sourcing.fromStock[0].quantity, 1);
});

test("stops for the seller: at a loss, without an address, out of stock. A loss can be overruled", async () => {
  const place = async (db, callApi) => { const [po] = poOf(db); await P.placePurchaseOrderCore(db, po.id, { callApi, fetchProduct: async () => FRESH }); return db.peek("purchaseOrders", po.id); };
  const loss = withAddress();
  await sell(loss, { soldPrice: 7 });
  const callApi = api();
  const po = await place(loss, callApi);
  assert.equal(po.status, "review");
  assert.match(po.reason, /lose money: about \$7\.50 on AliExpress against \$7\.00/);
  assert.equal(callApi.calls.length, 0);
  assert.equal((await P.retryPurchaseOrderCore(loss, "u", { purchaseOrderId: poOf(loss)[0].id }, { callApi, fetchProduct: async () => FRESH })).status, "placed");

  const noAddress = db0();
  await sell(noAddress);
  assert.match((await place(noAddress, api())).reason, /address/);
  const out = withAddress();
  await sell(out, { productId: "tee", variantSku: "B" });
  assert.match((await place(out, api())).reason, /Out of stock/);
});

test("a sale cancelled before the order is placed orders nothing; after, the seller is told not to pay", async () => {
  const early = withAddress();
  const a = await sell(early);
  await early.collection("sales").doc(a.saleId).update({ status: "cancelled" });
  const callApi = api();
  await P.placePurchaseOrderCore(early, poOf(early)[0].id, { callApi, fetchProduct: async () => FRESH });
  assert.deepEqual([poOf(early)[0].status, callApi.calls.length], ["cancelled", 0]);

  const late = withAddress();
  const b = await sell(late);
  await P.placePurchaseOrderCore(late, poOf(late)[0].id, { callApi: api(), fetchProduct: async () => FRESH });
  await late.collection("sales").doc(b.saleId).update({ status: "cancelled" });
  await P.syncPurchaseOrdersForUser(late, "u", { callApi: async () => ({ aliexpress_trade_ds_order_get_response: { result: { order_status: "PLACE_ORDER_SUCCESS" } } }) });
  assert.match(poOf(late)[0].reason, /Don't pay/);
});

test("cancel: done here before placing, by hand on AliExpress after", async () => {
  const db = new FakeFirestore({ purchaseOrders: { q: { userId: "u", status: "queued" }, p: { userId: "u", status: "placed" }, r: { userId: "u", status: "received" } } });
  assert.equal((await P.cancelPurchaseOrderCore(db, "u", { purchaseOrderId: "q" })).manual, false);
  assert.equal(db.peek("purchaseOrders", "q").status, "cancelled");
  const r = await P.cancelPurchaseOrderCore(db, "u", { purchaseOrderId: "p" });
  assert.deepEqual([r.manual, db.peek("purchaseOrders", "p").status], [true, "placed"]);
  await assert.rejects(P.cancelPurchaseOrderCore(db, "u", { purchaseOrderId: "r" }), /already arrived/);
  await assert.rejects(P.cancelPurchaseOrderCore(db, "x", { purchaseOrderId: "p" }), /not found/);
});

// ── sync ────────────────────────────────────────────────────────────────────

const aeOrder = (status, amount, tracking) => ({ aliexpress_trade_ds_order_get_response: { result: { order_status: status,
  ...(amount ? { order_amount: { amount: String(amount), currency_code: "USD" } } : {}),
  ...(tracking ? { logistics_info_list: { aeop_order_logistics_info: [{ logistics_no: tracking, logistics_service: "CAINIAO" }] } } : {}) } } });
const byId = (map) => async (_m, params) => map[JSON.parse(params.single_order_query).order_id];

test("a purchase split into two AliExpress orders is as far along as the slowest; the sale gets the real cost", async () => {
  const db = new FakeFirestore({
    sales: { s: { userId: "u", status: "pending" } },
    purchaseOrders: { p: { userId: "u", kind: "sale", saleId: "s", status: "placed", aeOrderIds: ["1", "2"] } },
  });
  await P.syncPurchaseOrdersForUser(db, "u", { callApi: byId({ 1: aeOrder("WAIT_BUYER_ACCEPT_GOODS", 4.1, "T1"), 2: aeOrder("PLACE_ORDER_SUCCESS", 3) }) });
  assert.deepEqual([db.peek("purchaseOrders", "p").status, db.peek("sales", "s").actualCostPaid], ["placed", undefined], "half unpaid");
  await P.syncPurchaseOrdersForUser(db, "u", { callApi: byId({ 1: aeOrder("WAIT_BUYER_ACCEPT_GOODS", 4.1, "T1"), 2: aeOrder("WAIT_BUYER_ACCEPT_GOODS", 3, "T2") }) });
  const po = db.peek("purchaseOrders", "p");
  assert.deepEqual([po.status, po.totalCost, po.aeOrders.map((o) => o.trackingNumber)], ["shipped", 7.1, ["T1", "T2"]]);
  assert.equal(db.peek("sales", "s").actualCostPaid, 7.1);
});

test("FINISH on an order that was never paid is a closed order, not a delivery", async () => {
  const db = new FakeFirestore({ purchaseOrders: { p: { userId: "u", status: "placed", aeOrderIds: ["1"] }, q: { userId: "u", status: "shipped", trackingNumber: "T", aeOrderIds: ["1"] } } });
  await P.syncPurchaseOrdersForUser(db, "u", { callApi: byId({ 1: aeOrder("FINISH") }) });
  assert.deepEqual([db.peek("purchaseOrders", "p").status, db.peek("purchaseOrders", "q").status], ["cancelled", "delivered"]);
});

test("received for a sale goes to the sale, not to stock; to stock if the sale was cancelled", async () => {
  const seed = (status) => new FakeFirestore({
    products: { plain: { userId: "u", quantity: 0 } }, sales: { s: { userId: "u", status, sourcing: { status: "ordering" } } },
    purchaseOrders: { p: { userId: "u", kind: "sale", saleId: "s", productId: "plain", quantity: 1, status: "shipped" } },
  });
  const live = seed("pending");
  assert.equal((await P.markReceivedCore(live, "u", { purchaseOrderId: "p" })).forSaleId, "s");
  assert.deepEqual([live.peek("products", "plain").quantity, live.peek("sales", "s").sourcing.status], [0, "in-hand"]);
  const dead = seed("cancelled");
  assert.equal((await P.markReceivedCore(dead, "u", { purchaseOrderId: "p" })).added, 1);
  assert.equal(dead.peek("products", "plain").quantity, 1);
});

test("syncPurchaseOrdersForUser: status + tracking from trade.ds.order.get; closed orders skipped", async () => {
  const db = new FakeFirestore({ purchaseOrders: {
    p1: { userId: "u", status: "placed", aeOrderIds: ["1"] },
    p2: { userId: "u", status: "received", aeOrderIds: ["2"] },
  } });
  const calls = [];
  const callApi = async (method, params) => {
    calls.push(JSON.parse(params.single_order_query).order_id);
    return { aliexpress_trade_ds_order_get_response: { result: { order_status: "WAIT_BUYER_ACCEPT_GOODS",
      logistics_info_list: { aeop_order_logistics_info: [{ logistics_no: "LP123", logistics_service: "CAINIAO_STANDARD" }] } } } };
  };
  assert.deepEqual(await P.syncPurchaseOrdersForUser(db, "u", { callApi, now: () => 5 }), { updated: 1, failed: 0 });
  assert.deepEqual(calls, ["1"]);
  const po = db.peek("purchaseOrders", "p1");
  assert.deepEqual([po.status, po.trackingNumber, po.carrier], ["shipped", "LP123", "CAINIAO_STANDARD"]);
});

test("markReceivedCore: adds the units to stock once, through the restock path", async () => {
  const db = db0({});
  await db.collection("purchaseOrders").doc("po").set({ userId: "u", productId: "plain", variantSku: null, quantity: 3, status: "delivered" });
  const r = await P.markReceivedCore(db, "u", { purchaseOrderId: "po" }, { restock: (d, uid, args) => S.restockCore(d, uid, args) });
  assert.deepEqual(r, { success: true, added: 3, newQuantity: 5, forSaleId: null });
  assert.equal(db.peek("products", "plain").quantity, 5);
  assert.equal(db.peek("purchaseOrders", "po").status, "received");
  await assert.rejects(P.markReceivedCore(db, "u", { purchaseOrderId: "po" }), /Already marked received/);
  assert.equal(db.peek("products", "plain").quantity, 5);
});

test("markReceivedCore: fewer arrived → that many; a failed restock puts the order back", async () => {
  const db = db0();
  await db.collection("purchaseOrders").doc("po").set({ userId: "u", productId: "tee", variantSku: "B", quantity: 4, status: "shipped" });
  await P.markReceivedCore(db, "u", { purchaseOrderId: "po", quantity: 2 }, { restock: (d, uid, args) => S.restockCore(d, uid, args) });
  assert.equal(db.peek("products", "tee").variants[1].quantity, 2, "per-variant stock: the ordered variant");

  await db.collection("purchaseOrders").doc("po2").set({ userId: "u", productId: "plain", quantity: 1, status: "shipped" });
  await assert.rejects(P.markReceivedCore(db, "u", { purchaseOrderId: "po2" }, { restock: async () => { throw new Error("eBay down"); } }), /eBay down/);
  assert.equal(db.peek("purchaseOrders", "po2").status, "shipped");
});

test("security: a purchase whose sale id now belongs to another account never reads or writes that sale", async () => {
  const theirs = { userId: "other", status: "pending", priceSoldFor: 99 };
  const db = withAddress();
  await db.collection("sales").doc("s").set(theirs);
  const po = { userId: "u", kind: "sale", saleId: "s", productId: "plain", quantity: 1, aeOrderIds: ["1"] };
  await db.collection("purchaseOrders").doc("q").set({ ...po, status: "queued" });
  await db.collection("purchaseOrders").doc("p").set({ ...po, status: "placed" });
  const callApi = api();
  await P.placePurchaseOrderCore(db, "q", { callApi, fetchProduct: async () => FRESH });
  assert.deepEqual([db.peek("purchaseOrders", "q").status, callApi.calls.length], ["cancelled", 0]);
  await P.syncPurchaseOrdersForUser(db, "u", { callApi: byId({ 1: aeOrder("WAIT_BUYER_ACCEPT_GOODS", 5, "T") }) });
  const r = await P.markReceivedCore(db, "u", { purchaseOrderId: "p" }, { restock: async () => ({ newQuantity: 3 }) });
  assert.deepEqual([r.forSaleId, r.added], [null, 1], "the units become the owner's stock");
  assert.deepEqual(db.peek("sales", "s"), theirs);
});

test("security: two accounts with the same sale id get separate purchases", () => {
  assert.notEqual(P.purchaseIdForSale("a", "ebay_1"), P.purchaseIdForSale("b", "ebay_1"));
});
