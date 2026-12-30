/**
 * mercari_state.js — `mercariListingState {productId, action, …}`.
 *
 * Mercari has no API: the app's web view posts, edits and deactivates, then reports
 * what happened here. This call writes that Mercari state on BOTH docs, so the app
 * stops writing listings/{id} (step 2 of moving listings/{id} server-only, 2026-12-11):
 *   - products/{id}: crossPostStatus.mercari "active" (the web / extension word),
 *     crossPostListingIds.mercari, crossPostUrls.mercari, the pendingMercari* flags.
 *   - listings/{id} (the app's copy, only when it is the caller's): the same with
 *     "posted", the app's word, plus mercariSmartPricingOn (the "Smart Pricing was
 *     left on" warning under the Mercari row).
 *
 * Actions:
 *   pending          the List button was tapped. Never overwrites a live status.
 *   posted           Mercari gave an item id (mercariId), or the seller pasted one.
 *   unlink           the Mercari pointers go (includeSizes: every size's too).
 *   pendingTimedOut  a "pending" that never became "posted" is dropped.
 *   handled          the "go deactivate / re-list on Mercari" reminders are done.
 *   remind           the seller asks for one of those reminders (flags, e.g. relist).
 *   smartPricing     the edit flow reports whether Smart Pricing stayed on.
 *   priceUpdated     a queued price (auto_lower.js) is now on Mercari (mercariId, price).
 * With variantId, posted / unlink change that size's own listing (whole variants
 * array, never a dotted path) and the listing's marker follows "any size on Mercari".
 *
 * Every map (crossPostStatus, …) is read and written whole inside one transaction:
 * dotted paths are banned here (rules lock-down + the variants-array corruption).
 */

"use strict";

const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { validated } = require("./contracts");

const { mercariPriceWithout } = require("./auto_lower")._internal;

const mercariUrl = (id) => `https://www.mercari.com/us/item/${id}/`;
const LIVE = new Set(["active", "posted"]);

/** `map` without `key`, or with key = value. Never mutates. */
function withKey(map, key, value) {
  const out = { ...(map && typeof map === "object" ? map : {}) };
  if (value === undefined) delete out[key];
  else out[key] = value;
  return out;
}

/** One variant's Mercari keys set (id) or removed (null). Same shape as the app's
 *  PostToPlan.variantsSettingMercari: the variant itself says "posted". */
function variantWithMercari(v, id) {
  const next = { ...v };
  next.crossPostListingIds = withKey(v.crossPostListingIds, "mercari", id ?? undefined);
  next.crossPostStatus = withKey(v.crossPostStatus, "mercari", id ? "posted" : undefined);
  if (id) next.mercariUrl = mercariUrl(id);
  else {
    delete next.mercariUrl;
    delete next.pendingMercariDeactivation;
    delete next.pendingMercariRelist;
  }
  return next;
}

const variantOnMercari = (v) => !!(v?.crossPostListingIds?.mercari || LIVE.has(v?.crossPostStatus?.mercari));

/**
 * The two patches for one action. `product` / `listing` are the stored docs (either
 * may be null). Pure, so the rules are tested without Firestore.
 */
