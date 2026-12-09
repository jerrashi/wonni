/**
 * remove_background.js — "Remove BG" (mock: Wonni Mocks › Row fields + remove
 * background, 2026-12-10).
 *
 *   removePhotoBackground {imageBase64, mimeType} | {photoUrl}
 *     One photo. A phone draft not uploaded yet sends its bytes and gets bytes
 *     back (nothing saved); a photo already in our bucket is read from Storage,
 *     and the result is saved next to it as a NEW object, returned as `url`. The
 *     original object is never overwritten, so the client's Undo is a URL swap.
 *
 *   removeProductBackgrounds {productId, which: "cover" | "all"}
 *     Bulk edit. Replaces the product's cover (or every) photo, then saves through
 *     productUpdateCore, so live eBay / Etsy / TikTok listings get the new photos
 *     and the response is the shared product-op envelope. The iOS copy
 *     (listings/{id}.photoPaths) is swapped too.
 *
 * Gemini (user, 2026-12-10: no paid service) redraws the whole picture, so the
 * prompt insists the item is unchanged — the clients show the result beside the
 * original with Undo. The image model has no alpha channel, so the background is
 * always plain white (the mock's "None" option was dropped for that reason).
 */

"use strict";

const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { validated } = require("./contracts");
const { geminiApiKey } = require("./gemini_identify");
const { publicStorageUrl } = require("./product_media");
const { productUpdateCore, objectPathFor } = require("./product_update")._internal;

const GEMINI_API_KEY = geminiApiKey;
const IMAGE_MODEL = "gemini-2.5-flash-image";
const BUCKET = "wonni-app.firebasestorage.app";
const MAX_INPUT_BYTES = 15 * 1024 * 1024;

const PROMPT =
  "Remove the background of this product photo and replace it with a plain, pure white (#FFFFFF) background. " +
  "Keep the item EXACTLY as it is: same shape, size, position, colours, text, labels, scratches, wear and defects. " +
  "Do not retouch, clean up, add, remove or move anything on the item. Keep the same framing. " +
  "If there are several items, keep all of them.";

