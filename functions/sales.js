/**
 * sales.js — the sale-recording + quantity-cascade domain.
 *
 * Consolidated from the nested tree's `sale_sync.js` / `mercari_sale.js`,
 * rebased onto the canonical **web** model:
 *   - listing record   : `products/{productId}` (top-level collection)
 *   - stock            : `product.quantity` (no-variant) OR
 *                        `product.variants[i].quantity` (variant products)
 *   - cross-post state  : `product.crossPostStatus.<platform> === "active"`
 *   - eBay offer ptrs   : `product.ebayOfferId` (single) /
 *                         `product.ebayInventoryItemGroupKey` +
 *                         `product.variants[i].ebayOfferId` (multi)
 *   - sale record       : `sales/{saleId}`, shape = contracts/sales.js SaleDoc
 *
 * `recordSale` is the ONE write path (replaces web LogSaleModal's bare addDoc
 * and iOS SaleRepository.addSale). It writes the sale and fires the cascade in
 * the same invocation, so there's no client round-trip and no double-decrement.
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { isSharedPool } = require("./quantity_model");
const { isVariationPool, siblingIndexes, platformView, inEditorOrder } = require("./variation_model");
const { chunk } = require("./ebay_bulk");
const { buildEtsyInventoryPayload, priceAmount } = require("./etsy_inventory");
const admin = require("firebase-admin");
const { validated } = require("./contracts");
const { ebayRequest, EBAY_CLIENT_ID, EBAY_CLIENT_SECRET } = require("./ebay_auth");
const { getValidEtsyToken, getEtsyClientId } = require("./etsy_auth");
const { variantSkuFor } = require("./ebay_listing");
const { loadSaleStages } = require("./sale_stages");
const { createWeverseOrderTaskIfNeeded } = require("./weverse_order_tasks");
const { TT_APP_KEY, TT_APP_SECRET } = require("./tiktok_auth");

// Every secret the sale cascade can need. The name predates TikTok; every
// function that cascades binds this list (sales, sale_poller, mercari_sales,
// cross_post), so the TikTok stock push works wherever a sale is recorded.
const EBAY_SECRETS = [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, TT_APP_KEY, TT_APP_SECRET];

// ── quantity model ─────────────────────────────────────────────────────────

/** Resolve the stock bucket a sale hits. Returns { scope, qty, variantIndex }. */
function resolveStock(product, variantSku) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  const isVariantProduct = product.hasVariants === true || variants.length > 0;

  // `quantityVariesByVariant === false`: the product has variation
  // dimensions (Size/Color/...) but tracks ONE shared stock number, not a
  // count per variant — e.g. "2 shirts, buyer picks 1 of 5 designs" means a
  // sale of ANY design should drain the shared pool of 2, not just that
  // design's own bucket. Every sale — regardless of which variant sold —
  // hits the product-level `quantity` field, same as a no-variant product.
  if (isVariantProduct && isSharedPool(product)) {
    const q = Number(product.quantity);
    return { scope: "product", qty: Number.isFinite(q) ? q : 1, variantIndex: -1 };
  }

  if (isVariantProduct) {
    if (!variantSku) return { scope: "variant", qty: null, variantIndex: -1 };
    const variantIndex = variants.findIndex((v) => v && v.sku === variantSku);
    if (variantIndex === -1) return { scope: "variant", qty: null, variantIndex: -1 };
    const q = Number(variants[variantIndex].quantity);
    return { scope: "variant", qty: Number.isFinite(q) ? q : 0, variantIndex };
  }

  const q = Number(product.quantity);
  return { scope: "product", qty: Number.isFinite(q) ? q : 1, variantIndex: -1 };
}

/**
 * The iOS app lists stock from `listings/{id}` (its Sold Out section queries
 * `status == "sold"`), while every stock change lands on `products/{id}`. This
 * is the patch that keeps the listing in step. Null when there is no listing to
 * touch. Drafts keep their status: only active <-> sold moves.
 */
function listingStockPatch(listing, uid, remaining) {
  if (!listing || listing.userId !== uid) return null;
  const { FieldValue } = admin.firestore;
  const patch = { quantity: remaining, updatedAt: FieldValue.serverTimestamp() };
  if (remaining <= 0 && listing.status === "active") {
    patch.status = "sold";
    patch.soldAt = FieldValue.serverTimestamp();
  } else if (remaining > 0 && listing.status === "sold") {
    patch.status = "active";
    patch.soldAt = FieldValue.delete();
  }
  return patch;
}

const MERCARI_FLAGS = ["pendingMercariDeactivation", "pendingMercariRelist"];

/**
 * The listing-level Mercari reminders, copied onto the app's listings/{id} (its
 * "Action needed" list reads them there). Only the caller's own listing; a missing
 * listing is fine. `patch` holds the flags as set on products/{id} (true or delete()).
 */
async function mirrorMercariFlagsToListing(db, uid, productId, patch) {
  const flags = {};
  for (const k of MERCARI_FLAGS) if (k in patch) flags[k] = patch[k];
  if (!Object.keys(flags).length) return;
  try {
    const ref = db.collection("listings").doc(productId);
    const snap = await ref.get();
    if (snap.exists && snap.data().userId === uid) await ref.update(flags);
  } catch (err) {
    console.error(`[sales] listings/${productId} Mercari reminder not copied: ${err.message}`);
  }
}

/**
 * Apply a signed delta to the right stock bucket, read-modify-write the whole
 * `variants` array (NEVER a dotted `variants.0.x` path — that clobbers the
 * array into a map). Runs in a transaction. Returns
 * { previousQuantity, newQuantity, soldOut, variantSku }.
 */