function planMercariState({ product, listing, action, variantId, mercariId, price, smartPricingLeftOn, includeSizes, flags }) {
  const del = admin.firestore.FieldValue.delete();
  const p = {};
  const l = {};
  const status = (doc) => doc?.crossPostStatus?.mercari ?? null;
  const setStatus = (patch, doc, value) => { patch.crossPostStatus = withKey(doc?.crossPostStatus, "mercari", value); };
  const setId = (patch, doc, value) => { patch.crossPostListingIds = withKey(doc?.crossPostListingIds, "mercari", value); };
  const setUrl = (patch, doc, value) => { patch.crossPostUrls = withKey(doc?.crossPostUrls, "mercari", value); };

  // A listing that leaves Mercari here has no price left to update.
  const dropQueuedPrice = (id, at) => {
    const left = id ? mercariPriceWithout(product?.mercariPrice, id, at) : undefined;
    if (left !== undefined) p.mercariPrice = left ?? del;
  };

  if (variantId && (action === "posted" || action === "unlink")) {
    const variants = Array.isArray(product?.variants) ? product.variants : [];
    if (!variants.some((v) => v?.id === variantId)) throw new HttpsError("not-found", "That size isn't on this listing.");
    const next = variants.map((v) => (v?.id === variantId ? variantWithMercari(v, action === "posted" ? mercariId : null) : v));
    p.variants = next;
    if (action === "unlink") dropQueuedPrice(variants.find((v) => v?.id === variantId)?.crossPostListingIds?.mercari);
    // The Profile list shows Mercari for a per-size post through the listing's marker.
    if (listing) setStatus(l, listing, next.some(variantOnMercari) ? "posted" : undefined);
    return { product: p, listing: l, status: next.some(variantOnMercari) ? "posted" : null };
  }

  switch (action) {
    case "pending": {
      // A "posted" that arrived first stays: Mercari's page can confirm before the tap is reported.
      if (product && !LIVE.has(status(product))) setStatus(p, product, "pending");
      if (listing && !LIVE.has(status(listing))) setStatus(l, listing, "pending");
      break;
    }
    case "posted": {
      if (!mercariId) throw new HttpsError("invalid-argument", "posted needs the Mercari item id.");
      for (const [patch, doc, word] of [[p, product, "active"], [l, listing, "posted"]]) {
        if (!doc) continue;
        setStatus(patch, doc, word);
        setId(patch, doc, mercariId);
        setUrl(patch, doc, mercariUrl(mercariId));
      }
      if (listing) l.mercariSmartPricingOn = smartPricingLeftOn ? true : del;
      break;
    }
    case "unlink": {
      for (const [patch, doc] of [[p, product], [l, listing]]) {
        if (!doc) continue;
        setStatus(patch, doc, undefined);
        setId(patch, doc, undefined);
        setUrl(patch, doc, undefined);
        patch.pendingMercariDeactivation = del;
        patch.pendingMercariRelist = del;
      }
      if (listing) l.mercariSmartPricingOn = del;
      if (includeSizes && product?.mercariPrice) p.mercariPrice = del;
      else dropQueuedPrice(product?.crossPostListingIds?.mercari);
      if (includeSizes && Array.isArray(product?.variants) && product.variants.some(variantOnMercari)) {
        p.variants = product.variants.map((v) => (variantOnMercari(v) ? variantWithMercari(v, null) : v));
      }
      break;
    }
    case "pendingTimedOut": {
      if (product && status(product) === "pending") setStatus(p, product, undefined);
      if (listing && status(listing) === "pending") setStatus(l, listing, undefined);
      break;
    }
    case "handled": {
      const which = flags?.length ? flags : ["deactivation", "relist"];
      for (const [patch, doc] of [[p, product], [l, listing]]) {
        if (!doc) continue;
        if (which.includes("deactivation")) patch.pendingMercariDeactivation = del;
        if (which.includes("relist")) patch.pendingMercariRelist = del;
      }
      break;
    }
    case "remind": {
      if (!flags?.length) throw new HttpsError("invalid-argument", "remind needs flags.");
      for (const [patch, doc] of [[p, product], [l, listing]]) {
        if (!doc) continue;
        if (flags.includes("deactivation")) patch.pendingMercariDeactivation = true;
        if (flags.includes("relist")) patch.pendingMercariRelist = true;
      }
      break;
    }
    case "smartPricing": {
      if (listing) l.mercariSmartPricingOn = smartPricingLeftOn ? true : del;
      break;
    }
    case "priceUpdated": {
      if (!mercariId || price == null) throw new HttpsError("invalid-argument", "priceUpdated needs the Mercari item id and price.");
      dropQueuedPrice(mercariId, price);
      break;
    }
    default:
      throw new HttpsError("invalid-argument", `Unknown action ${action}.`);
  }

  const after = (doc, patch) => (patch.crossPostStatus ? patch.crossPostStatus.mercari : doc?.crossPostStatus?.mercari) ?? null;
  const shown = after(listing, l) ?? after(product, p);
  return { product: p, listing: l, status: shown === "active" ? "posted" : shown };
}

async function mercariStateCore({ db, uid, productId, ...request }) {
  const productRef = db.collection("products").doc(productId);
  const listingRef = db.collection("listings").doc(productId);
  return db.runTransaction(async (tx) => {
    const [pSnap, lSnap] = [await tx.get(productRef), await tx.get(listingRef)];
    const product = pSnap.exists ? pSnap.data() : null;
    if (product && product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");
    // Product ids can be client-chosen, so the listing is only written when it is ours.
    const listing = lSnap.exists && lSnap.data().userId === uid ? lSnap.data() : null;
    if (!product && !listing) throw new HttpsError("not-found", "Product not found.");

    const plan = planMercariState({ product, listing, ...request });
    const now = admin.firestore.FieldValue.serverTimestamp();
    if (product && Object.keys(plan.product).length) tx.update(productRef, { ...plan.product, updatedAt: now });
    if (listing && Object.keys(plan.listing).length) tx.update(listingRef, { ...plan.listing, updatedAt: now });
    return { productId, status: plan.status };
  });
}

exports.mercariListingState = onCall(
  { timeoutSeconds: 30 },
  validated("mercariListingState", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const { productId, ...rest } = data;
    return mercariStateCore({ db: admin.firestore(), uid, productId, ...rest });
  }),
);

exports._internal = { planMercariState, mercariStateCore, variantWithMercari };
