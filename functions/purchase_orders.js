/**
 * purchase_orders.js — AliExpress orders, always shipped to the SELLER (never to
 * the buyer: eBay, Mercari and Etsy forbid that). Wonni does everything except
 * pay: orders are created unpaid and the seller pays them on AliExpress.
 *
 * purchaseOrders/{id} = { userId, productId, variantSku, kind: "restock"|"sale",
 *   saleId, quantity, sourceVariantId, unitPrice, currency, shippingCost,
 *   aeOrderIds[], aeOrders[{id,status,trackingNumber,carrier,amount,currency}],
 *   totalCost, status, reason, saleCancelled, trackingNumber, carrier,
 *   receivedQuantity, allocatedQuantity, createdAt, updatedAt, receivedAt }
 *
 * status:
 *   queued    waiting for the worker (a sale just came in)
 *   placing   claimed; the AliExpress call may be in flight
 *   review    not placed, the seller decides (`reason` says why)
 *   failed    AliExpress refused it; nothing was ordered, safe to retry
 *   unknown   the call ended without an answer: an order MAY exist. Never
 *             retried automatically; `resolvePurchaseOrder` settles it.
 *   placed (unpaid) → paid → shipped → delivered → received | cancelled
 *
 * Rules that must hold:
 * - The record is written BEFORE the API call, and `placing` is claimed in a
 *   transaction, so a repeated trigger / poll / tap can't order twice.
 * - A sale's purchase has an id derived from the sale id (purchaseIdForSale).
 * - `ds_extend_request` (which carries AliExpress's payment options) is never sent.
 * - No AliExpress API to cancel or to look an order up by our reference is
 *   documented (checked 2026-12-31), so a placed order is cancelled by the
 *   seller on AliExpress and the sync picks that up.
 *
 * A sale first uses units that already arrived (received restock orders with
 * units not yet allocated); only the shortfall is ordered. Units received for a
 * sale go to that sale, not to stock, unless the sale was cancelled meanwhile.
 */

"use strict";

const crypto = require("crypto");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const { validated } = require("./contracts");
const { callAliexpressApi, AE_SECRETS } = require("./aliexpress_auth");

const OPEN = new Set(["placed", "paid", "shipped", "delivered"]);
const PLACEABLE = new Set(["queued", "review", "failed"]);
const PROGRESS = ["placed", "paid", "shipped", "delivered"];
const DEAD_SALE = new Set(["cancelled", "returned"]);
const MAX_QTY = 100;
const DAY_MS = 24 * 3600 * 1000;
/** An older sale was most likely fulfilled already (a first import reaches back 30 days). */
const AUTO_ORDER_MAX_AGE_MS = 7 * DAY_MS;
/** A `placing` record this old lost its worker. */
const PLACING_STALE_MS = 10 * 60 * 1000;

const round2 = (n) => Math.round((n + Number.EPSILON) * 100) / 100;
const millis = (v) => (v == null ? null : typeof v === "number" ? v : typeof v.toMillis === "function" ? v.toMillis() : new Date(v).getTime());
const orders = (db) => db.collection("purchaseOrders");

const shortHash = (s) => crypto.createHash("sha256").update(s).digest("hex").slice(0, 24);
const purchaseIdForSale = (uid, saleId) => `sale_${shortHash(`${uid}|${saleId}`)}`;
const purchaseIdForRequest = (uid, requestId) => `req_${shortHash(`${uid}|${requestId}`)}`;

/** AliExpress order_status → ours. Unknown statuses keep the current one. */
function statusFromAe(aeStatus, current, { hasTracking = false } = {}) {
  switch (aeStatus) {
    case "PLACE_ORDER_SUCCESS": return "placed";
    case "WAIT_SELLER_SEND_GOODS": case "RISK_CONTROL": case "WAIT_SELLER_EXAMINE_MONEY": return "paid";
    case "SELLER_PART_SEND_GOODS": case "WAIT_BUYER_ACCEPT_GOODS": return "shipped";
    case "FUND_PROCESSING": return "delivered";
    // FINISH also closes an order nobody paid for. Unpaid last time we looked and
    // never shipped = it was closed, not delivered.
    case "FINISH": return current === "placed" && !hasTracking ? "cancelled" : "delivered";
    case "IN_CANCEL": return "cancelled";
    default: return current;
  }
}

