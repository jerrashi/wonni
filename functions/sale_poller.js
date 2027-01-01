/**
 * sale_poller.js — syncSales + getOrderTakeHome
 *
 * Consolidated from the nested tree's `sale_poller.js` (719 L) + `sale_fetch.js`
 * (198 L), rebased onto:
 *   - the canonical `products/{id}` model (was `listings/{id}`)
 *   - the shared eBay app keyset via `ebayRequest` (was per-user isSandbox)
 *   - the ONE write path `recordSaleCore` (was a bare `sales.add()` + a separate
 *     `decrementAndCascadeInternal`)
 *
 * syncSales        — on-demand poll of eBay + Etsy for orders not yet in sales/.
 * getOrderTakeHome — fetch a recorded sale's net payout (eBay Finances / Etsy
 *                    Payments) and persist it onto the sale.
 *
 * eBay order + finance reads need the `sell.fulfillment` / `sell.finances`
 * scopes. `ebay_auth.refreshScopeFor` sends them only for accounts that granted
 * them; `hasOrderReadScopes` gates the poll with a friendly "reconnect" error.
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const admin = require("firebase-admin");

const { validated } = require("./contracts");
const {
  ebayRequest, hasOrderReadScopes,
} = require("./ebay_auth");
const { getActiveEtsyToken } = require("./etsy_auth");
const { variantSkuFor } = require("./ebay_listing");
const { _internal, EBAY_SECRETS } = require("./sales");

const { recordSaleCore, resolveSaleId } = _internal;
const DEFAULT_LOOKBACK_MS = 30 * 24 * 60 * 60 * 1000;

// ── product matching ───────────────────────────────────────────────────────

/** eBay SKU → { productId, variantSku } for every product this user owns. */
function buildEbaySkuMap(productDocs) {
  const map = new Map();
  for (const doc of productDocs) {
    const p = doc.data();
    const variants = Array.isArray(p.variants) ? p.variants : [];
    variants.forEach((v, i) => {
      const sku = v.ebayVariantSku || variantSkuFor(doc.id, v, i);
      if (sku && !map.has(sku)) map.set(sku, { productId: doc.id, variantSku: v.sku ?? null });
    });
    // The product id is the SKU of a plain eBay listing. Mapped for EVERY product,
    // variants or not: a product with one choice posts to eBay as a plain listing
    // (SKU = product id), and when only the variant SKUs were mapped its sales
    // matched nothing and were skipped silently (2026-11-27: a muffler with one
    // "Style" sold on eBay and reached Wonni 17 h later, through a later push).
    if (!map.has(doc.id)) map.set(doc.id, { productId: doc.id, variantSku: null });
    // Legacy iOS SKU, for listings not yet migrated off `listings/`.
    if (!map.has(`wonni_${doc.id}`)) map.set(`wonni_${doc.id}`, { productId: doc.id, variantSku: null });
  }
  return map;
}

/** Etsy listing id (string) → { productId, variantSku }. */
function buildEtsyListingMap(productDocs) {
  const map = new Map();
  for (const doc of productDocs) {
    const p = doc.data();
    const add = (id, variantSku) => {
      if (id != null && !map.has(String(id))) map.set(String(id), { productId: doc.id, variantSku });
    };
    add(p.crossPostListingIds?.etsy, null);
    add(p.etsyListingId, null);
    for (const v of Array.isArray(p.variants) ? p.variants : []) {
      add(v.crossPostListingIds?.etsy, v.sku ?? null);
    }
  }
  return map;
}

// ── eBay order → canonical sale fields ─────────────────────────────────────

const num = (v) => {
  const n = parseFloat(v ?? "0");
  return Number.isFinite(n) ? n : 0;
};

/** eBay order lifecycle → our SaleStatus. Cancellation wins over fulfillment. */
function resolveEbayStatus(order, hasTracking) {
  if (order.cancelStatus?.cancelState === "CANCELED") return "cancelled";
  if (order.orderFulfillmentStatus === "FULFILLED") return "complete";
  if (hasTracking) return "shipped";
  return "pending";
}