async function applyQuantityDelta(db, productId, uid, variantSku, delta, { force, zeroAll } = {}) {
  const ref = db.collection("products").doc(productId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");
    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    // Read before any write: Firestore transactions require it.
    const listingRef = db.collection("listings").doc(productId);
    const listingSnap = await tx.get(listingRef);
    const mirrorToListing = (remaining) => {
      const patch = listingStockPatch(listingSnap.exists ? listingSnap.data() : null, uid, remaining);
      if (patch) tx.update(listingRef, patch);
    };

    const variants = Array.isArray(product.variants) ? product.variants : [];
    const isVariantProduct = product.hasVariants === true || variants.length > 0;
    const update = { updatedAt: admin.firestore.FieldValue.serverTimestamp() };

    // zeroAll: force every active variant (or the product) to 0. Used by
    // markSoldOutAndCascade, which is unambiguous even without a variant sku.
    if (zeroAll) {
      // What the stock was, remembered so a restock starts from it (2026-11-27:
      // the app's restock sheet started at 1, and a sold-out → restock left a
      // 15-unit product at 1, sold out again by the next two sales).
      const before = isVariantProduct && !isSharedPool(product)
        ? variants.filter((v) => v && v.active !== false).reduce((n, v) => n + Math.max(0, Number(v.quantity) || 0), 0)
        : Math.max(0, Number(product.quantity) || 0);
      if (before > 0) update.quantityBeforeSoldOut = before;
      // Shared pool: the master `product.quantity` is the field every read
      // path (resolveStock, postMultiVariant) treats as authoritative, so it
      // must go to 0 even though the product also has a `variants` array.
      if (isVariantProduct && isSharedPool(product)) {
        update.quantity = 0;
      } else if (isVariantProduct) {
        update.variants = variants.map((v) => (v.active !== false ? { ...v, quantity: 0 } : v));
      } else {
        update.quantity = 0;
      }
      update.saleStatus = "sold";
      tx.update(ref, update);
      const patch = listingStockPatch(listingSnap.exists ? listingSnap.data() : null, uid, 0);
      if (patch) tx.update(listingRef, before > 0 ? { ...patch, quantityBeforeSoldOut: before } : patch);
      return { previousQuantity: before, newQuantity: 0, soldOut: true, variantSku, product: { ...product, ...update } };
    }

    const { scope, qty, variantIndex } = resolveStock(product, variantSku);
    if (qty === null) {
      // Variant product but no / unknown variant sku — caller must disambiguate.
      return { previousQuantity: null, newQuantity: null, soldOut: false, variantSku, product, skipped: "no-variant-match" };
    }

    const previousQuantity = qty;
    const newQuantity = force != null ? Math.max(0, force) : Math.max(0, qty + delta);
    const soldOut = newQuantity <= 0;
    let remaining = newQuantity;

    if (scope === "variant") {
      // One stock number per variation (quantityVariesBySubVariation === false):
      // every size under the sold one carries the same number.
      const moving = new Set(isVariationPool(product) ? siblingIndexes(product, variantIndex) : [variantIndex]);
      const nextVariants = variants.map((v, i) =>
        moving.has(i) ? { ...v, quantity: newQuantity } : v
      );
      update.variants = nextVariants;
      // Product goes sold-out only when every active variant is at 0.
      const anyLeft = nextVariants.some((v) => v.active !== false && Number(v.quantity) > 0);
      if (!anyLeft) update.saleStatus = "sold";
      else if (product.saleStatus === "sold") update.saleStatus = "active";
      remaining = nextVariants
        .filter((v) => v.active !== false)
        .reduce((sum, v) => sum + Math.max(0, Number(v.quantity) || 0), 0);
    } else {
      update.quantity = newQuantity;
      update.saleStatus = soldOut ? "sold" : "active";
    }

    tx.update(ref, update);
    mirrorToListing(remaining);
    return { previousQuantity, newQuantity, soldOut, variantSku, product: { ...product, ...update } };
  });
}

// ── per-platform quantity push ─────────────────────────────────────────────

/** eBay refused because the listing has already ended (sold, ended by hand, or
 *  closed by eBay at quantity 0). Seen live 2026-11-17/18 on mark-sold-out:
 *  errorId 25002 "You are not allowed to revise an ended item". */
class EbayListingEndedError extends Error {}

/** eBay transport; tests swap it via _internal.setEbayRequest. */
let ebayCall = ebayRequest;

function isEndedItemError(e) {
  return Number(e?.errorId) === 25002 && /ended item/i.test(String(e?.message || ""));
}

/**
 * `bulk_update_price_quantity`, with its per-item results checked. eBay answers a
 * bulk call 200 (or 207 / 400) with `responses[i].statusCode` + `errors` per item,
 * so an HTTP success alone said nothing: a failed item used to count as "updated".
 * Throws EbayListingEndedError when every failing item is an ended listing.
 */
async function ebayBulkQuantity(uid, requests) {
  for (const batch of chunk(requests)) {
    let body;
    try {
      body = await ebayCall(uid, "POST", "/sell/inventory/v1/bulk_update_price_quantity", { requests: batch });
    } catch (e) {
      if (!Array.isArray(e?.body?.responses)) throw e;
      body = e.body;
    }
    const failed = (body?.responses || []).filter((r) => Number(r?.statusCode) >= 400);
    if (!failed.length) continue;
    const errors = failed.flatMap((r) => (Array.isArray(r.errors) ? r.errors : []));
    if (errors.length && errors.every(isEndedItemError)) {
      throw new EbayListingEndedError(errors[0].message);
    }
    throw new Error(errors[0]?.message || `eBay refused ${failed.length} quantity update(s)`);
  }
}