function normalizeAddress(a = {}) {
  const t = (v) => String(v ?? "").trim();
  const address = {
    fullName: t(a.fullName), phone: t(a.phone).replace(/[^0-9+]/g, ""), line1: t(a.line1), line2: t(a.line2),
    city: t(a.city), state: t(a.state), zip: t(a.zip), country: t(a.country || "US").toUpperCase(),
  };
  const missing = ["fullName", "phone", "line1", "city", "state", "zip"].filter((k) => !address[k]);
  if (missing.length) throw new HttpsError("invalid-argument", `Shipping address is missing: ${missing.join(", ")}.`);
  return address;
}

/** The DS order-create params for one SKU. Never add ds_extend_request here (payment options). */
function placeOrderParams({ outOrderId, aeProductId, skuAttr, quantity, address }) {
  return {
    param_place_order_request4_open_api_d_t_o: JSON.stringify({
      out_order_id: outOrderId,
      logistics_address: {
        full_name: address.fullName, contact_person: address.fullName,
        mobile_no: address.phone.replace(/^\+?1(?=\d{10}$)/, ""), phone_country: "+1",
        address: address.line1, address2: address.line2, city: address.city,
        province: address.state, zip: address.zip, country: address.country,
      },
      product_items: [{ product_id: Number(aeProductId), product_count: quantity, sku_attr: skuAttr || "" }],
    }),
  };
}

/** The product's AliExpress SKU for a variant (or the cheapest / only one). */
function pickSourceSku(product, fresh, variantSku) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  if (variants.length) {
    const v = variants.find((x) => x?.sku === variantSku);
    if (!v) throw new HttpsError("invalid-argument", "Pick which variant to reorder.");
    const sku = fresh.variants.find((s) => String(s.skuId) === String(v.sourceVariantId));
    if (!sku) throw new HttpsError("failed-precondition", "That variant isn't sold on AliExpress any more.");
    return { variant: v, sku };
  }
  const sku = [...fresh.variants].sort((a, b) => (a.price || Infinity) - (b.price || Infinity))[0];
  return { variant: null, sku: sku ?? null };
}

const aeProductIdOf = (p) => p?.aliexpressProductId || (p?.source === "aliexpress" ? p.sourceId : null) || null;

async function loadOwned(db, uid, collection, id, what) {
  const snap = await db.collection(collection).doc(String(id || "")).get();
  const data = snap.exists ? snap.data() : null;
  if (!data || data.userId !== uid) throw new HttpsError("not-found", `${what} not found.`);
  return data;
}

/**
 * The sale a purchase is for, or null. Sale ids can be reused by another account
 * once a sale is deleted, so a link only counts while the owner still matches.
 */
async function linkedSale(db, po, tx = null) {
  if (!po.saleId) return null;
  const ref = db.collection("sales").doc(po.saleId);
  const snap = await (tx ? tx.get(ref) : ref.get());
  const sale = snap.exists ? snap.data() : null;
  return sale && sale.userId === po.userId ? sale : null;
}

/** Patch the linked sale; `patchOf(sale)` → patch or null. Ownership is re-checked with the write. */
async function patchLinkedSale(db, po, patchOf) {
  return db.runTransaction(async (tx) => {
    const sale = await linkedSale(db, po, tx);
    const patch = sale && patchOf(sale);
    if (patch) tx.update(db.collection("sales").doc(po.saleId), patch);
    return !!patch;
  });
}

// ── placing ─────────────────────────────────────────────────────────────────

/**
 * Did the create call get an answer that says "no order"? Only AliExpress's own
 * refusal counts. Timeouts, dropped connections, unreadable bodies and its
 * "try again later" errors leave it open whether an order exists.
 */
function isDefiniteRefusal(e) {
  if (!(e instanceof HttpsError) || e.code !== "failed-precondition") return false;
  return !/timeout|timed.?out|unavailable|system.?(error|busy)|isp\.|internal|busy/i.test(`${e.details?.aliexpressCode ?? ""} ${e.message}`);
}

