/**
 * product_update.js — `productUpdate {productId, fields}`.
 *
 * The one way either app saves a product edit (2026-12-06, user: "edits, once
 * saved, should just sync with connected marketplaces instantly"). Replaces the
 * web's direct updateDoc + ebayUpdateListing, the Sync / "Update eBay" dialog,
 * and iOS's copy-then-ebayUpdateListing (`ProductRepository.pushListingEdits`).
 *
 *   1. Refuse fields only the server writes (marketplace ids / statuses) and dotted
 *      paths (a `variants.0.x` path turns the array into a map).
 *   2. Keep each variant's marketplace pointers (ebayOfferId, tiktokSkuId, …) when
 *      the app sends a variant without them — iOS used to drop them on every edit.
 *   3. Check every photo URL in our bucket exists. A missing one (an upload that
 *      never finished) still saves, but nothing is pushed: eBay would list the
 *      product with no photos.
 *   4. Write the fields, then push to every live marketplace when a field a
 *      marketplace shows changed. Each outcome lands in `platformSync.<platform>`
 *      on the doc and in the response.
 */

"use strict";

const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { validated } = require("./contracts");
const { livePlatforms } = require("./cascade_delete")._internal;
const { listingMirrorPatch } = require("./listing_shape");
const { armedState, mercariPriceItems, stored: storedOrDelete } = require("./auto_lower")._internal;

const BUCKET = "wonni-app.firebasestorage.app";

/** Top-level fields the server owns. Marketplace handlers write these. `isDraft`
 *  (2026-12-10, user): a draft and a live listing are the same products/{id} doc and
 *  both save through here; only publishing turns a draft into a listing. */
const SERVER_OWNED = new Set([
  "userId", "createdAt", "updatedAt", "importedAt", "platformSync", "isDraft",
  "autoLowerState", "mercariPrice",
  "crossPostStatus", "crossPostListingIds", "crossPostErrors",
  "ebayOfferId", "ebayListingId", "ebayListingUrl", "ebayInventoryItemGroupKey", "ebayStatus",
  "ebayEndedWhenSoldOut", "ebayListingGroups",
  "etsyListingId", "etsyStatus", "etsyListingUrl",
  "tiktokProductId", "tiktokStatus", "tiktokSkuId",
]);

/** Variant keys a marketplace handler owns: kept from the stored variant. */
const isVariantPointer = (key) => /^(ebay|etsy|tiktok)[A-Z]/.test(key);

/** Fields a marketplace shows. Only these trigger a push. */
const MARKETPLACE_FIELDS = new Set([
  "title", "description", "listingPrice", "quantity", "condition", "brand", "category", "tags",
  "images", "listingImages", "imageAssets", "options", "variants", "hasVariants",
  "quantityVariesByVariant", "priceVariesByVariant", "variationPrices", "priceVariesBySubVariation",
  "quantityVariesBySubVariation", "photosVaryByVariation", "photosVaryBySubVariation",
  "weightLbs", "weightOz", "lengthIn", "widthIn", "heightIn", "handlingTimeDays", "buyerPaysShipping",
  "ebayCategoryId", "ebayConditionId", "itemSpecifics", "geminiItemSpecifics", "shortTitle",
  "grader", "grade", "gradeCertNumber",
]);

function refusedFields(fields) {
  return Object.keys(fields).filter((k) => k.includes(".") || SERVER_OWNED.has(k));
}

/** Incoming variants keep the stored marketplace pointers they don't carry. */
function mergeVariantPointers(incoming, stored) {
  const byId = new Map((Array.isArray(stored) ? stored : []).map((v) => [v?.id, v]));
  return incoming.map((v) => {
    const old = byId.get(v.id);
    if (!old) return v;
    const kept = {};
    for (const [k, val] of Object.entries(old)) {
      if (isVariantPointer(k) && !(k in v)) kept[k] = val;
    }
    return { ...v, ...kept };
  });
}

/** Storage object path for a URL in our bucket, or null for anything else. */
function objectPathFor(url) {
  if (typeof url !== "string") return null;
  const plain = `https://storage.googleapis.com/${BUCKET}/`;
  if (url.startsWith(plain)) return decodeURIComponent(url.slice(plain.length).split("?")[0]);
  const api = `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/`;
  if (url.startsWith(api)) return decodeURIComponent(url.slice(api.length).split("?")[0]);
  return null;
}

