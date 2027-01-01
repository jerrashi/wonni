/**
 * sale_shipping.js — send a sale's tracking back to where it sold.
 *
 * `markSaleShipped {saleId, trackingNumber, carrier, shippingProviderId?}`, one call for
 * eBay, Etsy and TikTok. The marketplace is told first; sales/{id} changes only
 * once it accepted. The same tracking twice is a no-op, because each call can
 * email the buyer.
 *
 * - eBay: POST /order/{id}/shipping_fulfillment for this sale's line item only.
 * - Etsy: POST /receipts/{id}/tracking. Needs the `transactions_w` scope, added to
 *   the connect screens 2026-12-31: older connections get a "Reconnect Etsy" error.
 *   Etsy ships the whole receipt at once, so every sale of it is marked.
 * - TikTok: tiktok_orders.markShippedCore (carrier = a shippingProviderId).
 * - Mercari ships from its own label / app, so it is refused.
 */

"use strict";

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const { validated } = require("./contracts");
const { ebayRequest } = require("./ebay_auth");
const { getActiveEtsyToken } = require("./etsy_auth");
const { EBAY_SECRETS } = require("./sales");

const EBAY_CARRIER = { USPS: "USPS", UPS: "UPS", FedEx: "FedEx", DHL: "DHL", other: "Other" };
const ETSY_CARRIER = { USPS: "usps", UPS: "ups", FedEx: "fedex", DHL: "dhl", other: "other" };

async function shipOnEbay(uid, sale, { trackingNumber, carrier }, { request = ebayRequest, now = Date.now }) {
  const orderId = sale.platformOrder?.orderId ?? sale.platformOrderId;
  const path = `/sell/fulfillment/v1/order/${encodeURIComponent(orderId)}`;
  let lineItemId = sale.platformOrder?.lineItemId;
  if (!lineItemId) {
    // Recorded before line ids were kept: only safe when the order has one line.
    const lines = (await request(uid, "GET", path, null, { marketplaceId: "EBAY_US" }))?.lineItems ?? [];
    if (lines.length !== 1) throw new HttpsError("failed-precondition", "This eBay order has several items. Refresh sales, then try again.");
    lineItemId = lines[0].lineItemId;
  }
  await request(uid, "POST", `${path}/shipping_fulfillment`, {
    lineItems: [{ lineItemId: String(lineItemId), quantity: sale.quantity || 1 }],
    shippedDate: new Date(now()).toISOString(),
    shippingCarrierCode: EBAY_CARRIER[carrier],
    trackingNumber,
  }, { marketplaceId: "EBAY_US" });
}

async function shipOnEtsy(uid, sale, { trackingNumber, carrier }, { getToken = getActiveEtsyToken, fetchImpl = fetch }) {
  const { accessToken, shopId, clientId } = await getToken(uid);
  const receiptId = sale.platformOrder?.orderId ?? sale.platformOrderId;
  const res = await fetchImpl(`https://openapi.etsy.com/v3/application/shops/${shopId}/receipts/${encodeURIComponent(receiptId)}/tracking`, {
    method: "POST",
    headers: { "x-api-key": clientId, Authorization: `Bearer ${accessToken}`, "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ tracking_code: trackingNumber, carrier_name: ETSY_CARRIER[carrier] }).toString(),
  });
  if (res.ok) return;
  const text = (await res.text()).slice(0, 200);
  if (res.status === 401 || (res.status === 403 && /scope/i.test(text))) {
    throw new HttpsError("failed-precondition", "Reconnect Etsy in Settings so Wonni can send tracking. This connection can only read orders.");
  }
  throw new HttpsError("failed-precondition", `Etsy refused the tracking (${res.status}): ${text}`);
}

async function markSaleShippedCore(db, uid, req, deps = {}) {
  const ref = db.collection("sales").doc(req.saleId);
  const snap = await ref.get();
  const sale = snap.exists ? snap.data() : null;
  if (!sale || sale.userId !== uid) throw new HttpsError("not-found", "Sale not found.");
  if (["cancelled", "returned"].includes(sale.status)) throw new HttpsError("failed-precondition", `This sale was ${sale.status}.`);
  const trackingNumber = String(req.trackingNumber).replace(/[^A-Za-z0-9]/g, "");
  if (!trackingNumber) throw new HttpsError("invalid-argument", "Enter a tracking number.");
  if (sale.trackingNumber === trackingNumber && sale.status !== "pending") {
    return { success: true, alreadySent: true, saleIds: [req.saleId] };
  }

  if (sale.platform === "tiktok") {
    const t = require("./tiktok_orders")._internal;
    const client = deps.tiktokClient ?? require("./tiktok_auth").tiktokClientFor(uid, { db });
    await t.markShippedCore(db, uid, client, { ...req, trackingNumber, shippingProviderName: req.carrier });
    return { success: true, alreadySent: false, saleIds: [req.saleId] };
  }
  if (!sale.platformOrderId || !["ebay", "etsy"].includes(sale.platform)) {
    throw new HttpsError("failed-precondition", sale.platform === "mercari"
      ? "Mercari has no way for Wonni to send tracking. Add it in Mercari."
      : "This sale isn't linked to a marketplace order.");
  }

  const shipment = { trackingNumber, carrier: req.carrier ?? "other" };
  try {
    await (sale.platform === "ebay" ? shipOnEbay : shipOnEtsy)(uid, sale, shipment, deps);
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    const why = e.ebayErrors?.[0]?.longMessage ?? e.ebayErrors?.[0]?.message ?? e.message;
    throw new HttpsError("failed-precondition", `The tracking wasn't accepted: ${why}`);
  }

  const ids = [req.saleId];
  if (sale.platform === "etsy" && sale.platformOrder?.orderId) {
    const all = await db.collection("sales").where("userId", "==", uid).where("platform", "==", "etsy").get();
    for (const d of all.docs) {
      if (d.id !== req.saleId && d.data().platformOrder?.orderId === sale.platformOrder.orderId) ids.push(d.id);
    }
  }
  for (const id of ids) {
    const cur = (await db.collection("sales").doc(id).get()).data();
    await db.collection("sales").doc(id).set({
      ...shipment,
      ...(!cur.status || cur.status === "pending" ? { status: "shipped" } : {}),
      shippedAt: admin.firestore.Timestamp.now(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  }
  return { success: true, alreadySent: false, saleIds: ids };
}

exports.markSaleShipped = onCall({ secrets: EBAY_SECRETS, timeoutSeconds: 60 }, validated("markSaleShipped", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return markSaleShippedCore(admin.firestore(), uid, data);
}));

exports._internal = { markSaleShippedCore };