function parsePlacedOrder(response) {
  // Both envelope names are seen in the wild.
  const result = response?.aliexpress_ds_order_create_response?.result ?? response?.aliexpress_trade_buy_placeorder_response?.result;
  const list = result?.order_list?.number ?? result?.order_list ?? [];
  const ids = (Array.isArray(list) ? list : [list]).filter((x) => x != null && x !== "" && typeof x !== "object").map(String);
  const ok = result?.is_success === true || result?.is_success === "true";
  const refused = result?.is_success === false || result?.is_success === "false";
  return { ids, ok, refused, why: result?.error_msg || result?.error_code || null };
}

/** Exactly one caller gets to place an order; everyone else gets null. */
async function claimForPlacing(db, id, nowMs) {
  return db.runTransaction(async (tx) => {
    const ref = orders(db).doc(id);
    const snap = await tx.get(ref);
    const po = snap.exists ? snap.data() : null;
    if (!po || !PLACEABLE.has(po.status)) return null;
    const attempt = (po.attempt ?? 0) + 1;
    tx.update(ref, { status: "placing", attempt, reason: null, updatedAt: nowMs });
    return { ...po, attempt };
  });
}

/** What a sale brings in, for the loss check: real take-home, else the item total. */
function saleProceeds(sale) {
  if (Number.isFinite(sale?.takeHome)) return sale.takeHome;
  const price = Number(sale?.priceSoldFor);
  return price > 0 ? price * (sale.quantity || 1) : null;
}

/**
 * Place one recorded purchase. Returns the patch that was saved. Never throws
 * for an AliExpress outcome: the record's status + reason carry it.
 * A loss stops it once (`lossWarned`); going ahead after that is the seller's call.
 */
async function placePurchaseOrderCore(db, id, { callApi = callAliexpressApi, fetchProduct, now = Date.now } = {}) {
  const po = await claimForPlacing(db, id, now());
  if (!po) return null;
  const ref = orders(db).doc(id);
  const uid = po.userId;
  const save = async (patch) => {
    const full = { ...patch, updatedAt: now() };
    await ref.update(full);
    return full;
  };

  // Everything up to the create call is read-only on AliExpress: any failure
  // here means nothing was ordered.
  let params, sku, fresh;
  let cost = {};
  try {
    const product = await loadOwned(db, uid, "products", po.productId, "Product");
    const sale = await linkedSale(db, po);
    if (po.saleId && (!sale || sale.isDeleted || DEAD_SALE.has(sale.status))) {
      return await save({ status: "cancelled", reason: "The sale was cancelled before this was ordered.", saleCancelled: true });
    }
    const aeProductId = aeProductIdOf(product);
    if (!aeProductId) throw new HttpsError("failed-precondition", "This product wasn't imported from AliExpress.");
    const saved = po.address ?? (await db.doc(`users/${uid}/settings/aliexpressRestock`).get()).data()?.address;
    if (!saved) throw new HttpsError("failed-precondition", "Add the address AliExpress should ship to.");
    const address = normalizeAddress(saved);

    const fetcher = fetchProduct ?? ((pid, url) => require("./aliexpress_product")._internal.mapDsProductFor(pid, url, uid, { callApi }));
    fresh = await fetcher(String(aeProductId), product.aliexpressUrl || product.sourceUrl || "");
    ({ sku } = pickSourceSku(product, fresh, po.variantSku));
    if (sku && sku.stock === 0) throw new HttpsError("failed-precondition", "Out of stock on AliExpress right now.");
    if (sku && Number.isFinite(sku.stock) && sku.stock < po.quantity) {
      throw new HttpsError("failed-precondition", `AliExpress has only ${sku.stock} left; this needs ${po.quantity}.`);
    }

    const unitPrice = sku?.price ?? fresh.price ?? null;
    const shippingCost = Number.isFinite(product.sourceShippingCost) ? product.sourceShippingCost : null;
    cost = { sourceVariantId: sku?.skuId != null ? String(sku.skuId) : null, unitPrice, currency: fresh.currency ?? "USD", shippingCost };
    const proceeds = saleProceeds(sale);
    const estimate = unitPrice > 0 ? round2(unitPrice * po.quantity + (shippingCost ?? 0)) : null;
    if (sale && !po.lossWarned && cost.currency === "USD" && estimate != null && proceeds != null && estimate >= proceeds) {
      return await save({ ...cost, status: "review", lossWarned: true,
        reason: `This would lose money: about $${estimate.toFixed(2)} on AliExpress against $${proceeds.toFixed(2)} from the sale.` });
    }
    // A fresh reference per attempt: the last one was refused, not pending.
    const outOrderId = po.attempt > 1 ? `${id}_${po.attempt}` : id;
    params = placeOrderParams({ outOrderId, aeProductId, skuAttr: sku?.skuAttr, quantity: po.quantity, address });
  } catch (e) {
    return save({ ...cost, status: "review", reason: e.message });
  }

  let placed;
  try {
    placed = parsePlacedOrder(await callApi("aliexpress.ds.order.create", params, uid));
  } catch (e) {
    if (isDefiniteRefusal(e)) return save({ ...cost, status: "failed", reason: e.message });
    console.error(`[purchaseOrders] ${id}: no clear answer from AliExpress: ${e.message}`);
    return save({ ...cost, status: "unknown", reason: UNKNOWN_REASON });
  }
  if (placed.ids.length) {
    return save({ ...cost, status: "placed", reason: null, aeOrderIds: placed.ids, aeOrders: placed.ids.map((x) => ({ id: x, status: "placed" })) });
  }
  if (placed.refused) return save({ ...cost, status: "failed", reason: `AliExpress didn't place the order: ${placed.why || "no reason given"}.` });
  return save({ ...cost, status: "unknown", reason: UNKNOWN_REASON });
}