async function pushEbayQuantity(uid, product, productId, variantSku, newQty) {
  const qty = Math.max(0, newQty);
  const variants = Array.isArray(product.variants) ? product.variants : [];

  // Every variant's eBay offer gets the new number when
  //  - the stock is one shared pool (`quantityVariesByVariant === false`): every
  //    offer represents the SAME pool, otherwise a sold-out pool would still show
  //    other variants in stock on eBay; or
  //  - no variant was named on a variant product: only mark-sold-out does that
  //    (zeroAll), and it used to fall through to a productId SKU lookup that does
  //    not exist for a multi-variant listing, so eBay was silently skipped.
  if (variants.length && (isSharedPool(product) || variantSku == null)) {
    const requests = variants
      .filter((v) => v.ebayOfferId)
      .map((v) => ({ sku: v.ebayVariantSku, offers: [{ offerId: v.ebayOfferId, availableQuantity: qty }] }));
    if (!requests.length) return "skipped";
    await ebayBulkQuantity(uid, requests);
    return "updated";
  }

  // One stock number per variation: every size under the sold one gets it.
  if (variants.length && variantSku != null && isVariationPool(product)) {
    const idx = variants.findIndex((x) => x && x.sku === variantSku);
    const requests = (idx === -1 ? [] : siblingIndexes(product, idx))
      .map((i) => variants[i])
      .filter((v) => v.ebayOfferId)
      .map((v) => ({ sku: v.ebayVariantSku, offers: [{ offerId: v.ebayOfferId, availableQuantity: qty }] }));
    if (!requests.length) return "skipped";
    await ebayBulkQuantity(uid, requests);
    return "updated";
  }

  // Resolve the eBay SKU + offer pointer for the bucket that sold.
  // Single-variant: SKU = productId, offer ptr = product.ebayOfferId.
  // Multi-variant:  SKU + offer ptr live on the matching variant.
  let ebaySku = productId;
  let offerId = product.ebayOfferId || null;

  if (variantSku && variants.length) {
    const idx = variants.findIndex((x) => x && x.sku === variantSku);
    if (idx !== -1) {
      const v = variants[idx];
      ebaySku = v.ebayVariantSku || variantSkuFor(productId, v, idx);
      offerId = v.ebayOfferId || offerId;
    }
  }

  if (offerId) {
    await ebayBulkQuantity(uid, [{ sku: ebaySku, offers: [{ offerId, availableQuantity: qty }] }]);
    return "updated";
  }

  // No stored offer pointer — fall back to the inventory-item availability PUT.
  const item = await ebayCall(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(ebaySku)}`).catch(() => null);
  if (!item) return "skipped";
  item.availability = { ...(item.availability || {}), shipToLocationAvailability: { quantity: qty } };
  await ebayCall(uid, "PUT", `/sell/inventory/v1/inventory_item/${encodeURIComponent(ebaySku)}`, item);
  return "updated";
}

/**
 * The eBay listing is gone: clear the live-listing fields the way ebayDeleteListing
 * does and KEEP the offer pointers (`ebayOfferId`, group key, variant offer ids), so
 * a re-post re-publishes the same offer. Dotted map paths via update() — a merge
 * set() can't delete one key of a map.
 */
async function clearEndedEbayListing(db, productId, { endedWhenSoldOut = false } = {}) {
  const del = admin.firestore.FieldValue.delete();
  await db.collection("products").doc(productId).update({
    "crossPostStatus.ebay": del,
    "crossPostListingIds.ebay": del,
    "crossPostUrls.ebay": del,
    ebayListingId: del,
    ebayListingUrl: del,
    // Ended because the product sold out: restockCore re-posts it (same offers).
    ...(endedWhenSoldOut ? { ebayEndedWhenSoldOut: true } : {}),
  });
}

/**
 * What "sold out" does on eBay, account-wide (Settings, web + iOS):
 *   "zero" (default) — quantity 0. The listing stays up as out of stock only when the
 *                      seller's eBay "out-of-stock option" is on; otherwise eBay ends it.
 *   "end"            — Wonni ends (withdraws) the listing. Restock re-posts it.
 * users/{uid}/sellingSettings/default.ebaySoldOutAction
 */
async function ebaySoldOutAction(db, uid) {
  const snap = await db.collection("users").doc(uid).collection("sellingSettings").doc("default").get().catch(() => null);
  return snap?.exists && snap.data()?.ebaySoldOutAction === "end" ? "end" : "zero";
}

/** eBay withdraw; tests swap it via _internal.setEbayEnd. */
let ebayEnd = (uid, product, productId) =>
  require("./ebay_listing")._internal.withdrawEbayListing(uid, product, productId, ebayCall);
/** eBay re-post after a restock; tests swap it via _internal.setEbayRepost. */
let ebayRepost = (uid, productId) => require("./ebay_listing")._internal.ebayCreateListingCore(uid, productId);

async function pushEtsyQuantity(uid, product, newQty) {
  const etsyListingId = product.etsyListingId || product.crossPostListingIds?.etsy;
  if (!etsyListingId) return "skipped";
  const [token, clientId] = await Promise.all([
    getValidEtsyToken(uid).catch(() => null),
    getEtsyClientId().catch(() => null),
  ]);
  if (!token || !clientId) return "skipped";

  // An Etsy variation listing: Etsy only honors a top-level quantity PATCH on a
  // listing with no variations, so the whole inventory is rebuilt from the doc —
  // for a shared pool every offering gets the new number; otherwise each
  // variant's own (already updated) quantity, which for one stock number per
  // variation moves every size under the sold one.
  if (Array.isArray(product.variants) && product.variants.length > 1) {
    const price = priceAmount(product.listingPrice ?? 0);
    const qty = isSharedPool(product) ? Math.max(0, newQty) : null;
    const view = platformView(product);
    // A big product is several Etsy listings (`etsyListings`), each holding the
    // variants whose `etsyGroupKey` matches; push the new pool to every one.
    const listings = Array.isArray(product.etsyListings) && product.etsyListings.length
      ? product.etsyListings
      : [{ groupKey: null, listingId: etsyListingId }];
    let allOk = true;
    for (const [li, g] of listings.entries()) {
      const mine = view.variants.filter((v) => v.active !== false
        && (listings.length === 1 || (v.etsyGroupKey || listings[0].groupKey) === g.groupKey));
      if (!mine.length) continue;
      const body = buildEtsyInventoryPayload(inEditorOrder(product, mine), price, null, { sharedQuantity: qty });
      const res = await fetch(`https://openapi.etsy.com/v3/application/listings/${g.listingId}/inventory`, {
        method: "PUT",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", "x-api-key": clientId },
        body: JSON.stringify(body),
      });
      if (!res.ok) allOk = false;
    }
    return allOk ? "updated" : "failed";
  }

  const res = await fetch(`https://openapi.etsy.com/v3/application/listings/${etsyListingId}`, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      "x-api-key": clientId,
    },
    body: JSON.stringify(newQty <= 0 ? { state: "inactive" } : { quantity: Math.max(1, newQty) }),
  });
  return res.ok ? "updated" : "failed";
}

/** Does this product / variant have a Mercari listing to act on? */
function productHasMercari(p) {
  return p?.crossPostStatus?.mercari === "active" || !!p?.crossPostListingIds?.mercari || !!p?.mercariListingId;
}
function variantHasMercari(v) {
  return !!(v?.crossPostListingIds?.mercari || v?.mercariListingId);
}

/**
 * Mercari has no API and — because a Mercari listing maps to exactly one item,
 * one size — a variant product has ONE Mercari listing PER VARIATION. So the
 * `pendingMercari*` flags the client-side headless flow reads must live on the
 * affected `variants[i]`, not just the product.
 *
 * Rules (confirmed 2026-09-09, see BACKEND.md § Quantity model):
 *   - a variant hitting 0            → pendingMercariDeactivation on that variant
 *   - a sale ON Mercari, qty still >0 → pendingMercariRelist    on that variant
 *   - GUI mark-out-of-stock (soldOut, no variantSku) → deactivate EVERY variant
 *     listing + the product-level listing
 *
 * Mutates `productUpdate` in place. Returns the `platforms.mercari` outcome.
 */
