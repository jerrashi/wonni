/**
 * client_product_id.js — where a new import's products/{id} doc goes.
 *
 * Phone vs PC drafts (2026-11-25) are told apart by id: iOS UUIDs = made on the
 * phone, Firestore auto-ids = made on the PC (web lib/draftOrigin.js, iOS
 * PCDrafts.swift). The importers (weverseImportProduct, weverseBulkImportProducts,
 * aliexpressImportProduct) used to always pick an auto-id, so a link pasted into the
 * iOS "Drafts from a List" would have landed as a PC draft. iOS now passes its own
 * UUID as `productId`; the import is written there and stamped `madeOn: "phone"`.
 * Anything else (no id, not a UUID, id already taken) gets an auto-id, as before.
 *
 * "Taken" also covers listings/{id}: a posted product and its Wonni listing share one
 * id, and productUpdate / postToWonni key the listing off the product id. A product
 * made at the id of someone else's listing would point at their listing (2026-12-11,
 * security review), so that id is refused too. The caller's own listing is fine.
 */

"use strict";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** @returns {Promise<{ ref, madeOn: "phone" | null }>} */
async function newProductRef(db, clientProductId, uid) {
  const products = db.collection("products");
  if (typeof clientProductId === "string" && UUID_RE.test(clientProductId)) {
    const ref = products.doc(clientProductId);
    const [snap, listing] = await Promise.all([
      ref.get(),
      db.collection("listings").doc(clientProductId).get(),
    ]);
    const listingIsOthers = listing.exists && listing.data().userId !== uid;
    if (!snap.exists && !listingIsOthers) return { ref, madeOn: "phone" };
  }
  return { ref: products.doc(), madeOn: null };
}

/** Fields to add to the new doc (buildNewProductDoc's allowlist has no `madeOn`). */
const madeOnFields = (madeOn) => (madeOn ? { madeOn } : {});

module.exports = { newProductRef, madeOnFields, _internal: { UUID_RE } };