const UNKNOWN_REASON = "AliExpress didn't confirm this order. Check your AliExpress orders: it may have gone through.";

function newPurchase(fields, nowMs) {
  return {
    variantSku: null, saleId: null, sourceVariantId: null, unitPrice: null, currency: "USD", shippingCost: null,
    aeOrderIds: [], aeOrders: [], totalCost: null, status: "queued", reason: null, attempt: 0, saleCancelled: false,
    trackingNumber: null, carrier: null, receivedQuantity: null, allocatedQuantity: 0,
    createdAt: nowMs, updatedAt: nowMs, receivedAt: null, ...fields,
  };
}

/** Create `id` unless it exists. Returns true when this call created it. */
async function createOnce(db, id, doc) {
  return db.runTransaction(async (tx) => {
    const ref = orders(db).doc(id);
    if ((await tx.get(ref)).exists) return false;
    tx.set(ref, doc);
    return true;
  });
}

/** "Order more stock" button. `requestId` (one per tap) makes a resend harmless. */
async function createRestockOrderCore(db, uid, req, deps = {}) {
  const now = deps.now ?? Date.now;
  const quantity = Math.floor(Number(req.quantity));
  if (!(quantity >= 1 && quantity <= MAX_QTY)) throw new HttpsError("invalid-argument", `Quantity must be 1 to ${MAX_QTY}.`);
  const address = normalizeAddress(req.address);
  const product = await loadOwned(db, uid, "products", req.productId, "Product");
  if (!aeProductIdOf(product)) throw new HttpsError("failed-precondition", "This product wasn't imported from AliExpress.");
  const variants = Array.isArray(product.variants) ? product.variants : [];
  if (variants.length && !variants.some((v) => v?.sku === req.variantSku)) {
    throw new HttpsError("invalid-argument", "Pick which variant to reorder.");
  }

  const id = req.requestId ? purchaseIdForRequest(uid, req.requestId) : orders(db).doc().id;
  // "review", not "queued": the worker must not race this call.
  await createOnce(db, id, newPurchase({
    userId: uid, productId: String(req.productId), variantSku: variants.length ? req.variantSku : null,
    kind: "restock", quantity, address, status: "review",
  }, now()));
  await db.doc(`users/${uid}/settings/aliexpressRestock`).set({ address, updatedAt: now() }, { merge: true });
  await placePurchaseOrderCore(db, id, deps);
  return resultOf(db, id);
}

async function resultOf(db, id) {
  const po = (await orders(db).doc(id).get()).data();
  if (["review", "failed", "unknown"].includes(po.status)) {
    throw new HttpsError("failed-precondition", po.reason, { purchaseOrderId: id, status: po.status });
  }
  return { purchaseOrderId: id, aeOrderIds: po.aeOrderIds ?? [], status: po.status };
}

