/**
 * facebook_state.js — `facebookListingState {productId, action, facebookId?}`.
 *
 * Facebook Marketplace has no API: the app's poster watches the page and reports the
 * post here (2026-12-11, moving listings/{id} writes to the server). Same shape as
 * mercariListingState: products/{id} says "active", the app's listings/{id} "posted".
 *   posted  the post went through (facebookId when the page showed one)
 *   unlink  the seller removed it from Post to
 */

"use strict";

const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { validated } = require("./contracts");

function withKey(map, key, value) {
  const out = { ...(map && typeof map === "object" ? map : {}) };
  if (value === undefined) delete out[key];
  else out[key] = value;
  return out;
}

async function facebookStateCore({ db, uid, productId, action, facebookId }) {
  const productRef = db.collection("products").doc(productId);
  const listingRef = db.collection("listings").doc(productId);
  return db.runTransaction(async (tx) => {
    const [pSnap, lSnap] = [await tx.get(productRef), await tx.get(listingRef)];
    const product = pSnap.exists ? pSnap.data() : null;
    if (product && product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");
    const listing = lSnap.exists && lSnap.data().userId === uid ? lSnap.data() : null;
    if (!product && !listing) throw new HttpsError("not-found", "Product not found.");

    const now = admin.firestore.FieldValue.serverTimestamp();
    for (const [ref, doc, word] of [[productRef, product, "active"], [listingRef, listing, "posted"]]) {
      if (!doc) continue;
      const on = action === "posted";
      const patch = { crossPostStatus: withKey(doc.crossPostStatus, "facebook", on ? word : undefined), updatedAt: now };
      // An id only when the page showed one; a post without one keeps an older id out.
      patch.crossPostListingIds = withKey(doc.crossPostListingIds, "facebook", on && facebookId ? facebookId : undefined);
      tx.update(ref, patch);
    }
    return { productId, status: action === "posted" ? "posted" : null };
  });
}

exports.facebookListingState = onCall(
  { timeoutSeconds: 30 },
  validated("facebookListingState", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    return facebookStateCore({ db: admin.firestore(), uid, ...data });
  }),
);

exports._internal = { facebookStateCore };