/** Every photo field in the patch, deduped. */
function photoUrls(fields) {
  const urls = [
    ...(fields.images ?? []),
    ...(fields.listingImages ?? []),
    ...(fields.imageAssets ?? []).map((a) => a?.url),
  ];
  return [...new Set(urls.filter(Boolean))];
}

const same = (a, b) => JSON.stringify(a ?? null) === JSON.stringify(b ?? null);

async function productUpdateCore({ db, uid, productId, fields, deps }) {
  const refused = refusedFields(fields);
  if (refused.length) {
    throw new HttpsError("invalid-argument", `These fields can't be edited directly: ${refused.join(", ")}.`);
  }

  const ref = db.collection("products").doc(productId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Product not found.");
  const stored = snap.data();
  if (stored.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

  const patch = { ...fields };
  if (Array.isArray(patch.variants)) patch.variants = mergeVariantPointers(patch.variants, stored.variants);

  const changed = Object.keys(patch).filter((k) => !same(patch[k], stored[k]));
  const warnings = [];

  // Photos: only ones in our bucket can be checked; external URLs are taken as is.
  const paths = photoUrls(patch).map(objectPathFor).filter(Boolean);
  const exists = await Promise.all(paths.map((p) => deps.photoExists(p).catch(() => false)));
  const missing = paths.filter((_, i) => !exists[i]).length;
  if (missing) {
    warnings.push(`${missing} photo${missing === 1 ? " isn't" : "s aren't"} uploaded. Add ${missing === 1 ? "it" : "them"} again, then save.`);
  }

  const product = { ...stored, ...patch };
  if (changed.length) await ref.update({ ...patch, ...autoLowerPatch(product, changed), updatedAt: deps.now() });

  const needsPush = changed.some((k) => MARKETPLACE_FIELDS.has(k));
  const { platforms } = await pushSavedProduct({ db, uid, ref, productId, product, keys: Object.keys(patch), needsPush, missing, deps });
  return { productId, changed, platforms, warnings };
}

const PRICE_FIELDS = new Set(["listingPrice", "variationPrices", "variants", "priceVariesByVariant", "priceVariesBySubVariation"]);

/** What a save does to the auto-lower clock (auto_lower.js), and to Mercari prices still
 *  waiting for the app: those must follow the price just saved, not the older drop. */
function autoLowerPatch(product, changed) {
  const out = {};
  const state = armedState(product, Date.now());
  if (state !== undefined) out.autoLowerState = storedOrDelete(state);
  if (product.mercariPrice && changed.some((k) => PRICE_FIELDS.has(k))) {
    const items = mercariPriceItems(product);
    out.mercariPrice = storedOrDelete(items.length ? { pending: true, items } : null);
  }
  return out;
}

/**
 * After products/{id} is written: the app's listings/{id} copy, then every live
 * marketplace, then `platformSync` and listings that turned out to be gone. Shared by
 * productUpdate and the hourly price drops. `keys` = the product fields that were sent.
 */
async function pushSavedProduct({ db, uid, ref, productId, product, keys, needsPush = true, missing = 0, deps }) {
  const now = deps.now();

  // The app's copy of a posted item (listings/{id}, Home / Search / Profile read it).
  // Written here, before the marketplace pushes, so it is current as soon as the save
  // is; the app stopped writing it on Save (One Edit screen step 3, 2026-12-10).
  // Every key the save SENT is copied, not only the ones that differ from the product:
  // the two docs can already disagree (old app saves wrote only the listing).
  // A failure here never fails the save: products/{id} is the record.
  {
    try {
      const listingRef = db.collection("listings").doc(productId);
      const listingSnap = await listingRef.get();
      // Only the caller's own listing: product ids can be chosen by the client, so a
      // product could share its id with someone else's listing.
      if (listingSnap.exists && listingSnap.data().userId === uid) {
        const mirror = listingMirrorPatch(keys, product, listingSnap.data());
        if (Object.keys(mirror).length) await listingRef.update({ ...mirror, updatedAt: now });
      }
    } catch (err) {
      console.error(`[productUpdate] listings/${productId} not updated: ${err.message}`);
    }
  }
  const { api, manual } = livePlatforms(product);
  const platforms = {};
  if (needsPush) {
    if (missing) {
      for (const p of api) platforms[p] = { state: "skipped", message: "Not updated: photos are missing." };
    } else {
      const results = await Promise.allSettled(api.map((p) => deps.updaters[p](productId)));
      results.forEach((r, i) => {
        if (r.status === "fulfilled") platforms[api[i]] = { state: "updated", message: null };
        else {
          const message = r.reason?.message ?? String(r.reason);
          console.error(`[productUpdate] ${api[i]} failed for ${productId}: ${message}`);
          platforms[api[i]] = { state: "failed", message };
        }
      });
    }
    for (const p of manual) platforms[p] = { state: "needsClient", message: "Update it on Mercari." };
  }

  // Remember the last outcome per marketplace so both apps can show it later.
  if (Object.keys(platforms).length) {
    const platformSync = { ...(product.platformSync ?? {}) };
    for (const [p, o] of Object.entries(platforms)) platformSync[p] = { ...o, at: now };
    await ref.update({ platformSync });
  }

  // A marketplace that no longer has the listing (ended or deleted outside Wonni): mark
  // it "deleted" so both apps stop showing it as live and the Post to row offers a
  // re-post. The app used to write this on listings/{id} after Save; it is server-owned now.
  const gone = Object.entries(platforms)
    .filter(([, o]) => o.state === "failed" && /not found/i.test(o.message ?? ""))
    .map(([p]) => p);
  if (gone.length) await markListingsGone(db, uid, ref, productId, gone, now);

  return { platforms };
}

/** crossPostStatus.<p> = "deleted" on products/{id} and the caller's listings/{id}.
 *  Whole maps, read fresh (the handlers may have written them during the push). */
async function markListingsGone(db, uid, ref, productId, gone, now) {
  try {
    const mark = (map) => ({ ...(map ?? {}), ...Object.fromEntries(gone.map((p) => [p, "deleted"])) });
    const fresh = (await ref.get()).data() ?? {};
    await ref.update({ crossPostStatus: mark(fresh.crossPostStatus) });
    const listingRef = db.collection("listings").doc(productId);
    const listing = await listingRef.get();
    if (listing.exists && listing.data().userId === uid) {
      await listingRef.update({ crossPostStatus: mark(listing.data().crossPostStatus), updatedAt: now });
    }
  } catch (err) {
    console.error(`[productUpdate] couldn't mark ${gone.join(", ")} gone on ${productId}: ${err.message}`);
  }
}

// Required lazily: these modules register their own onCall functions at load.
function realDeps(uid) {
  const run = (fn) => (productId) => fn.run({ auth: { uid }, data: { productId } });
  const bucket = admin.storage().bucket(BUCKET);
  return {
    now: () => admin.firestore.FieldValue.serverTimestamp(),
    photoExists: async (path) => (await bucket.file(path).exists())[0],
    updaters: {
      ebay: run(require("./ebay_listing").ebayUpdateListing),
      etsy: run(require("./etsy_listing").etsyUpdateListing),
      tiktok: run(require("./tiktok_listing").tiktokUpdateListing),
    },
  };
}

const { EBAY_CLIENT_ID, EBAY_CLIENT_SECRET } = require("./ebay_auth");
const { TT_APP_KEY, TT_APP_SECRET } = require("./tiktok_auth");

exports.productUpdate = onCall(
  // The marketplace handlers run in THIS process, so bind the secrets they read
  // (Etsy reads Secret Manager directly and needs none).
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, TT_APP_KEY, TT_APP_SECRET], timeoutSeconds: 300, memory: "512MiB" },
  validated("productUpdate", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    return productUpdateCore({
      db: admin.firestore(), uid, productId: data.productId, fields: data.fields, deps: realDeps(uid),
    });
  }),
);

exports._internal = { productUpdateCore, pushSavedProduct, mergeVariantPointers, objectPathFor, refusedFields, realDeps, MARKETPLACE_FIELDS };