/** Gemini image edit: bytes in, bytes out (null when the model returned no image). */
async function geminiRemoveBackground(apiKey, { buffer, mimeType }, { fetchImpl = fetch } = {}) {
  const res = await fetchImpl(
    `https://generativelanguage.googleapis.com/v1beta/models/${IMAGE_MODEL}:generateContent?key=${apiKey}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        contents: [{ parts: [{ inlineData: { mimeType, data: buffer.toString("base64") } }, { text: PROMPT }] }],
        generationConfig: { responseModalities: ["IMAGE"] },
      }),
    },
  );
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`background removal failed (${res.status}): ${json.error?.message ?? ""}`);
  const inline = (json.candidates?.[0]?.content?.parts ?? []).find((p) => p.inlineData?.data)?.inlineData;
  if (!inline) return null;
  return { buffer: Buffer.from(inline.data, "base64"), mimeType: inline.mimeType || "image/png" };
}

/** A photo path the caller owns: users/{uid}/… or dropship/{uid}/…. */
function ownsPath(path, uid) {
  const [root, owner] = String(path).split("/");
  return (root === "users" || root === "dropship") && owner === uid;
}

/** "users/u/p/0.jpg" → "users/u/p/0-nobg-<stamp>.png" (next to the original). */
function resultPath(path, stamp, mimeType) {
  const ext = mimeType === "image/jpeg" ? "jpg" : "png";
  return `${path.replace(/\.[a-z0-9]+$/i, "")}-nobg-${stamp}.${ext}`;
}

/** The product's photos in listing order (cover first). */
function productPhotos(product) {
  const assets = (product.imageAssets ?? []).map((a) => a?.url).filter(Boolean);
  if (assets.length) return assets;
  if (product.images?.length) return product.images.filter(Boolean);
  return (product.listingImages ?? []).filter(Boolean);
}

/** Every photo field with each replaced URL swapped; imageAssets keep their tags. */
function swapPhotoFields(product, swaps) {
  const sw = (u) => swaps.get(u) ?? u;
  const fields = {};
  if (product.imageAssets?.length) fields.imageAssets = product.imageAssets.map((a) => (a?.url ? { ...a, url: sw(a.url) } : a));
  if (product.images?.length) fields.images = product.images.map(sw);
  if (product.listingImages?.length) fields.listingImages = product.listingImages.map(sw);
  return fields;
}

/** listings/{id}.photoPaths mixes bare paths and URLs — match by object path. */
function swapListingPaths(photoPaths, swapsByPath) {
  let changed = false;
  const out = photoPaths.map((p) => {
    const path = /^https?:\/\//.test(p) ? objectPathFor(p) : p;
    const next = path && swapsByPath.get(path);
    if (next) { changed = true; return next; }
    return p;
  });
  return changed ? out : null;
}

/** One photo in our bucket → the URL of its white-background copy. */
async function processStoredPhoto({ uid, url, deps }) {
  const path = objectPathFor(url);
  if (!path) throw new HttpsError("invalid-argument", "Only photos saved in Wonni can be edited.");
  if (!ownsPath(path, uid)) throw new HttpsError("permission-denied", "That photo isn't yours.");
  const original = await deps.readObject(path);
  if (!original) throw new HttpsError("not-found", "That photo isn't uploaded yet.");
  const image = await deps.removeBackground(original);
  if (!image) throw new HttpsError("unavailable", "Couldn't remove the background from this photo. Try again.");
  const outPath = resultPath(path, deps.stamp(), image.mimeType);
  await deps.saveObject(outPath, image);
  return { path, url: publicStorageUrl(BUCKET, outPath) };
}

async function removePhotoBackgroundCore({ uid, data, deps }) {
  if (data.imageBase64) {
    const buffer = Buffer.from(data.imageBase64, "base64");
    if (!buffer.length || buffer.length > MAX_INPUT_BYTES) throw new HttpsError("invalid-argument", "The photo is empty or too large.");
    const image = await deps.removeBackground({ buffer, mimeType: data.mimeType || "image/jpeg" });
    if (!image) throw new HttpsError("unavailable", "Couldn't remove the background from this photo. Try again.");
    return { imageBase64: image.buffer.toString("base64"), mimeType: image.mimeType };
  }
  const { url } = await processStoredPhoto({ uid, url: data.photoUrl, deps });
  return { url };
}

async function removeProductBackgroundsCore({ db, uid, productId, which, deps }) {
  const ref = db.collection("products").doc(productId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Product not found.");
  const product = snap.data();
  if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

  const photos = productPhotos(product);
  const targets = which === "cover" ? photos.slice(0, 1) : photos;
  const warnings = [];
  const swaps = new Map();
  const swapsByPath = new Map();
  // Three at a time: each Gemini call takes several seconds.
  for (let i = 0; i < targets.length; i += 3) {
    const batch = await Promise.allSettled(targets.slice(i, i + 3).map((url) => processStoredPhoto({ uid, url, deps })));
    batch.forEach((r, j) => {
      const from = targets[i + j];
      if (r.status === "fulfilled") { swaps.set(from, r.value.url); swapsByPath.set(r.value.path, r.value.url); }
      else warnings.push(`Photo ${photos.indexOf(from) + 1}: ${r.reason?.message ?? r.reason}`);
    });
  }
  if (!targets.length) warnings.push("This product has no photos.");
  if (!swaps.size) return { productId, platforms: {}, warnings, replaced: [] };

  const result = await productUpdateCore({ db, uid, productId, fields: swapPhotoFields(product, swaps), deps: deps.update });

  const listingRef = db.collection("listings").doc(productId);
  const listing = await listingRef.get();
  const paths = listing.exists ? listing.data().photoPaths : null;
  const nextPaths = Array.isArray(paths) ? swapListingPaths(paths, swapsByPath) : null;
  if (nextPaths) await listingRef.update({ photoPaths: nextPaths });

  return {
    productId,
    platforms: result.platforms,
    warnings: [...warnings, ...result.warnings],
    replaced: [...swaps].map(([from, to]) => ({ from, to })),
  };
}

function realDeps(uid) {
  const bucket = admin.storage().bucket(BUCKET);
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) throw new HttpsError("failed-precondition", "AI is not configured.");
  return {
    stamp: () => Date.now().toString(36),
    removeBackground: (img) => geminiRemoveBackground(apiKey, img),
    readObject: async (path) => {
      const file = bucket.file(path);
      const [exists] = await file.exists();
      if (!exists) return null;
      const [[buffer], [meta]] = await Promise.all([file.download(), file.getMetadata()]);
      if (buffer.length > MAX_INPUT_BYTES) throw new HttpsError("invalid-argument", "That photo is too large.");
      return { buffer, mimeType: meta.contentType || "image/jpeg" };
    },
    saveObject: (path, image) => bucket.file(path).save(image.buffer, { contentType: image.mimeType, public: true }),
    update: require("./product_update")._internal.realDeps(uid),
  };
}

exports.removePhotoBackground = onCall(
  { secrets: [GEMINI_API_KEY], timeoutSeconds: 120, memory: "512MiB" },
  validated("removePhotoBackground", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    try {
      return await removePhotoBackgroundCore({ uid, data, deps: realDeps(uid) });
    } catch (e) {
      if (e instanceof HttpsError) throw e;
      console.error(`[removePhotoBackground] ${e.message}`);
      throw new HttpsError("unavailable", "Couldn't remove the background. Try again.");
    }
  }),
);

const { EBAY_CLIENT_ID, EBAY_CLIENT_SECRET } = require("./ebay_auth");
const { TT_APP_KEY, TT_APP_SECRET } = require("./tiktok_auth");

exports.removeProductBackgrounds = onCall(
  // Saves through productUpdateCore, whose marketplace pushes run in this process.
  { secrets: [GEMINI_API_KEY, EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, TT_APP_KEY, TT_APP_SECRET], timeoutSeconds: 540, memory: "1GiB" },
  validated("removeProductBackgrounds", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    return removeProductBackgroundsCore({
      db: admin.firestore(), uid, productId: data.productId, which: data.which, deps: realDeps(uid),
    });
  }),
);

exports._internal = {
  geminiRemoveBackground, removePhotoBackgroundCore, removeProductBackgroundsCore,
  productPhotos, swapPhotoFields, swapListingPaths, resultPath, ownsPath, PROMPT,
};