function applyMercariFlags(product, productUpdate, { variantSku, soldOut, soldOnPlatform }) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  const isVariantProduct = product.hasVariants === true || variants.length > 0;
  // Shared pool: every variant IS the same stock, so every Mercari-listed
  // variant needs the same flag as the one that sold, not just its own SKU.
  const sharedPool = isVariantProduct && isSharedPool(product);
  // One stock number per variation: the sizes under the sold one share it.
  const soldIdx = variantSku == null ? -1 : variants.findIndex((v) => v && v.sku === variantSku);
  const poolSiblings = isVariantProduct && !sharedPool && isVariationPool(product) && soldIdx !== -1
    ? new Set(siblingIndexes(product, soldIdx)) : null;

  const flagName = (qtyZero) =>
    qtyZero ? "pendingMercariDeactivation"
      : soldOnPlatform === "mercari" ? "pendingMercariRelist"
        : null;

  if (!isVariantProduct) {
    if (!productHasMercari(product)) return "skipped";
    const flag = flagName(soldOut);
    if (!flag) return "skipped";
    productUpdate[flag] = true;
    return "pending-manual";
  }

  let touched = false;
  const nextVariants = variants.map((v, i) => {
    if (!variantHasMercari(v)) return v;
    const affected = sharedPool || variantSku == null ? true : poolSiblings ? poolSiblings.has(i) : v.sku === variantSku;
    if (!affected) return v;
    const qtyZero = sharedPool || poolSiblings ? soldOut : (variantSku == null ? true : Number(v.quantity) <= 0);
    const flag = flagName(qtyZero);
    if (!flag) return v;
    touched = true;
    return { ...v, [flag]: true };
  });
  if (touched) productUpdate.variants = nextVariants;

  // Whole product out of stock and there's also a product-level Mercari listing.
  if (soldOut && productHasMercari(product)) {
    productUpdate.pendingMercariDeactivation = true;
    touched = true;
  }
  return touched ? "pending-manual" : "skipped";
}

/**
 * Propagate a post-sale quantity to every OTHER connected platform, plus set
 * the Mercari manual-action flags. Best-effort: a platform failure is recorded,
 * never thrown — the sale is already persisted.
 */
async function cascade(db, uid, product, productId, { variantSku, newQuantity, soldOut, soldOnPlatform, skipPlatforms = [] }) {
  const platforms = {};
  /** Why a platform "failed", for the client's progress list. */
  const errors = {};
  const productUpdate = {};
  // Platforms the seller chose to leave alone (mark-sold-out sheet: already
  // marked sold out there by hand).
  const skip = new Set(skipPlatforms);

  // API platforms (eBay/Etsy/TikTok): push the new quantity — UNLESS the sale
  // came from that platform, which already decremented itself. Shared pool with
  // variants is the exception: the platform only decremented the variant that
  // sold, and every other variant must drop to the new shared number too
  // (2026-11-27: an eBay sale of one size left the other sizes at the old count).
  // Same for one stock number per variation: the other sizes under it must move.
  const sharedVariants = (isSharedPool(product) || isVariationPool(product))
    && Array.isArray(product.variants) && product.variants.length > 1;
  // The whole product is out (not just one size): the eBay sold-out setting applies.
  const wholeProductOut = soldOut === true && product.saleStatus === "sold";
  for (const p of ["ebay", "etsy", "tiktok"]) {
    if (skip.has(p) || product.crossPostStatus?.[p] !== "active") { platforms[p] = "skipped"; continue; }
    if (p === "ebay" && wholeProductOut && (await ebaySoldOutAction(db, uid)) === "end") {
      // Before the sold-on-eBay skip: the last unit selling on eBay ends it too.
      try {
        await ebayEnd(uid, product, productId);
        await clearEndedEbayListing(db, productId, { endedWhenSoldOut: true });
        platforms.ebay = "ended";
      } catch (e) {
        console.error(`[cascade] ending eBay listing failed for ${productId}:`, e.message);
        platforms.ebay = "failed";
        errors.ebay = String(e.message || "Failed").slice(0, 300);
      }
      continue;
    }
    if (p === soldOnPlatform && !sharedVariants) { platforms[p] = "skipped"; continue; }
    try {
      if (p === "ebay") {
        platforms.ebay = await pushEbayQuantity(uid, product, productId, variantSku, newQuantity ?? 0);
      } else if (p === "etsy") {
        platforms.etsy = await pushEtsyQuantity(uid, product, newQuantity ?? 0);
      } else {
        platforms.tiktok = await require("./tiktok_listing").pushTiktokQuantity(uid, product, {
          variantSku, newQuantity: newQuantity ?? 0,
        });
      }
    } catch (e) {
      if (p === "ebay" && e instanceof EbayListingEndedError) {
        // eBay's 25002 "ended item" error on a quantity push isn't proof the
        // listing is actually gone (2026-12-23: a user-reported item was still
        // live and purchasable on eBay after Wonni cleared its pointers on the
        // strength of this error alone). withdrawEbayListing already verifies
        // with findPublishedEbayOffers before declaring a withdraw done — do
        // the same here instead of trusting eBay's error message blindly.
        let stillLive = true;
        try {
          stillLive = (await require("./ebay_listing")._internal.findPublishedEbayOffers(uid, product, productId, ebayCall)).length > 0;
        } catch (verifyErr) {
          console.error(`[cascade] could not verify ebay listing state for ${productId}:`, verifyErr.message);
        }
        if (stillLive) {
          console.error(`[cascade] ebay reported 25002 "ended" for ${productId} but the listing is still published — not clearing pointers: ${e.message}`);
          platforms.ebay = "failed";
          errors.ebay = "eBay says this listing already ended, but it's still live — check it on eBay directly.";
          continue;
        }
        console.warn(`[cascade] ebay listing already ended for ${productId}: ${e.message}`);
        platforms.ebay = "ended";
        await clearEndedEbayListing(db, productId, { endedWhenSoldOut: wholeProductOut }).catch((err) =>
          console.error(`[cascade] clearing ended eBay listing failed for ${productId}:`, err.message));
        continue;
      }
      console.error(`[cascade] ${p} failed for ${productId}:`, e.message);
      platforms[p] = "failed";
      errors[p] = String(e.message || "Failed").slice(0, 300);
    }
  }

  // Mercari has no API — resolved by a client-side headless flow. Set the
  // per-variation / per-product flags it reads.
  platforms.mercari = skip.has("mercari")
    ? "skipped"
    : applyMercariFlags(product, productUpdate, { variantSku, soldOut, soldOnPlatform });

  if (Object.keys(productUpdate).length) {
    productUpdate.updatedAt = admin.firestore.FieldValue.serverTimestamp();
    await db.collection("products").doc(productId).set(productUpdate, { merge: true });
    // Before 2026-12-11 only products/{id} got the reminder, so the app (which reads
    // listings/{id}) never showed it for an item without sizes.
    await mirrorMercariFlagsToListing(db, uid, productId, productUpdate);
  }

  return {
    productId,
    previousQuantity: null,
    newQuantity: newQuantity ?? null,
    soldOut,
    platforms,
    errors,
  };
}

