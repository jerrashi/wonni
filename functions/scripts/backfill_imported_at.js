#!/usr/bin/env node
/**
 * backfill_imported_at.js — give every product without `importedAt` / `createdAt`
 * a date added (2026-12-06).
 *
 * Web Products sorts newest added first (importedAt → createdAt → updatedAt). ~112
 * products had neither of the first two, so they fell back to updatedAt and jumped
 * to the top on every edit. Source of the date, first hit wins:
 *   1. listings/{id}.createdAt (the app's own record for phone-made products)
 *   2. the Firestore document's createTime (when products/{id} was first written)
 * Never touches updatedAt, so nothing reorders by this write.
 *
 *   node scripts/backfill_imported_at.js            # dry run
 *   node scripts/backfill_imported_at.js --apply
 */

"use strict";

const admin = require("firebase-admin");
admin.initializeApp({ projectId: process.env.GOOGLE_CLOUD_PROJECT || "wonni-app" });
const db = admin.firestore();
const apply = process.argv.includes("--apply");

function asTimestamp(v) {
  if (v == null) return null;
  if (typeof v.toMillis === "function") return admin.firestore.Timestamp.fromMillis(v.toMillis());
  const ms = new Date(v).getTime();
  return Number.isFinite(ms) ? admin.firestore.Timestamp.fromMillis(ms) : null;
}

(async () => {
  const snap = await db.collection("products").get();
  let fromListing = 0, fromCreateTime = 0, dated = 0;
  for (const doc of snap.docs) {
    const p = doc.data();
    if (p.importedAt != null || p.createdAt != null) { dated++; continue; }
    const listing = await db.collection("listings").doc(doc.id).get();
    let when = listing.exists ? asTimestamp(listing.data().createdAt) : null;
    let source = "listing";
    if (!when) { when = doc.createTime; source = "createTime"; }
    if (source === "listing") fromListing++; else fromCreateTime++;
    console.log(`${apply ? "write" : "would write"} ${doc.id}  ${when.toDate().toISOString()}  (${source}${p.migratedFrom ? ", migrated" : ""})  ${(p.title || "").slice(0, 50)}`);
    if (apply) await doc.ref.update({ importedAt: when });
  }
  console.log(`\n${snap.size} products: ${dated} already dated, ${fromListing + fromCreateTime} ${apply ? "written" : "to write"} (${fromListing} from listings, ${fromCreateTime} from createTime).`);
})().catch((e) => { console.error(e); process.exit(1); });
