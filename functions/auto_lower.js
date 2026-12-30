/**
 * auto_lower.js — "Auto-lower price" (2026-12-30, user; mock: Auto-lower price).
 *
 * eBay's own auto price reduction can't be used: no API exposes it, listings made
 * through the Inventory API can't be edited in Seller Hub, and every save here PUTs our
 * price over eBay's. So Wonni lowers `listingPrice` itself, on every marketplace.
 *
 *   products/{id}.autoLower       {amount, everyDays, minPrice} | null — the seller's
 *                                 setting, saved through productUpdate like any field.
 *   products/{id}.autoLowerState  server-owned: {key, nextAt, nextPrice, lastAt,
 *                                 retryAt, error} (times in ms).
 *   products/{id}.mercariPrice    server-owned: {pending: true, items: [{mercariId,
 *                                 variantId, price}]}. Mercari has no API and needs the
 *                                 seller's signed-in browser, so the app applies these
 *                                 and reports each one (mercariListingState priceUpdated).
 *
 * Rules: the first drop is one full interval after the schedule starts (saving, or
 * posting a draft); the last one lands exactly on the minimum; a price changed by anyone
 * else (`key` no longer matches) restarts the wait; sold out, not listed or an eBay
 * auction stops the clock, and it starts over with a full interval when that ends; a
 * marketplace that refuses is tried again the next day.
 */

"use strict";

const admin = require("firebase-admin");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { livePlatforms } = require("./cascade_delete")._internal;
const { resolvedVariantPrice } = require("./variation_model");

const HOUR = 3600 * 1000;
const DAY = 24 * HOUR;
const LIVE = new Set(["active", "posted"]);
// Not "failed": the extension writes that when an edit fails, and the listing is still up.
const GONE = new Set(["deleted", "inactive", "sold"]);

const positive = (x) => typeof x === "number" && Number.isFinite(x) && x > 0;
const cents = (x) => Math.round(x * 100) / 100;

/** The setting, or null when it is off or unusable (apps can write the doc directly). */
function scheduleOf(product) {
  const s = product?.autoLower;
  return s && positive(s.amount) && positive(s.everyDays) && positive(s.minPrice) ? s : null;
}

/** Changes whenever a price or the interval does. */
function priceKey(product) {
  const byVariation = Object.entries(product.variationPrices ?? {}).sort(([a], [b]) => (a < b ? -1 : 1));
  const byVariant = (product.variants ?? []).map((v) => [v?.id, v?.price ?? null]).filter(([, p]) => p != null);
  return JSON.stringify([product.listingPrice ?? null, byVariation, byVariant, product.autoLower?.everyDays ?? null]);
}

/** Is the product for sale somewhere right now? */
function isRunning(product) {
  if (!scheduleOf(product) || product.isDraft === true || product.saleStatus === "sold") return false;
  if (product.quantity === 0 && product.quantityVariesByVariant !== true) return false;
  const { api, manual } = livePlatforms(product);
  // An auction's price belongs to its bidders.
  if (product.ebayListingFormat === "AUCTION" && api.includes("ebay")) return false;
  return api.length > 0 || manual.length > 0 || Object.values(product.crossPostStatus ?? {}).some((s) => LIVE.has(s));
}

/** The price fields one drop changes, whole values only. {} = everything is at the minimum. */
function dropPatch(product) {
  const { amount, minPrice } = scheduleOf(product);
  const lower = (p) => (positive(p) && p > minPrice ? Math.max(minPrice, cents(p - amount)) : p);
  const patch = {};
  if (lower(product.listingPrice) !== product.listingPrice) patch.listingPrice = lower(product.listingPrice);
  if (product.priceVariesByVariant === false) return patch;
  const prices = Object.entries(product.variationPrices ?? {});
  if (prices.some(([, p]) => lower(p) !== p)) patch.variationPrices = Object.fromEntries(prices.map(([k, p]) => [k, lower(p)]));
  const variants = product.variants ?? [];
  if (variants.some((v) => lower(v?.price) !== v?.price)) {
    patch.variants = variants.map((v) => (lower(v?.price) !== v?.price ? { ...v, price: lower(v.price) } : v));
  }
  return patch;
}

/** `state` with the next drop filled in, or none when everything is at the minimum. */
function withNext(product, state, nextAt) {
  const patch = dropPatch(product);
  const more = Object.keys(patch).length > 0;
  return { ...state, key: priceKey(product), nextAt: more ? nextAt : null, nextPrice: more ? patch.listingPrice ?? product.listingPrice ?? null : null };
}

/**
 * The state the product should have, without lowering anything: starts, restarts or stops
 * the clock. undefined = leave it as it is; null = remove it.
 */
function armedState(product, nowMs) {
  const state = product.autoLowerState ?? null;
  if (!isRunning(product)) return state ? null : undefined;
  const fullWait = nowMs + scheduleOf(product).everyDays * DAY;
  if (!state || state.key !== priceKey(product)) return withNext(product, {}, fullWait);
  // Same prices, new amount or minimum: the date stays, the next price follows.
  const next = withNext(product, state, state.nextAt ?? fullWait);
  return next.nextAt === state.nextAt && next.nextPrice === state.nextPrice ? undefined : next;
}

/** Every live Mercari listing with the price it should show. Mercari takes whole dollars;
 *  rounded up, so a price never goes under the minimum. */