// ── recordSale ─────────────────────────────────────────────────────────────

function toTimestamp(input) {
  if (input == null) return admin.firestore.Timestamp.now();
  if (typeof input === "number") return admin.firestore.Timestamp.fromMillis(input);
  return admin.firestore.Timestamp.fromDate(new Date(input));
}

// Sale lifecycle. `pending → shipped → delivered → complete` is forward-only;
// `cancelled` / `returned` are terminal and can override any non-terminal state.
const SALE_STATUS_ORDER = ["pending", "shipped", "delivered", "complete"];
const SALE_STATUS_TERMINAL = ["cancelled", "returned"];

function isSaleStatus(s) {
  return SALE_STATUS_ORDER.includes(s) || SALE_STATUS_TERMINAL.includes(s);
}

/**
 * On a re-record (poller / repeat scrape re-seeing the same order), may the
 * stored status move to `next`? Forward-only; terminal states win over
 * non-terminal; never un-terminalize here.
 */
function shouldAdvanceStatus(current, next) {
  if (!isSaleStatus(next) || next === current) return false;
  if (SALE_STATUS_TERMINAL.includes(current)) return false;
  if (SALE_STATUS_TERMINAL.includes(next)) return true;
  const ci = SALE_STATUS_ORDER.indexOf(current);
  const ni = SALE_STATUS_ORDER.indexOf(next);
  return ci === -1 || ni > ci;
}

/**
 * Dedupe id for an imported sale. Historic ids are global (`<platform>_<order>`),
 * so another account's sale can already hold that key. Use the plain id when it
 * is free or already ours (keeps every existing sale and its dedupe), otherwise
 * a uid-prefixed id. Never throws and never reveals that another account holds
 * the id, so an id can neither be probed nor squatted to block someone's sync.
 */
async function resolveSaleId(db, uid, platform, platformOrderId) {
  const plain = `${platform}_${platformOrderId}`;
  const snap = await db.collection("sales").doc(plain).get();
  if (!snap.exists || snap.data()?.userId === uid) return plain;
  return `${uid}_${plain}`;
}

/**
 * Core sale-write + cascade. Shared by `recordSale` (one sale) and
 * `recordMercariSalesBatch` (many). `fields` uses the canonical SaleDoc names.
 * `product` is the already-fetched + ownership-checked product doc (or null).
 * Returns { saleId, created, cascade }.
 */
async function recordSaleCore(db, uid, fields, product) {
  const {
    platform, productId = null, variantSku = null, soldPrice,
    shippingRevenue = null, shippingLabelCost = null, takeHome = null,
    quantity = 1, soldAt = null, platformOrderId = null, platformItemId = null,
    buyerName = null, buyerAddress = null, trackingNumber = null, carrier = null,
    listingTitle = null, thumbnailUrl = null, notes = null, externalUrl = null,
    cascade: doCascade = true, source = null, status: statusIn = null,
  } = fields;

  const variant = product && variantSku && Array.isArray(product.variants)
    ? product.variants.find((v) => v && v.sku === variantSku)
    : null;

  // Dedupe key: platform + order id when present (auto-imported sales).
  const saleId = platformOrderId
    ? await resolveSaleId(db, uid, platform, platformOrderId)
    : db.collection("sales").doc().id;
  const saleRef = db.collection("sales").doc(saleId);
  const existing = await saleRef.get();
  // Backstop after resolveSaleId: never merge into a doc another account owns.
  // resolveSaleId makes this unreachable for ordinary ids; it can only fire when
  // someone pre-created a doc at another user's uid-prefixed id (firestore.rules
  // let a client create any sales/{id} with its own userId). Generic message on
  // purpose: it must not say whose doc it is.
  if (existing.exists && existing.data()?.userId !== uid) {
    throw new HttpsError("aborted", "Could not record this sale. Try again, or contact support if it keeps happening.");
  }

  const now = admin.firestore.FieldValue.serverTimestamp();

  // Snapshot fields — copied from the product at sale time so the row survives
  // the product being edited/deleted. On a re-record they are BACKFILLED only
  // (filled if still absent), never refreshed or nulled.
  const snapshotFields = {
    variantOptionValues: variant?.optionValues ?? null,
    listingTitle: product?.title ?? listingTitle ?? null,
    thumbnailUrl: thumbnailUrl ?? ((Array.isArray(product?.images) && product.images[0]) || null),
    productTags: Array.isArray(product?.tags) ? product.tags : null,
    platformItemId,
  };
  // Mutable fields — a later pass (poller re-seeing the order) may have better
  // data. On a re-record these OVERWRITE, but only when this pass carries a
  // value; a blank pass never nulls stored data.
  const mutableFields = {
    priceSoldFor: soldPrice,
    shippingRevenue,
    shippingLabelCost,
    takeHome,
    buyerName,
    buyerAddress,
    trackingNumber,
    carrier,
    notes,
    externalUrl,
  };

  if (!existing.exists) {
    await saleRef.set({
      userId: uid,
      productId,
      variantSku,
      coverPhotoPath: null,
      platform,
      platformOrderId,
      quantity,
      ...snapshotFields,
      ...mutableFields,
      soldAt: toTimestamp(soldAt),
      createdAt: now,
      updatedAt: now,
      status: isSaleStatus(statusIn) ? statusIn : "pending",
      source: source ?? (platform === "manual" ? "manual" : "cross-post-drift"),
    }, { merge: true });
  } else {
    // Re-record: merge-ADD only. Never touch userId/productId/platform/
    // platformOrderId (identity), createdAt/source (provenance), or quantity.
    const cur = existing.data();
    const patch = { updatedAt: now };
    for (const [k, v] of Object.entries(snapshotFields)) {
      if (v != null && cur[k] == null) patch[k] = v;
    }
    for (const [k, v] of Object.entries(mutableFields)) {
      if (v != null) patch[k] = v;
    }
    if (soldAt != null) patch.soldAt = toTimestamp(soldAt);
    if (shouldAdvanceStatus(cur.status, statusIn)) patch.status = statusIn;
    // A soft-deleted sale that reappeared through sync is un-deleted (unless
    // this pass is telling us it's cancelled/returned).
    if (cur.isDeleted === true && !SALE_STATUS_TERMINAL.includes(statusIn)) {
      patch.isDeleted = admin.firestore.FieldValue.delete();
      patch.deletedAt = admin.firestore.FieldValue.delete();
    }
    await saleRef.set(patch, { merge: true });
  }

  let cascadeResult = null;
  if (doCascade && productId && product && !existing.exists) {
    const applied = await applyQuantityDelta(db, productId, uid, variantSku, -(quantity || 1));
    if (applied.skipped) {
      cascadeResult = { productId, previousQuantity: null, newQuantity: null, soldOut: false, platforms: {} };
    } else {
      cascadeResult = await cascade(db, uid, applied.product, productId, {
        variantSku, newQuantity: applied.newQuantity, soldOut: applied.soldOut, soldOnPlatform: platform,
      });
      cascadeResult.previousQuantity = applied.previousQuantity;
    }
  }

  // Weverse re-order task: this product was originally sourced from Weverse,
  // so fulfilling this sale means the user has to go manually re-buy it
  // there (see weverse_order_tasks.js's header — no Weverse ordering API,
  // never automated). Only on the sale's first write (mirrors the cascade's
  // own `!existing.exists` guard above — a re-record shouldn't spawn a
  // second task for the same sale). Best-effort, same as every per-platform
  // push inside `cascade()` above: never blocks or rolls back the sale
  // write that already landed.
  if (productId && product && !existing.exists) {
    try {
      await createWeverseOrderTaskIfNeeded(db, uid, { product, productId, saleId, variantSku });
    } catch (e) {
      console.error(`[recordSaleCore] weverse order task creation failed for sale ${saleId}:`, e.message);
    }
  }

  return { saleId, created: !existing.exists, cascade: cascadeResult };
}