function ebayBuyerAddress(order) {
  const shipTo = (order.fulfillmentStartInstructions ?? [])
    .map((i) => i.shippingStep?.shipTo)
    .find(Boolean);
  const a = shipTo?.contactAddress ?? order.buyer?.buyerRegistrationAddress?.contactAddress ?? {};
  const name = shipTo?.fullName ?? order.buyer?.buyerRegistrationAddress?.fullName ?? null;
  if (!a.addressLine1 && !name) return null;
  return {
    name,
    line1: a.addressLine1 ?? null,
    line2: a.addressLine2 ?? null,
    city: a.city ?? null,
    state: a.stateOrProvince ?? null,
    zip: a.postalCode ?? null,
    country: a.countryCode ?? "US",
  };
}

const unitOf = (total, quantity) => Math.round((total / quantity) * 10000) / 10000;
const cents = (v) => (v == null ? null : Math.round(v * 100) / 100);

/** What one line item sold for in total (all units, after the seller's discount). */
const ebayLineTotal = (li) => num(li.discountedLineItemCost?.value ?? li.lineItemCost?.value);

/** This line's part of the order, for splitting order-level money (shipping, take-home, label). */
function ebayLineShare(order, lineItem) {
  const lines = order.lineItems ?? [];
  if (lines.length <= 1) return 1;
  const all = lines.reduce((s, li) => s + ebayLineTotal(li), 0);
  return all > 0 ? ebayLineTotal(lineItem) / all : 1 / lines.length;
}

/**
 * One eBay order + one matched line item → the `fields` arg for recordSaleCore.
 * One sale per line item: an order of two products is two sales (before
 * 2026-12-31 the second one merged into the first and never left stock).
 * `soldPrice` is PER UNIT. `tracking` / `finance` are the optional order lookups.
 */
function ebayOrderToSaleFields(order, lineItem, match, { tracking, finance, platformOrderId } = {}) {
  const hasTracking = !!tracking?.trackingNumber;
  const quantity = Number(lineItem.quantity) || 1;
  const share = ebayLineShare(order, lineItem);
  const lineTotal = ebayLineTotal(lineItem) || num(order.pricingSummary?.priceSubtotal?.value ?? order.pricingSummary?.total?.value) * share;
  return {
    platform: "ebay",
    productId: match.productId,
    variantSku: match.variantSku,
    soldPrice: unitOf(lineTotal, quantity),
    shippingRevenue: cents(num(order.pricingSummary?.deliveryCost?.value) * share) || null,
    shippingLabelCost: cents(finance?.labelCost == null ? null : finance.labelCost * share),
    takeHome: cents(finance?.takeHome == null ? null : finance.takeHome * share),
    quantity,
    soldAt: order.creationDate ?? null,
    platformOrderId: platformOrderId ?? order.orderId,
    platformItemId: lineItem.legacyItemId ?? null,
    platformOrder: { orderId: order.orderId, lineItemId: lineItem.lineItemId ?? null, share },
    buyerName: order.buyer?.username ?? null,
    buyerAddress: ebayBuyerAddress(order),
    trackingNumber: tracking?.trackingNumber ?? null,
    carrier: tracking?.carrier ?? null,
    listingTitle: lineItem.title ?? null,
    thumbnailUrl: lineItem.image?.imageUrl ?? null,
    status: resolveEbayStatus(order, hasTracking),
    source: "ebay-poll",
    cascade: true,
  };
}

/**
 * Dedupe ids for an order's lines: the order id itself when there is one line
 * (every sale recorded so far), else `<order>-<line id>`. A multi-line order
 * recorded before 2026-12-31 already sits at the plain id as ONE sale; the line
 * it stands for keeps that id, so a re-read doesn't take its stock twice.
 * `lines` = [{lineId, productId, variantSku}] for the WHOLE order.
 */
function saleIdsForLines(orderId, lines, legacySale) {
  if (lines.length <= 1) return [orderId];
  let owner = -1;
  if (legacySale) {
    owner = lines.findIndex((l) => legacySale.platformOrder?.lineItemId != null
      ? String(legacySale.platformOrder.lineItemId) === String(l.lineId)
      : (l.productId ?? null) === (legacySale.productId ?? null) && (l.variantSku ?? null) === (legacySale.variantSku ?? null));
  }
  return lines.map((l, i) => (i === owner ? orderId : `${orderId}-${l.lineId}`));
}