/** The seller says go (a `review` / `failed` purchase). */
async function retryPurchaseOrderCore(db, uid, { purchaseOrderId }, deps = {}) {
  const po = await loadOwned(db, uid, "purchaseOrders", purchaseOrderId, "Order");
  if (po.status === "unknown") throw new HttpsError("failed-precondition", UNKNOWN_REASON);
  if (!PLACEABLE.has(po.status)) throw new HttpsError("failed-precondition", "This order was already placed.");
  await placePurchaseOrderCore(db, purchaseOrderId, deps);
  return resultOf(db, purchaseOrderId);
}

/** Settle an `unknown` purchase after the seller looked on AliExpress. */
async function resolvePurchaseOrderCore(db, uid, { purchaseOrderId, aeOrderIds }, { now = Date.now } = {}) {
  await loadOwned(db, uid, "purchaseOrders", purchaseOrderId, "Order");
  const ids = [...new Set((aeOrderIds ?? []).map((x) => String(x).trim()).filter(Boolean))];
  if (ids.some((x) => !/^\d{8,25}$/.test(x))) throw new HttpsError("invalid-argument", "An AliExpress order number is digits only.");
  return db.runTransaction(async (tx) => {
    const ref = orders(db).doc(purchaseOrderId);
    const po = (await tx.get(ref)).data();
    if (po.status !== "unknown") throw new HttpsError("failed-precondition", "This order doesn't need checking.");
    const patch = ids.length
      ? { status: "placed", reason: null, aeOrderIds: ids, aeOrders: ids.map((x) => ({ id: x, status: "placed" })) }
      : { status: "failed", reason: "Not on AliExpress. You can place it again." };
    tx.update(ref, { ...patch, updatedAt: now() });
    return { purchaseOrderId, aeOrderIds: ids, status: patch.status };
  });
}

/** Cancel. Not placed yet → done here. Placed → the seller has to do it on AliExpress. */
async function cancelPurchaseOrderCore(db, uid, { purchaseOrderId }, { now = Date.now } = {}) {
  await loadOwned(db, uid, "purchaseOrders", purchaseOrderId, "Order");
  return db.runTransaction(async (tx) => {
    const ref = orders(db).doc(purchaseOrderId);
    const po = (await tx.get(ref)).data();
    if (po.status === "cancelled") return { status: "cancelled", manual: false, message: "Already cancelled." };
    if (PLACEABLE.has(po.status)) {
      tx.update(ref, { status: "cancelled", reason: null, updatedAt: now() });
      return { status: "cancelled", manual: false, message: "Cancelled. Nothing was ordered." };
    }
    if (po.status === "placing" || po.status === "unknown") throw new HttpsError("failed-precondition", UNKNOWN_REASON);
    if (po.status === "received") throw new HttpsError("failed-precondition", "This order already arrived.");
    tx.update(ref, { cancelRequestedAt: now(), updatedAt: now() });
    return { status: po.status, manual: true, message: po.status === "placed"
      ? "Don't pay for it, or cancel it on AliExpress. Wonni updates when AliExpress closes it."
      : "Already paid, so cancel or refund it on AliExpress. Wonni updates when AliExpress closes it." };
  });
}

// ── sale → purchase ─────────────────────────────────────────────────────────

/** Should this new sale trigger buying at all? */
function saleNeedsSourcing({ product, sale, nowMs }) {
  if (!product || product.source !== "aliexpress" || !aeProductIdOf(product)) return false;
  if (product.orderOnSale === false) return false;       // the seller holds this one
  if (sale.platform === "manual" || !sale.platformOrderId) return false; // logged by hand
  if ((sale.status ?? "pending") !== "pending" || sale.trackingNumber) return false; // already handled
  const soldAt = millis(sale.soldAt);
  return soldAt == null || nowMs - soldAt <= AUTO_ORDER_MAX_AGE_MS;
}