/** Fetch + ownership-check a product; throws permission-denied on mismatch. */
async function loadOwnedProduct(db, uid, productId) {
  if (!productId) return null;
  const snap = await db.collection("products").doc(productId).get();
  if (!snap.exists) return null;
  const product = snap.data();
  if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");
  return product;
}

exports.recordSale = onCall({ secrets: EBAY_SECRETS, timeoutSeconds: 60 }, validated("recordSale", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

  const db = admin.firestore();
  const product = await loadOwnedProduct(db, uid, data.productId);

  return recordSaleCore(db, uid, {
    platform: data.platform,
    productId: data.productId ?? null,
    variantSku: data.variantSku ?? null,
    soldPrice: data.soldPrice,
    shippingRevenue: data.shippingRevenue,
    shippingLabelCost: data.shippingLabelCost,
    takeHome: data.takeHome,
    quantity: data.quantity ?? 1,
    soldAt: data.soldAt ?? null,
    platformOrderId: data.platformOrderId ?? null,
    platformItemId: data.platformItemId ?? null,
    buyerName: data.buyerName,
    buyerAddress: data.buyerAddress,
    trackingNumber: data.trackingNumber,
    carrier: data.carrier,
    listingTitle: data.listingTitle ?? null,
    notes: data.notes ?? null,
    externalUrl: data.externalUrl ?? null,
    cascade: data.cascade,
  }, product);
}));

// ── decrementAndCascade / restockAndCascade / markSoldOutAndCascade ────────
// Drift-correction callables for when a listing is found sold/changed on a
// platform without a `recordSale` having run.

const VARIANT_NEEDS_SKU =
  "This product has variants — the sale must name which variant (variantSku).";

exports.decrementAndCascade = onCall({ secrets: EBAY_SECRETS }, validated("decrementAndCascade", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  const db = admin.firestore();
  const applied = await applyQuantityDelta(db, data.productId, uid, data.variantSku ?? null, -1);
  if (applied.skipped) throw new HttpsError("failed-precondition", VARIANT_NEEDS_SKU);
  const cascadeResult = await cascade(db, uid, applied.product, data.productId, {
    variantSku: data.variantSku ?? null,
    newQuantity: applied.newQuantity,
    soldOut: applied.soldOut,
    soldOnPlatform: data.platform,
  });
  cascadeResult.previousQuantity = applied.previousQuantity;
  return { success: true, cascade: cascadeResult };
}));

exports.restockAndCascade = onCall({ secrets: EBAY_SECRETS }, validated("restockAndCascade", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  await restockCore(admin.firestore(), uid, { productId: data.productId, variantSku: data.variantSku ?? null, quantity: data.quantity });
  return { success: true };
}));

/**
 * Set (`quantity`) or add to (`delta`) a product's stock, push the new number to
 * every live platform, and clear the "needs a manual Mercari action" flags.
 * Shared by restockAndCascade and AliExpress restock orders (purchase_orders.js).
 */
async function restockCore(db, uid, { productId, variantSku = null, quantity, delta }) {
  const applied = delta != null
    ? await applyQuantityDelta(db, productId, uid, variantSku, delta)
    : await applyQuantityDelta(db, productId, uid, variantSku, 0, { force: quantity });
  if (applied.skipped) throw new HttpsError("failed-precondition", VARIANT_NEEDS_SKU);
  const data = { productId };
  await cascade(db, uid, applied.product, data.productId, {
    variantSku,
    newQuantity: applied.newQuantity,
    soldOut: false,
    soldOnPlatform: null,
  });
  // Restock clears the "needs a manual Mercari action" flags — product-level
  // and per-variation (one Mercari listing per variant).
  const del = admin.firestore.FieldValue.delete();
  const clear = { pendingMercariDeactivation: del, pendingMercariRelist: del };
  const vs = Array.isArray(applied.product?.variants) ? applied.product.variants : [];
  if (vs.length) {
    clear.variants = vs.map((v) => {
      if (!v.pendingMercariDeactivation && !v.pendingMercariRelist) return v;
      const { pendingMercariDeactivation, pendingMercariRelist, ...rest } = v;
      return rest;
    });
  }
  // eBay ended when it sold out (the "End listing" setting, or eBay closing it at 0):
  // back in stock re-posts it, reusing the kept offer(s). A failure is recorded on
  // crossPostStatus.ebay by ebayCreateListingCore; the restock itself still stands.
  let ebay = null;
  if (applied.product?.ebayEndedWhenSoldOut && applied.newQuantity > 0) {
    clear.ebayEndedWhenSoldOut = del;
    try {
      await ebayRepost(uid, productId);
      ebay = "relisted";
    } catch (e) {
      console.error(`[restock] eBay re-post failed for ${productId}:`, e.message);
      ebay = "failed";
    }
  }
  await db.collection("products").doc(data.productId).set(clear, { merge: true });
  await mirrorMercariFlagsToListing(db, uid, data.productId, clear);
  return { newQuantity: applied.newQuantity, previousQuantity: applied.previousQuantity, ebay };
}