async function findSale(db, uid, platform, platformOrderId) {
  const snap = await db.collection("sales").doc(await resolveSaleId(db, uid, platform, platformOrderId)).get();
  return snap.exists && snap.data()?.userId === uid ? snap.data() : null;
}

/**
 * Orders are read by LAST CHANGE, so shipped / cancelled come back around. One
 * that isn't recorded yet is only added while it's recent and not cancelled:
 * anything else would take stock for a sale that is over.
 */
function mayCreateSale(status, createdMs, nowMs = Date.now()) {
  return status !== "cancelled" && (createdMs == null || nowMs - createdMs <= DEFAULT_LOOKBACK_MS);
}

const etsyMoney = (m) => (m ? num(m.amount) / (m.divisor || 100) : 0);

/** Etsy receipt → one recordSaleCore `fields` per transaction (line item). */
function etsyReceiptToSales(receipt, matchOf, takeHome, legacySale = null) {
  const receiptId = String(receipt.receipt_id);
  const etsyStatus = String(receipt.status ?? "").toLowerCase();
  const status =
    etsyStatus === "completed" ? "complete"
      : etsyStatus === "canceled" ? "cancelled"
        : receipt.is_shipped ? "shipped"
          : "pending";
  const txs = receipt.transactions?.length ? receipt.transactions : [{}];
  const matches = txs.map((t) => matchOf(t) ?? null);
  const ids = saleIdsForLines(receiptId, txs.map((t, i) => ({ lineId: t.transaction_id ?? i + 1, ...matches[i] })), legacySale);
  const qtyOf = (t) => Number(t.quantity) || 1;
  const listTotal = txs.reduce((s, t) => s + etsyMoney(t.price) * qtyOf(t), 0);
  const receiptTotal = etsyMoney(receipt.total_price);
  const shipment = (receipt.shipments ?? []).find((s) => s.tracking_code);
  return txs.map((t, i) => {
    const quantity = qtyOf(t);
    const share = txs.length === 1 ? 1 : listTotal > 0 ? (etsyMoney(t.price) * quantity) / listTotal : 1 / txs.length;
    return {
      platform: "etsy",
      productId: matches[i]?.productId ?? null,
      variantSku: matches[i]?.variantSku ?? null,
      soldPrice: unitOf((receiptTotal || listTotal) * share, quantity),
      takeHome: cents(takeHome == null ? null : takeHome * share),
      quantity,
      soldAt: (receipt.created_timestamp ?? receipt.creation_tsz ?? Math.floor(Date.now() / 1000)) * 1000,
      platformOrderId: ids[i],
      platformOrder: { orderId: receiptId, lineItemId: t.transaction_id != null ? String(t.transaction_id) : null, share },
      listingTitle: t.title ?? null,
      buyerName: receipt.name ?? null,
      buyerAddress: {
        name: receipt.name ?? null,
        line1: receipt.first_line ?? null,
        line2: receipt.second_line ?? null,
        city: receipt.city ?? null,
        state: receipt.state ?? null,
        zip: receipt.zip ?? null,
        country: receipt.country_iso ?? "US",
      },
      trackingNumber: shipment?.tracking_code ?? null,
      carrier: shipment?.carrier_name ?? null,
      status,
      source: "etsy-poll",
      cascade: true,
    };
  });
}

/** Etsy transaction → product + variant. One listing can hold every variant, so its SKU decides. */
function matchEtsyTransaction(listingMap, productById, t) {
  const match = t.listing_id != null ? listingMap.get(String(t.listing_id)) : null;
  if (!match || match.variantSku) return match ?? null;
  const variants = productById.get(match.productId)?.variants;
  const v = t.sku && Array.isArray(variants) ? variants.find((x) => x?.sku === t.sku) : null;
  return v ? { productId: match.productId, variantSku: v.sku } : match;
}

// ── eBay per-order lookups (best-effort — a failure never fails the sale) ───