/** Take up to `need` units out of restock orders that already arrived. */
async function allocateReceived(db, uid, { productId, variantSku, need }) {
  const snap = await orders(db).where("userId", "==", uid).where("productId", "==", productId).where("status", "==", "received").get();
  let left = need;
  const used = [];
  for (const d of snap.docs) {
    if (left <= 0) break;
    const take = await db.runTransaction(async (tx) => {
      const ref = orders(db).doc(d.id);
      const po = (await tx.get(ref)).data();
      if (!po || (po.variantSku ?? null) !== (variantSku ?? null)) return null;
      if (po.kind === "sale" && !po.saleCancelled) return null; // those units belong to their own sale
      const free = (po.receivedQuantity ?? 0) - (po.allocatedQuantity ?? 0);
      const n = Math.min(free, left);
      if (n <= 0) return null;
      tx.update(ref, { allocatedQuantity: (po.allocatedQuantity ?? 0) + n });
      const unitCost = po.totalCost != null ? po.totalCost / po.quantity
        : po.unitPrice != null ? po.unitPrice + (po.shippingCost ?? 0) / po.quantity : null;
      return { n, unitCost };
    });
    if (!take) continue;
    used.push({ purchaseOrderId: d.id, quantity: take.n, unitCost: take.unitCost });
    left -= take.n;
  }
  return { used, left };
}

/**
 * Called by recordSaleCore on a sale's first write (best effort there). Database
 * only: the AliExpress call happens in onPurchaseOrderCreated.
 * Returns the sale's `sourcing` block, or null when there is nothing to buy.
 */
async function planPurchaseForSale(db, uid, { product, productId, saleId, sale }, { now = Date.now } = {}) {
  if (!saleNeedsSourcing({ product, sale, nowMs: now() })) return null;
  const quantity = sale.quantity || 1;
  const variantSku = sale.variantSku ?? null;
  const { used, left } = await allocateReceived(db, uid, { productId, variantSku, need: quantity });

  let purchaseOrderId = null;
  if (left > 0) {
    purchaseOrderId = purchaseIdForSale(uid, saleId);
    const created = await createOnce(db, purchaseOrderId, newPurchase({ userId: uid, productId, variantSku, kind: "sale", saleId, quantity: left }, now()));
    if (!created) {
      const prev = (await orders(db).doc(purchaseOrderId).get()).data();
      if (prev?.userId !== uid || prev?.saleId !== saleId) throw new Error(`purchase ${purchaseOrderId} belongs to something else`);
    }
  }
  const sourcing = { status: left > 0 ? "ordering" : "in-hand", purchaseOrderId, fromStock: used };
  const patch = { sourcing };
  if (!left && used.every((u) => u.unitCost != null)) {
    patch.actualCostPaid = round2(used.reduce((s, u) => s + u.unitCost * u.quantity, 0));
  }
  await db.collection("sales").doc(saleId).set(patch, { merge: true });
  return sourcing;
}

// ── sync ────────────────────────────────────────────────────────────────────

/** trade.ds.order.get `result` → one aeOrders entry. */
function orderUpdateFromAe(result, prev) {
  const info = result?.logistics_info_list?.aeop_order_logistics_info ?? result?.logistics_info_list ?? [];
  const first = (Array.isArray(info) ? info : []).find((l) => l?.logistics_no);
  const trackingNumber = first?.logistics_no ?? prev.trackingNumber ?? null;
  const amount = parseFloat(result?.order_amount?.amount);
  return {
    id: prev.id,
    status: statusFromAe(result?.order_status, prev.status, { hasTracking: !!trackingNumber }),
    trackingNumber,
    carrier: first?.logistics_service ?? prev.carrier ?? null,
    amount: Number.isFinite(amount) ? amount : prev.amount ?? null,
    currency: result?.order_amount?.currency_code ?? prev.currency ?? null,
  };
}

/** AliExpress can split one purchase into several orders: it's only as far along as the slowest. */
function combineAeOrders(aeOrders) {
  const live = aeOrders.filter((o) => o.status !== "cancelled");
  const pool = live.length ? live : aeOrders;
  const status = live.length ? PROGRESS[Math.min(...live.map((o) => Math.max(0, PROGRESS.indexOf(o.status))))] : "cancelled";
  const tracked = pool.find((o) => o.trackingNumber);
  const priced = live.length > 0 && live.every((o) => o.amount != null && o.currency === "USD");
  return {
    status,
    trackingNumber: tracked?.trackingNumber ?? null,
    carrier: tracked?.carrier ?? null,
    totalCost: priced ? round2(live.reduce((s, o) => s + o.amount, 0)) : null,
  };
}