/**
 * Old app listings (listings/{id}) never had a products/{id} doc, so nothing is posted
 * through Wonni's cascade for them. Marking one sold out is then just the listing's own
 * stock/status; the app handles any Mercari step from the listing's own pointers.
 * Returns null when there is no such listing of the caller's.
 */
async function markLegacyListingSoldOut(db, uid, productId) {
  if (!productId) return null;
  const ref = db.collection("listings").doc(productId);
  const snap = await ref.get();
  if (!snap.exists) return null;
  const listing = snap.data();
  if (listing.userId !== uid) throw new HttpsError("permission-denied", "Not your listing.");
  const previousQuantity = Math.max(0, Number(listing.quantity) || 0);
  const { FieldValue } = admin.firestore;
  const patch = { quantity: 0, updatedAt: FieldValue.serverTimestamp() };
  if (listing.status === "active") {
    patch.status = "sold";
    patch.soldAt = FieldValue.serverTimestamp();
  }
  await ref.update(patch);
  return { success: true, platforms: {}, errors: {}, previousQuantity, legacyListing: true };
}

async function markSoldOutCore(db, uid, productId, skipPlatforms = []) {
  if (productId && !(await db.collection("products").doc(productId).get()).exists) {
    const legacy = await markLegacyListingSoldOut(db, uid, productId);
    if (legacy) return legacy;
  }
  // zeroAll — unambiguous even for a variant product (every active variant → 0).
  const applied = await applyQuantityDelta(db, productId, uid, null, 0, { zeroAll: true });
  const result = await cascade(db, uid, applied.product, productId, {
    variantSku: null,
    newQuantity: 0,
    soldOut: true,
    soldOnPlatform: null,
    skipPlatforms,
  });
  // Per-platform outcome for the app's progress list: "failed" + errors[p] is a
  // real failure; "ended" means the eBay listing was already gone (counts as done).
  return { success: true, platforms: result.platforms, errors: result.errors, previousQuantity: applied.previousQuantity ?? 0 };
}

exports.markSoldOutAndCascade = onCall({ secrets: EBAY_SECRETS }, validated("markSoldOutAndCascade", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return markSoldOutCore(admin.firestore(), uid, data.productId, data.skipPlatforms ?? []);
}));

// ── adjustQuantityAndCascade — bulk edit "Quantity: Remove / Set / Add" ─────
// (2026-11-28, mock https://claude.ai/artifact/8Z2t5BCtMsWaeuMw4iJS9t approved.)
// Shared pool / no variants: the product's one number changes. Quantity varies by
// variant: every active variant gets the same change. Reaching 0 everywhere is Mark
// as out of stock (saves quantityBeforeSoldOut); anything else goes through the
// restock path, which pushes the number to every live platform and, coming back
// from 0, re-lists and clears the Mercari flags.

/** n through the rule; Remove never goes below 0. */
function adjustOne(n, mode, amount) {
  const q = Math.max(0, Number(n) || 0);
  if (mode === "set") return amount;
  if (mode === "add") return q + amount;
  return Math.max(0, q - amount);
}

/** What the change does to one product. Pure. */
function planQuantityAdjustment(product, mode, amount) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  const perVariant = (product.hasVariants === true || variants.length > 0) && !isSharedPool(product);
  if (!perVariant) {
    const before = Math.max(0, Number(product.quantity) || 0);
    const after = adjustOne(before, mode, amount);
    return { perVariant: false, before, after, changes: [] };
  }
  const changes = [];
  let before = 0, after = 0;
  variants.forEach((v, index) => {
    if (!v || v.active === false) return;
    const b = Math.max(0, Number(v.quantity) || 0);
    const a = adjustOne(b, mode, amount);
    before += b; after += a;
    if (a !== b) changes.push({ index, sku: v.sku ?? null, before: b, after: a });
  });
  return { perVariant: true, before, after, changes };
}

/** adjustQuantityCore for an old app listing with no products/{id} doc (see markLegacyListingSoldOut). */
async function adjustLegacyListingQuantity(db, uid, { productId, mode, amount }) {
  const ref = db.collection("listings").doc(productId);
  const snap = await ref.get();
  if (!snap.exists) return null;
  const listing = snap.data();
  if (listing.userId !== uid) throw new HttpsError("permission-denied", "Not your listing.");
  const before = Math.max(0, Number(listing.quantity) || 0);
  const after = adjustOne(before, mode, amount);
  const patch = listingStockPatch(listing, uid, after);
  await ref.update(patch);
  return { success: true, previousQuantity: before, newQuantity: after, outcome: after === before ? "unchanged" : after === 0 ? "sold-out" : before === 0 ? "restocked" : "updated" };
}

async function adjustQuantityCore(db, uid, { productId, mode, amount }) {
  const product = await loadOwnedProduct(db, uid, productId);
  if (!product) {
    const legacy = await adjustLegacyListingQuantity(db, uid, { productId, mode, amount });
    if (legacy) return legacy;
    throw new HttpsError("not-found", "Product not found.");
  }
  const plan = planQuantityAdjustment(product, mode, amount);
  const out = { success: true, previousQuantity: plan.before, newQuantity: plan.after };
  const unchanged = plan.perVariant ? plan.changes.length === 0 : plan.after === plan.before;
  if (unchanged) return { ...out, outcome: "unchanged" };
  if (plan.after === 0) {
    const r = await markSoldOutCore(db, uid, productId);
    return { ...out, outcome: "sold-out", platforms: r.platforms, errors: r.errors };
  }
  if (!plan.perVariant) {
    await restockCore(db, uid, { productId, quantity: plan.after });
  } else {
    if (plan.changes.some((c) => !c.sku)) throw new HttpsError("failed-precondition", VARIANT_NEEDS_SKU);
    for (const c of plan.changes) {
      if (c.after > 0) {
        await restockCore(db, uid, { productId, variantSku: c.sku, quantity: c.after });
      } else {
        // One size runs out while others are left: that size only.
        const applied = await applyQuantityDelta(db, productId, uid, c.sku, 0, { force: 0 });
        await cascade(db, uid, applied.product, productId, {
          variantSku: c.sku, newQuantity: 0, soldOut: true, soldOnPlatform: null,
        });
      }
    }
  }
  return { ...out, outcome: plan.before === 0 ? "restocked" : "updated" };
}