async function ebayFetchTracking(uid, orderId, request = ebayRequest) {
  try {
    const res = await request(
      uid, "GET",
      `/sell/fulfillment/v1/order/${encodeURIComponent(orderId)}/shipping_fulfillment`,
      null, { marketplaceId: "EBAY_US" },
    );
    const f = (res?.fulfillments ?? []).at(-1);
    if (!f) return null;
    return { trackingNumber: f.shipmentTrackingNumber ?? null, carrier: f.shippingCarrierCode ?? null };
  } catch (e) {
    console.warn(`[syncSales] tracking lookup failed order=${orderId}: ${e.message}`);
    return null;
  }
}

/**
 * Sum one order's eBay Finances transactions into a take-home + label cost.
 * Pure/pageable so it can be unit-tested without the HTTP layer.
 *
 * Fixed 2026-09-11 (docs/specs/2026-09-11-stage-board-and-revenue-accounting.md
 * §4) — the original version only ever looked at the first `SALE` row it found
 * (via an early `break`) and floored a negative net to `null`. That silently
 * discarded `REFUND` rows a return posts to this same order, even though
 * eBay's Finances API — the same data source eBay's own payout page reads —
 * carries them. Now: every non-SHIPPING_LABEL row tied to the order is summed
 * into `takeHome` (SALE, REFUND, and any other adjustment/credit type eBay
 * ties to the order — deliberately not an allowlist, since eBay's own set of
 * transactionTypes isn't fully enumerated here), and a negative sum is
 * returned as-is: a return can leave the seller genuinely out of pocket
 * (unrefunded original shipping/fees, a return-shipping charge), and that's a
 * real loss to show, not a signal to discard.
 */
function summarizeEbayTransactions(transactions, orderId) {
  let takeHome = null; // null = "no relevant transaction seen yet", not zero
  let labelCost = 0;
  for (const tx of transactions ?? []) {
    if (tx.orderId !== orderId) continue;
    if (tx.transactionType === "SHIPPING_LABEL") {
      labelCost += num(tx.amount?.value);
    } else {
      takeHome = (takeHome ?? 0) + num(tx.amount?.value);
    }
  }
  return { takeHome, labelCost };
}

/**
 * eBay Finances transactions for one order. SALE/REFUND amounts are already
 * net of eBay fees; SHIPPING_LABEL rows are costs, tracked separately and
 * deducted. apiz.* host.
 */
async function ebayFetchFinance(uid, orderId, request = ebayRequest) {
  try {
    let takeHome = null;
    let labelCost = 0;
    for (let offset = 0, page = 0; page < 5; page++, offset += 20) {
      const res = await request(
        uid, "GET",
        `/sell/finances/v1/transaction?limit=20&offset=${offset}`,
        null, { host: "apiz", marketplaceId: "EBAY_US" },
      );
      const summary = summarizeEbayTransactions(res?.transactions, orderId);
      if (summary.takeHome != null) takeHome = (takeHome ?? 0) + summary.takeHome;
      labelCost += summary.labelCost;
      // No early exit on finding a SALE row — a REFUND for the same order can
      // land on a later page (or a later poll, once more transactions exist).
      if ((res?.transactions ?? []).length < 20) break;
    }
    if (takeHome == null) return null;
    const net = Math.round((takeHome - labelCost) * 100) / 100;
    return {
      takeHome: net,
      labelCost: labelCost > 0 ? Math.round(labelCost * 100) / 100 : null,
      fees: null, // SALE amount is already net of fees; eBay doesn't itemize here
    };
  } catch (e) {
    console.warn(`[syncSales] finance lookup failed order=${orderId}: ${e.message}`);
    return null;
  }
}

/** The marketplace's own order id for a sale, and the sale's part of that order. */
const orderRefOf = (sale) => ({
  orderId: sale.platformOrder?.orderId ?? sale.platformOrderId,
  share: sale.platformOrder?.share ?? 1,
});

/**
 * Re-fetch + persist a sale's take-home from the platform API — the same work
 * `getOrderTakeHome` does, factored out so `sales.js`'s `updateSaleStatusCore`
 * can trigger it automatically when a sale moves into `cancelled`/`returned`
 * (docs/specs/2026-09-11-stage-board-and-revenue-accounting.md §4, "Re-poll
 * on status change") instead of waiting on a manual refresh action. Mercari/
 * manual sales have no take-home API — no-op for those, matching
 * `getOrderTakeHome`'s own `failed-precondition` boundary. Best-effort: never
 * throws, returns null on any failure or when there's nothing new to fetch.
 */