async function syncOne(db, uid, id, po, { callApi, now }) {
  const prev = po.aeOrders?.length ? po.aeOrders : (po.aeOrderIds ?? []).map((x) => ({ id: String(x), status: po.status }));
  const aeOrders = [];
  for (const o of prev) {
    if (o.status === "cancelled") { aeOrders.push(o); continue; }
    const r = await callApi("aliexpress.trade.ds.order.get", { single_order_query: JSON.stringify({ order_id: o.id }) }, uid);
    const result = r?.aliexpress_trade_ds_order_get_response?.result;
    aeOrders.push(result ? orderUpdateFromAe(result, o) : o);
  }
  const combined = combineAeOrders(aeOrders);
  const next = { aeOrders, ...combined, totalCost: combined.totalCost ?? po.totalCost ?? null };

  const sale = await linkedSale(db, po);
  next.saleCancelled = !!po.saleId && (!sale || !!sale.isDeleted || DEAD_SALE.has(sale.status));
  if (next.saleCancelled && next.status === "placed") next.reason = "The sale was cancelled. Don't pay for this order.";

  const same = (k) => JSON.stringify(next[k] ?? null) === JSON.stringify(po[k] ?? null);
  const changed = !Object.keys(next).every(same);
  if (changed) {
    // The seller can mark it received while AliExpress is answering: never undo that.
    const saved = await db.runTransaction(async (tx) => {
      const ref = orders(db).doc(id);
      const cur = (await tx.get(ref)).data();
      if (!cur || !OPEN.has(cur.status)) return false;
      tx.update(ref, { ...next, updatedAt: now() });
      return true;
    });
    if (!saved) return false;
  }
  // The real cost counts once it's paid.
  if (sale && !next.saleCancelled && next.totalCost != null && ["paid", "shipped", "delivered"].includes(next.status)) {
    const fromStock = sale.sourcing?.fromStock ?? [];
    if (fromStock.every((u) => u.unitCost != null)) {
      const cost = round2(next.totalCost + fromStock.reduce((s, u) => s + u.unitCost * u.quantity, 0));
      await patchLinkedSale(db, po, (cur) => (cur.actualCostPaid !== cost ? { actualCostPaid: cost } : null));
    }
  }
  return changed;
}

async function syncPurchaseOrdersForUser(db, uid, { callApi = callAliexpressApi, now = Date.now } = {}) {
  const snap = await orders(db).where("userId", "==", uid).get();
  let updated = 0, failed = 0;
  for (const d of snap.docs) {
    const po = d.data();
    if (po.status === "placing" && now() - (po.updatedAt ?? 0) > PLACING_STALE_MS) {
      await orders(db).doc(d.id).update({ status: "unknown", reason: UNKNOWN_REASON, updatedAt: now() });
      updated++;
      continue;
    }
    if (!OPEN.has(po.status) || (po.status === "delivered" && po.totalCost != null)) continue;
    try {
      if (await syncOne(db, uid, d.id, po, { callApi, now })) updated++;
    } catch (e) {
      if (e instanceof HttpsError && /Reconnect AliExpress|not connected/.test(e.message)) throw e; // would repeat for every order
      console.warn(`[syncPurchaseOrders] ${uid}/${d.id}: ${e.message}`);
      failed++;
    }
  }
  return { updated, failed };
}

// ── receiving ───────────────────────────────────────────────────────────────

async function markReceivedCore(db, uid, { purchaseOrderId, quantity }, { restock, now = Date.now } = {}) {
  const addStock = restock ?? ((...a) => require("./sales")._internal.restockCore(...a));
  await loadOwned(db, uid, "purchaseOrders", purchaseOrderId, "Order");
  const ref = orders(db).doc(purchaseOrderId);
  // Claimed in a transaction, and before the stock push, so two taps or a retry
  // after a cascade failure can't add the units twice.
  const { po, qty, forSale } = await db.runTransaction(async (tx) => {
    const cur = (await tx.get(ref)).data();
    if (cur.status === "received") throw new HttpsError("failed-precondition", "Already marked received; stock was added then.");
    if (cur.status === "cancelled") throw new HttpsError("failed-precondition", "This order was cancelled.");
    if (!OPEN.has(cur.status)) throw new HttpsError("failed-precondition", "This order hasn't been placed on AliExpress.");
    const n = quantity == null ? cur.quantity : Math.floor(Number(quantity));
    if (!(n >= 0 && n <= MAX_QTY)) throw new HttpsError("invalid-argument", "Enter how many arrived.");
    const sale = await linkedSale(db, cur, tx);
    const keep = !!sale && !sale.isDeleted && !DEAD_SALE.has(sale.status);
    tx.update(ref, { status: "received", receivedQuantity: n, receivedAt: now(), updatedAt: now(), saleCancelled: !!cur.saleId && !keep });
    return { po: cur, qty: n, forSale: keep };
  });

  if (forSale) {
    await patchLinkedSale(db, po, (sale) => ({ sourcing: { ...(sale.sourcing ?? {}), status: qty >= po.quantity ? "in-hand" : "short" } }));
    return { success: true, added: 0, newQuantity: null, forSaleId: po.saleId };
  }
  let r = { newQuantity: null };
  try {
    if (qty > 0) r = await addStock(db, uid, { productId: po.productId, variantSku: po.variantSku ?? null, delta: qty });
  } catch (e) {
    // Stock wasn't added: put the order back so "Mark received" can be retried.
    await ref.update({ status: po.status, receivedQuantity: null, receivedAt: null, updatedAt: now() });
    throw e;
  }
  return { success: true, added: qty, newQuantity: r.newQuantity ?? null, forSaleId: null };
}