exports.adjustQuantityAndCascade = onCall({ secrets: EBAY_SECRETS }, validated("adjustQuantityAndCascade", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return adjustQuantityCore(admin.firestore(), uid, data);
}));

// Manual Wonni-side quantity edit (not a sale) → push to eBay only. See
// contracts/sales.js's comment on PushEbayQuantityRequestSchema: Etsy/TikTok
// manual-edit wiring isn't built yet, deliberately out of scope here — this
// reuses `pushEbayQuantity`, the same eBay push the sale cascade already
// uses, just triggered from a different (non-sale) event.
exports.pushEbayQuantityUpdate = onCall({ secrets: EBAY_SECRETS }, validated("pushEbayQuantityUpdate", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  const db = admin.firestore();
  const product = await loadOwnedProduct(db, uid, data.productId);
  if (!product) throw new HttpsError("not-found", "Product not found.");
  if (product.crossPostStatus?.ebay !== "active") return { outcome: "skipped" };

  const { qty } = resolveStock(product, data.variantSku ?? null);
  if (qty == null) throw new HttpsError("failed-precondition", VARIANT_NEEDS_SKU);

  const outcome = await pushEbayQuantity(uid, product, data.productId, data.variantSku ?? null, qty);
  return { outcome };
}));

/**
 * The manual stage-board move (kanban drag / spreadsheet dropdown) — the ONE
 * path a user has to move a sale to any bucket, built-in or custom. Poller
 * re-records (recordSaleCore/shouldAdvanceStatus) are unaffected: they only
 * ever write one of the 6 permanent built-in keys directly, which always
 * exist in every user's saleStages (sale_stages.js), so they need no
 * membership check against per-user config.
 */
async function updateSaleStatusCore(db, uid, { saleId, status }, deps = {}) {
  const saleRef = db.collection("sales").doc(saleId);
  const snap = await saleRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "Sale not found.");
  const sale = snap.data();
  if (sale.userId !== uid) throw new HttpsError("permission-denied", "Not your sale.");

  const stages = await loadSaleStages(db, uid);
  if (!stages.some((s) => s.key === status)) {
    throw new HttpsError("invalid-argument", `"${status}" isn't one of your sale stages.`);
  }

  await saleRef.set({
    status,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  // Auto re-poll (docs/specs/2026-09-11-stage-board-and-revenue-accounting.md
  // §4): a move into cancelled/returned may have a different real take-home
  // now (a refund's REFUND transaction — see sale_poller.js's
  // summarizeEbayTransactions/sumEtsyPayments fix) — fetch it so the number
  // updates without the user hunting for a manual refresh. eBay/Etsy only;
  // Mercari/manual have no take-home API. `deps.refetchTakeHome` defaults to
  // sale_poller.js's helper, lazy-required to dodge a circular top-level
  // require (sale_poller.js itself requires ./sales for recordSaleCore);
  // tests inject a fake instead of hitting the network. Best-effort — a
  // failure here never undoes the status move that already landed above.
  if (SALE_STATUS_TERMINAL.includes(status) && (sale.platform === "ebay" || sale.platform === "etsy")) {
    const refetchTakeHome = deps.refetchTakeHome ?? require("./sale_poller")._internal.refetchTakeHomeForSale;
    await refetchTakeHome(db, uid, saleRef, sale).catch((e) => {
      console.warn(`[updateSaleStatusCore] take-home refetch failed sale=${saleId}: ${e.message}`);
    });
  }

  return { success: true };
}

exports.updateSaleStatus = onCall({ secrets: EBAY_SECRETS }, validated("updateSaleStatus", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return updateSaleStatusCore(admin.firestore(), uid, data);
}));

/**
 * Bulk-move every one of this user's sales sitting in `fromKey` to `toKey`.
 * Backs Settings' "delete a custom bucket" flow: a bucket can't be removed
 * out from under sales that still point at it, so the client calls this
 * first, then saves the trimmed `saleStages` list (updateSaleStages).
 *
 * Deliberately NOT the same path as updateSaleStatusCore: this is a bulk
 * relabeling of records after a bucket was deleted, not "this sale's
 * real-world status changed" — so it never triggers the cancelled/returned
 * take-home auto-refetch (moving a sale out of a bucket that's being deleted
 * doesn't mean the order was actually returned or cancelled). `toKey` is
 * still checked against the caller's current saleStages (a safety check
 * against a stale/bogus target) but `fromKey` isn't — by the time this runs
 * it's normal for `fromKey` to already be gone from that list, since the
 * client hasn't saved the trimmed list yet.
 */
async function reassignSaleStageCore(db, uid, { fromKey, toKey }) {
  if (fromKey === toKey) {
    throw new HttpsError("invalid-argument", "fromKey and toKey must be different.");
  }
  const stages = await loadSaleStages(db, uid);
  if (!stages.some((s) => s.key === toKey)) {
    throw new HttpsError("invalid-argument", `"${toKey}" isn't one of your sale stages.`);
  }

  const snap = await db.collection("sales")
    .where("userId", "==", uid)
    .where("status", "==", fromKey)
    .get();

  await Promise.all(snap.docs.map((d) =>
    db.collection("sales").doc(d.id).set(
      { status: toKey, updatedAt: admin.firestore.FieldValue.serverTimestamp() },
      { merge: true },
    )
  ));

  return { success: true, count: snap.docs.length };
}

exports.reassignSaleStage = onCall(validated("reassignSaleStage", async (data, request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
  return reassignSaleStageCore(admin.firestore(), uid, data);
}));

// Internal — reused by mercari_sales.js recordMercariSalesBatch.
exports._internal = {
  resolveSaleId,
  applyQuantityDelta, cascade, resolveStock, toTimestamp, recordSaleCore, restockCore,
  planQuantityAdjustment, adjustQuantityCore, markSoldOutCore,
  loadOwnedProduct, shouldAdvanceStatus, applyMercariFlags, updateSaleStatusCore,
  reassignSaleStageCore, pushEbayQuantity,
  setEbayRequest: (fn) => { ebayCall = fn || ebayRequest; },
  setEbayEnd: (fn) => { ebayEnd = fn || ((uid, product, productId) => require("./ebay_listing")._internal.withdrawEbayListing(uid, product, productId, ebayCall)); },
  setEbayRepost: (fn) => { ebayRepost = fn || ((uid, productId) => require("./ebay_listing")._internal.ebayCreateListingCore(uid, productId)); },
  ebaySoldOutAction,
};
exports.EBAY_SECRETS = EBAY_SECRETS;