async function refetchTakeHomeForSale(db, uid, saleRef, sale) {
  try {
    if (!sale.platformOrderId) return null;
    const { orderId, share } = orderRefOf(sale);
    let result = null;
    if (sale.platform === "ebay") {
      const f = await ebayFetchFinance(uid, orderId);
      if (f) result = { takeHome: cents(f.takeHome * share), shippingLabelCost: f.labelCost == null ? null : cents(f.labelCost * share) };
    } else if (sale.platform === "etsy") {
      const takeHome = await etsyReceiptTakeHome(await getActiveEtsyToken(uid), orderId);
      if (takeHome != null) result = { takeHome: cents(takeHome * share) };
    } else {
      return null;
    }
    if (result && result.takeHome != null) {
      await saleRef.set({
        takeHome: result.takeHome,
        ...(result.shippingLabelCost != null ? { shippingLabelCost: result.shippingLabelCost } : {}),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    }
    return result;
  } catch (e) {
    console.warn(`[refetchTakeHomeForSale] failed sale=${saleRef.id}: ${e.message}`);
    return null;
  }
}

// ── platform sync passes ──────────────────────────────────────────────────

const EBAY_PAGE = 50;
const ETSY_PAGE = 100;
const MAX_PAGES = 20;

async function syncEbay(db, uid, productDocs, productById, sinceMs, { request = ebayRequest } = {}) {
  const integ = (await db.doc(`users/${uid}/integrations/ebay`).get()).data();
  if (!integ?.isConnected) return { imported: 0, skipped: 0, saleIds: [] };
  if (!hasOrderReadScopes(integ)) {
    throw new Error("Reconnect eBay in Settings to import eBay sales. This connection is older than the order permissions (added 2026-09-09).");
  }

  const skuMap = buildEbaySkuMap(productDocs);
  const from = new Date(sinceMs).toISOString();
  const to = new Date().toISOString();
  const ordersRead = [];
  for (let page = 0; page < MAX_PAGES; page++) {
    const res = await request(
      uid, "GET",
      `/sell/fulfillment/v1/order?filter=lastmodifieddate:[${from}..${to}]&limit=${EBAY_PAGE}&offset=${page * EBAY_PAGE}`,
      null, { marketplaceId: "EBAY_US" },
    );
    ordersRead.push(...(res?.orders ?? []));
    if ((res?.orders ?? []).length < EBAY_PAGE) break;
  }

  let imported = 0;
  let skipped = 0;
  const saleIds = [];

  for (const order of ordersRead) {
    // A refunded order is no longer PAID; it still has to reach the sale it cancels.
    const cancelled = order.cancelStatus?.cancelState === "CANCELED";
    if (order.orderPaymentStatus !== "PAID" && !cancelled) continue;
    const lines = (order.lineItems ?? []).map((li) => ({ li, match: skuMap.get(li.sku ?? "") }));
    const ids = saleIdsForLines(order.orderId,
      lines.map(({ li, match }, i) => ({ lineId: li.lineItemId ?? i + 1, ...match })),
      lines.length > 1 ? await findSale(db, uid, "ebay", order.orderId) : null);
    const matches = [];
    const mayCreate = mayCreateSale(cancelled ? "cancelled" : "pending", Date.parse(order.creationDate) || null);
    for (const [i, line] of lines.entries()) {
      if (!line.match) continue;
      if (mayCreate || await findSale(db, uid, "ebay", ids[i])) matches.push({ ...line, platformOrderId: ids[i] });
    }
    if (lines.some((l) => l.match) && !matches.length) { skipped++; continue; }
    if (!matches.length) {
      // Not silent: the scheduled poll's window moves on, so an order skipped here
      // is only picked up again by a push or the 30-day button.
      console.warn(`[syncSales] ebay order ${order.orderId} uid=${uid}: no product for SKU ${(order.lineItems ?? []).map((li) => li.sku || "(none)").join(", ")}`);
      skipped++;
      continue;
    }

    const [tracking, finance] = await Promise.all([
      ebayFetchTracking(uid, order.orderId, request),
      ebayFetchFinance(uid, order.orderId, request),
    ]);

    for (const { li, match, platformOrderId } of matches) {
      const fields = ebayOrderToSaleFields(order, li, match, { tracking, finance, platformOrderId });
      try {
        const { saleId, created } = await recordSaleCore(
          db, uid, fields, productById.get(match.productId) ?? null,
        );
        saleIds.push(saleId);
        created ? imported++ : skipped++;
      } catch (e) {
        // One order that cannot be recorded must not abort the rest of the poll.
        console.error(`[syncSales] ebay order ${order.orderId} uid=${uid}: ${e.message}`);
        skipped++;
      }
    }
  }

  await db.doc(`users/${uid}/integrations/ebay`).set(
    { lastSalesPollAt: admin.firestore.FieldValue.serverTimestamp() }, { merge: true },
  );
  return { imported, skipped, saleIds };
}

async function syncEtsy(db, uid, productDocs, productById, sinceMs, { getToken = getActiveEtsyToken, fetchImpl = fetch } = {}) {
  const integ = (await db.doc(`users/${uid}/integrations/etsy`).get()).data();
  if (!integ?.isConnected) return { imported: 0, skipped: 0, saleIds: [] };
  // getActiveEtsyToken refreshes the token (added with the Etsy CRUD port) and
  // recovers a missing shopId; throws failed-precondition -> caught as an error.
  const { accessToken, shopId, clientId } = await getToken(uid);
  const etsyAuth = { accessToken, shopId, clientId };

  const listingMap = buildEtsyListingMap(productDocs);
  const since = Math.floor(sinceMs / 1000);
  const receipts = [];
  for (let page = 0; page < MAX_PAGES; page++) {
    const res = await fetchImpl(
      `https://openapi.etsy.com/v3/application/shops/${shopId}/receipts?was_paid=true&min_last_modified=${since}&limit=${ETSY_PAGE}&offset=${page * ETSY_PAGE}`,
      { headers: { "x-api-key": clientId, Authorization: `Bearer ${accessToken}` } },
    );
    if (!res.ok) throw new Error(`Etsy receipts ${res.status}`);
    const rows = (await res.json()).results ?? [];
    receipts.push(...rows);
    if (rows.length < ETSY_PAGE) break;
  }

  let imported = 0;
  let skipped = 0;
  const saleIds = [];

  for (const receipt of receipts) {
    const takeHome = await etsyReceiptTakeHome(etsyAuth, receipt.receipt_id, fetchImpl).catch(() => null);
    const legacy = (receipt.transactions ?? []).length > 1 ? await findSale(db, uid, "etsy", String(receipt.receipt_id)) : null;
    for (const fields of etsyReceiptToSales(receipt, (t) => matchEtsyTransaction(listingMap, productById, t), takeHome, legacy)) {
      try {
        if (!mayCreateSale(fields.status, fields.soldAt) && !(await findSale(db, uid, "etsy", fields.platformOrderId))) { skipped++; continue; }
        const { saleId, created } = await recordSaleCore(
          db, uid, fields, fields.productId ? productById.get(fields.productId) ?? null : null,
        );
        saleIds.push(saleId);
        created ? imported++ : skipped++;
      } catch (e) {
        console.error(`[syncSales] etsy receipt ${receipt.receipt_id} uid=${uid}: ${e.message}`);
        skipped++;
      }
    }
  }

  await db.doc(`users/${uid}/integrations/etsy`).set(
    { lastSalesPollAt: admin.firestore.FieldValue.serverTimestamp() }, { merge: true },
  );
  return { imported, skipped, saleIds };
}

/**
 * Sum a shop's /payments rows for one receipt. Pure so it's unit-testable.
 * Fixed 2026-09-11 alongside the eBay fix (same spec, §4): a refund posts its
 * own payment row here with a negative `amount_net`, and the old floor
 * (`net > 0 ? net : null`) discarded that, same bug as eBay's. `null` now
 * means "no payment rows at all" (nothing posted yet), never "the sum was
 * negative or zero."
 */
function sumEtsyPayments(results) {
  if (!results || results.length === 0) return null;
  let net = 0;
  for (const p of results) {
    if (p.amount_net) net += p.amount_net.amount / (p.amount_net.divisor || 100);
  }
  return Math.round(net * 100) / 100;
}

async function etsyReceiptTakeHome({ shopId, accessToken, clientId }, receiptId, fetchImpl = fetch) {
  const res = await fetchImpl(
    `https://openapi.etsy.com/v3/application/shops/${shopId}/payments?receipt_id=${encodeURIComponent(receiptId)}`,
    { headers: { "x-api-key": clientId, Authorization: `Bearer ${accessToken}` } },
  );
  if (!res.ok) return null;
  return sumEtsyPayments((await res.json()).results);
}

// ── callables ─────────────────────────────────────────────────────────────

/**
 * One user's poll, shared by the `syncSales` callable and the scheduled run.
 * `sinceFor(platform)` returns the lookback start for that platform, so the
 * scheduled run can poll only what's new while the button keeps its 30 days.
 * Platforms fail independently; a failure lands in `errors`, never throws.
 */
async function syncSalesForUser(db, uid, { only = null, sinceFor, tiktokSync = null }) {
  const productsSnap = await db.collection("products").where("userId", "==", uid).get();
  const productById = new Map(productsSnap.docs.map((d) => [d.id, d.data()]));

  const errors = [];
  const saleIds = [];
  let imported = 0;
  let skipped = 0;

  for (const [platform, fn] of [["ebay", syncEbay], ["etsy", syncEtsy]]) {
    if (only && only !== platform) continue;
    try {
      const r = await fn(db, uid, productsSnap.docs, productById, await sinceFor(platform));
      imported += r.imported;
      skipped += r.skipped;
      saleIds.push(...r.saleIds);
    } catch (e) {
      console.error(`[syncSales] ${platform} uid=${uid}: ${e.message}`);
      errors.push({ platform, message: e.message });
    }
  }
  // TikTok rides along only on the ↻ button (web + iOS): the scheduled run
  // leaves it to syncTiktokOrdersScheduled (every 15 min), which owns the
  // poll window. A disconnected TikTok returns zeros, so this costs one read.
  if (tiktokSync && (!only || only === "tiktok")) {
    try {
      const r = await tiktokSync(db, uid);
      imported += r.imported;
      skipped += r.skipped;
      saleIds.push(...r.saleIds);
    } catch (e) {
      console.error(`[syncSales] tiktok uid=${uid}: ${e.message}`);
      errors.push({ platform: "tiktok", message: e.message });
    }
  }
  return { imported, skipped, saleIds, errors };
}

/** Re-read this far before the last poll: orders land late, and recordSaleCore
 *  dedupes, so overlap only costs a few already-known rows. */
const SCHEDULED_OVERLAP_MS = 60 * 60 * 1000;

/**
 * Lookback start for a scheduled poll: just before the last successful poll,
 * or the full default window for a platform that has never been polled.
 * `lastPoll` is a Firestore Timestamp, a Date, epoch ms, or absent.
 */
function scheduledSince(lastPoll, now = Date.now()) {
  const ms = typeof lastPoll?.toMillis === "function" ? lastPoll.toMillis()
    : lastPoll instanceof Date ? lastPoll.getTime()
    : typeof lastPoll === "number" ? lastPoll : null;
  if (!ms) return now - DEFAULT_LOOKBACK_MS;
  return Math.max(now - DEFAULT_LOOKBACK_MS, ms - SCHEDULED_OVERLAP_MS);
}

/** uids that have a connected eBay and/or Etsy integration doc. */
function uidsWithSalesIntegration(integrationDocs) {
  const uids = new Set();
  for (const d of integrationDocs) {
    if ((d.id === "ebay" || d.id === "etsy") && d.data()?.isConnected) {
      const uid = d.ref?.parent?.parent?.id;
      if (uid) uids.add(uid);
    }
  }
  return [...uids];
}

exports.syncSales = onCall(
  { secrets: EBAY_SECRETS, timeoutSeconds: 120, memory: "512MiB" },
  validated("syncSales", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();

    const sinceMs = data.since != null
      ? (typeof data.since === "number" ? data.since : Date.parse(data.since))
      : Date.now() - DEFAULT_LOOKBACK_MS;

    // Lazy: tiktok_orders requires sales.js too; keep module load order flat.
    const tiktokSync = (d, u) => require("./tiktok_orders")._internal.syncTiktokOrdersForUser(d, u);
    return syncSalesForUser(db, uid, { only: data.platform ?? null, sinceFor: () => sinceMs, tiktokSync });
  }),
);

/**
 * Background sales import (2026-10-24 decision: eBay + Etsy sales become a
 * scheduled poll, the manual button stays). Mirrors `syncTiktokOrdersScheduled`.
 * Each user is polled since their own last poll per platform; one user's
 * failure never stops the rest.
 */
exports.syncSalesScheduled = onSchedule(
  { schedule: "every 30 minutes", secrets: EBAY_SECRETS, timeoutSeconds: 540, memory: "512MiB" },
  async () => {
    const db = admin.firestore();
    const snaps = await db.collectionGroup("integrations").where("isConnected", "==", true).get();
    const uids = uidsWithSalesIntegration(snaps.docs);
    const BATCH = 5;
    for (let i = 0; i < uids.length; i += BATCH) {
      await Promise.allSettled(uids.slice(i, i + BATCH).map(async (uid) => {
        const sinceFor = async (platform) => {
          const snap = await db.doc(`users/${uid}/integrations/${platform}`).get();
          return scheduledSince(snap.data()?.lastSalesPollAt);
        };
        const r = await syncSalesForUser(db, uid, { sinceFor });
        if (r.imported || r.errors.length) {
          console.log(`[syncSalesScheduled] uid=${uid} imported=${r.imported} skipped=${r.skipped} errors=${r.errors.length}`);
        }
      }));
    }
  },
);

exports.getOrderTakeHome = onCall(
  { secrets: EBAY_SECRETS },
  validated("getOrderTakeHome", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();

    // Resolve platform + orderId either from a recorded sale or directly.
    let platform, platformOrderId, saleRef = null, share = 1;
    if (data.saleId) {
      const saleSnap = await db.collection("sales").doc(data.saleId).get();
      if (!saleSnap.exists) throw new HttpsError("not-found", "Sale not found.");
      const sale = saleSnap.data();
      if (sale.userId !== uid) throw new HttpsError("permission-denied", "Not your sale.");
      if (!sale.platformOrderId) {
        throw new HttpsError("failed-precondition", "This sale has no platform order id.");
      }
      platform = sale.platform;
      ({ orderId: platformOrderId, share } = orderRefOf(sale));
      saleRef = saleSnap.ref;
    } else {
      platform = data.platform;
      platformOrderId = data.platformOrderId;
    }

    let out = { takeHome: null, fees: null, shippingLabelCost: null, provisional: true };
    if (platform === "ebay") {
      const f = await ebayFetchFinance(uid, platformOrderId);
      if (f) out = { takeHome: cents(f.takeHome * share), fees: f.fees, shippingLabelCost: f.labelCost == null ? null : cents(f.labelCost * share), provisional: false };
    } else if (platform === "etsy") {
      const whole = await etsyReceiptTakeHome(await getActiveEtsyToken(uid), platformOrderId);
      const takeHome = whole == null ? null : cents(whole * share);
      out = { takeHome, fees: null, shippingLabelCost: null, provisional: takeHome == null };
    } else {
      throw new HttpsError("failed-precondition", `Take-home is not available for ${platform}.`);
    }

    if (saleRef && out.takeHome != null) {
      await saleRef.set({
        takeHome: out.takeHome,
        ...(out.shippingLabelCost != null ? { shippingLabelCost: out.shippingLabelCost } : {}),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
    }
    return out;
  }),
);

exports._internal = {
  buildEbaySkuMap, buildEtsyListingMap, ebayOrderToSaleFields,
  etsyReceiptToSales, matchEtsyTransaction, saleIdsForLines, mayCreateSale, syncEbay, syncEtsy,
  resolveEbayStatus, ebayBuyerAddress,
  summarizeEbayTransactions, sumEtsyPayments, refetchTakeHomeForSale,
  scheduledSince, uidsWithSalesIntegration, syncSalesForUser,
};