// ── functions ───────────────────────────────────────────────────────────────

function requireUid(request) {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return uid;
}
const callable = (name, opts, core) => onCall(opts, validated(name, (data, request) => core(admin.firestore(), requireUid(request), data)));
const { EBAY_SECRETS } = require("./sales");

exports.aliexpressCreateRestockOrder = callable("aliexpressCreateRestockOrder", { secrets: AE_SECRETS, timeoutSeconds: 60 }, createRestockOrderCore);
exports.retryPurchaseOrder = callable("retryPurchaseOrder", { secrets: AE_SECRETS, timeoutSeconds: 60 }, retryPurchaseOrderCore);
exports.resolvePurchaseOrder = callable("resolvePurchaseOrder", {}, resolvePurchaseOrderCore);
exports.cancelPurchaseOrder = callable("cancelPurchaseOrder", {}, cancelPurchaseOrderCore);
exports.syncPurchaseOrders = callable("syncPurchaseOrders", { secrets: AE_SECRETS, timeoutSeconds: 120 }, (db, uid) => syncPurchaseOrdersForUser(db, uid));
exports.markPurchaseOrderReceived = callable("markPurchaseOrderReceived",
  { secrets: [...new Set([...AE_SECRETS, ...EBAY_SECRETS])], timeoutSeconds: 120 }, markReceivedCore);

/** A sale queued a purchase: place it, unpaid. */
exports.onPurchaseOrderCreated = onDocumentCreated(
  { document: "purchaseOrders/{id}", secrets: AE_SECRETS, timeoutSeconds: 120 },
  async (event) => {
    if (event.data?.data()?.status !== "queued") return;
    const r = await placePurchaseOrderCore(admin.firestore(), event.params.id);
    if (r) console.log(`[onPurchaseOrderCreated] ${event.params.id}: ${r.status}`);
  });

exports.syncPurchaseOrdersScheduled = onSchedule(
  { schedule: "every 6 hours", secrets: AE_SECRETS, timeoutSeconds: 540 },
  async () => {
    const db = admin.firestore();
    const snaps = await db.collectionGroup("integrations").where("isConnected", "==", true).get();
    const uids = [...new Set(snaps.docs.filter((d) => d.id === "aliexpress").map((d) => d.ref.parent.parent.id))];
    for (const uid of uids) {
      try {
        const r = await syncPurchaseOrdersForUser(db, uid);
        if (r.updated || r.failed) console.log(`[syncPurchaseOrdersScheduled] uid=${uid} ${JSON.stringify(r)}`);
      } catch (e) {
        console.error(`[syncPurchaseOrdersScheduled] uid=${uid}: ${e.message}`);
      }
    }
  });

exports._internal = {
  statusFromAe, normalizeAddress, placeOrderParams, pickSourceSku, isDefiniteRefusal, parsePlacedOrder,
  purchaseIdForSale, placePurchaseOrderCore, createRestockOrderCore, retryPurchaseOrderCore,
  resolvePurchaseOrderCore, cancelPurchaseOrderCore, saleNeedsSourcing, planPurchaseForSale,
  orderUpdateFromAe, combineAeOrders, syncPurchaseOrdersForUser, markReceivedCore,
};