function mercariPriceItems(product) {
  const items = [];
  const add = (mercariId, price, variantId) => {
    if (mercariId && positive(price)) items.push({ mercariId: String(mercariId), variantId: variantId ?? null, price: Math.ceil(price) });
  };
  if (!GONE.has(product.crossPostStatus?.mercari)) {
    add(product.crossPostListingIds?.mercari ?? product.mercariListingId, product.listingPrice);
  }
  for (const v of product.variants ?? []) {
    if (GONE.has(v?.crossPostStatus?.mercari ?? v?.mercariStatus)) continue;
    add(v?.crossPostListingIds?.mercari ?? v?.mercariListingId, resolvedVariantPrice(product, v) ?? product.listingPrice, v?.id);
  }
  const seen = new Set();
  return items.filter((i) => !seen.has(i.mercariId) && seen.add(i.mercariId));
}

/** mercariPrice without one finished listing; null when that was the last. A price that has
 *  moved on since stays queued. undefined = nothing to change. */
function mercariPriceWithout(mercariPrice, mercariId, price) {
  const items = mercariPrice?.items ?? [];
  const left = items.filter((i) => !(i.mercariId === mercariId && (price == null || Math.ceil(price) === i.price)));
  if (left.length === items.length) return undefined;
  return left.length ? { ...mercariPrice, items: left } : null;
}

/** null → delete the field. */
const stored = (value) => (value === null ? admin.firestore.FieldValue.delete() : value);

/**
 * One product, one tick. The price write is a transaction (a sale or a second tick can't
 * interleave) and leaves `retryAt` set, so a crash before the push is picked up next hour.
 */
async function autoLowerTick({ db, productId, nowMs, deps }) {
  const ref = db.collection("products").doc(productId);
  const step = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const product = snap.data();
    const armed = armedState(product, nowMs);
    if (armed !== undefined) {
      tx.update(ref, { autoLowerState: stored(armed) });
      return null;
    }
    const state = product.autoLowerState;
    if (!state) return null;
    if (state.nextAt && state.nextAt <= nowMs) {
      const patch = dropPatch(product);
      const lowered = { ...product, ...patch };
      const everyMs = scheduleOf(product).everyDays * DAY;
      // From the planned time, so hourly ticks don't push the schedule later and later.
      const nextAt = state.nextAt + everyMs > nowMs ? state.nextAt + everyMs : nowMs + everyMs;
      const nextState = withNext(lowered, { lastAt: nowMs, retryAt: nowMs + HOUR }, nextAt);
      const items = mercariPriceItems(lowered);
      tx.update(ref, {
        ...patch, autoLowerState: nextState, updatedAt: deps.now(),
        ...(items.length ? { mercariPrice: { pending: true, items } } : {}),
      });
      return { keys: Object.keys(patch), product: lowered, dropped: true };
    }
    if (state.retryAt && state.retryAt <= nowMs) return { keys: ["listingPrice"], product, dropped: false };
    return null;
  });
  if (!step) return null;

  const { platforms } = await deps.push({ ref, productId, product: step.product, keys: step.keys });
  const failed = Object.entries(platforms).filter(([, o]) => o.state === "failed");
  await db.runTransaction(async (tx) => {
    const state = (await tx.get(ref)).data()?.autoLowerState;
    if (!state) return;
    const { retryAt: _r, error: _e, ...rest } = state;
    tx.update(ref, {
      autoLowerState: failed.length
        ? { ...rest, retryAt: nowMs + DAY, error: failed.map(([p, o]) => `${p}: ${o.message}`).join("\n") }
        : rest,
    });
  });
  return { dropped: step.dropped, failed: failed.map(([p]) => p) };
}

const { EBAY_CLIENT_ID, EBAY_CLIENT_SECRET } = require("./ebay_auth");
const { TT_APP_KEY, TT_APP_SECRET } = require("./tiktok_auth");

exports.autoLowerPrices = onSchedule(
  { schedule: "every 60 minutes", secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, TT_APP_KEY, TT_APP_SECRET], timeoutSeconds: 540, memory: "512MiB" },
  async () => {
    const { pushSavedProduct, realDeps } = require("./product_update")._internal;
    const db = admin.firestore();
    const nowMs = Date.now();
    const stopAt = nowMs + 420 * 1000; // what's left waits for the next hour
    const { docs } = await db.collection("products").where("autoLower.everyDays", ">", 0).get();
    const queue = [...docs];
    const totals = { dropped: 0, failed: 0 };
    const worker = async () => {
      while (queue.length && Date.now() < stopAt) {
        const doc = queue.shift();
        const uid = doc.data().userId;
        const deps = realDeps(uid);
        try {
          const r = await autoLowerTick({
            db, productId: doc.id, nowMs,
            deps: { now: deps.now, push: (args) => pushSavedProduct({ db, uid, deps, ...args }) },
          });
          if (r?.dropped) totals.dropped += 1;
          if (r?.failed.length) totals.failed += 1;
        } catch (err) {
          totals.failed += 1;
          console.error(`[autoLowerPrices] ${doc.id} failed: ${err.message}`);
        }
      }
    };
    await Promise.all(Array.from({ length: 5 }, worker));
    if (totals.dropped || totals.failed) console.log(`[autoLowerPrices] lowered=${totals.dropped} failed=${totals.failed} left=${queue.length}`);
  },
);

exports._internal = { scheduleOf, priceKey, isRunning, dropPatch, armedState, mercariPriceItems, mercariPriceWithout, autoLowerTick, stored, DAY, HOUR };
