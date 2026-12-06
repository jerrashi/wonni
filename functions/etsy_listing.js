/**
 * etsy_listing.js — Etsy listing CRUD + shop-setup helpers.
 *
 * Consolidated from the nested tree's `etsy_listing.js` (1043 L — the only real
 * Etsy implementation), rebased onto:
 *   - the canonical top-level `products/{id}` collection (was `listings/{id}` +
 *     a parallel `products/{id}` write)
 *   - the single shared Etsy keyset via `getActiveEtsyToken(uid)` (was a
 *     per-request `credentialSet: "ios" | "web"` — now accepted & ignored)
 *   - `platform_adapters.resolveListingPrice` / `listingImagesFor`
 *   - the `validated()` contract wrapper (contracts/etsy.js)
 *
 * Cross-post state on the product doc:
 *   crossPostStatus.etsy = "active"   ⟺ live listing
 *   crossPostListingIds.etsy = "<id>" ⟺ live listing
 *   etsyListingId = mirror of the above
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const https = require("https");

const { validated } = require("./contracts");
const { getActiveEtsyToken } = require("./etsy_auth");
const { resolveListingPrice, variantPriceOr, listingImagesFor, sharedPoolQuantity } = require("./platform_adapters");
const { platformView, inEditorOrder } = require("./variation_model");
const { photoGroups, imageVariesBy, photoUnits, galleryPhotos } = require("./variation_photos");
const { _internal: salesInternal } = require("./sales");
const { groupKeyFor, groupTitle, stripGroupTitle } = require("./ebay_variant_groups");
const {
  priceAmount, buildEtsyInventoryPayload, ETSY_MAX_PRODUCTS, etsyGroupLimit, planEtsyListings,
} = require("./etsy_inventory");

const { loadOwnedProduct } = salesInternal;

const ETSY_FALLBACK_TAXONOMY_ID = 69150398; // "Accessories"
const ETSY_DEFAULT_WEIGHT_OZ = 6; // the app's default package weight

// Etsy only lists handmade, vintage or craft-supply items. A product made by
// `someone_else` in the current era is refused with `invalid_marketplace`
// ("you cannot sell this item on Etsy") unless it is flagged `is_supply`
// (verified live 2026-10-21). These are the defaults for a resold item; the
// caller can override all three through the contract (whoMade / whenMade /
// isSupply) and the seller is responsible for the choice.
const ETSY_RESALE_DEFAULTS = { whoMade: "someone_else", isSupply: true };

/** Etsy's "recent" when_made bucket is `2020_<current year>` and moves every January
 *  (2020_2024 was refused in 2026). */
function recentWhenMade(now = new Date()) {
  return `2020_${now.getUTCFullYear()}`;
}

/** The `2020_…` option out of an Etsy "Invalid value (x) for enum(a, b, c)" error, or null. */
function whenMadeFromEnumError(message) {
  const m = /enum\(([^)]*)\)/.exec(String(message || ""));
  if (!m) return null;
  return m[1].split(",").map((v) => v.trim()).find((v) => /^2020_\d{4}$/.test(v)) || null;
}

let taxonomyCache = null;

// ── Etsy REST ──────────────────────────────────────────────────────────────

async function etsyReq(method, path, { accessToken, clientId, body } = {}) {
  const headers = { "x-api-key": clientId };
  if (accessToken) headers.Authorization = `Bearer ${accessToken}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch(`https://openapi.etsy.com${path}`, {
    method,
    headers,
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const text = await res.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { data = { raw: text }; }
  return { status: res.status, data };
}

/** Sum of variant quantities, or the product-level quantity, or 1. */
function productTotalQuantity(product) {
  const shared = sharedPoolQuantity(product);
  if (shared !== null) return shared; // one master number, not a variant sum
  const variants = Array.isArray(product.variants) ? product.variants : [];
  if (variants.length) return variants.reduce((s, v) => s + (Number(v.quantity) || 0), 0);
  const q = Number(product.quantity);
  return Number.isFinite(q) ? q : 1;
}

// ── Taxonomy / category match (deterministic, no LLM) ──────────────────────

async function getTaxonomyLeafNodes(clientId) {
  if (taxonomyCache) return taxonomyCache;
  const { status, data } = await etsyReq("GET", "/v3/application/seller-taxonomy/nodes", { clientId });
  if (status !== 200) {
    console.error(`[etsy] taxonomy fetch failed (${status})`);
    return [];
  }
  taxonomyCache = flattenTaxonomyLeaves(data.results);
  return taxonomyCache;
}

/** Leaf nodes of Etsy's seller-taxonomy TREE (top-level nodes carry their
 *  descendants under `children`), named by their full "A > B > C" path. The old
 *  `children_count === 0` filter ran on the 15 roots only, so every listing fell
 *  back to the "Accessories" id. */
function flattenTaxonomyLeaves(nodes, path = [], out = []) {
  for (const n of nodes || []) {
    const name = [...path, n.name].filter(Boolean);
    const kids = Array.isArray(n.children) ? n.children : [];
    if (kids.length === 0) out.push({ id: n.id, name: name.join(" > ") });
    else flattenTaxonomyLeaves(kids, name, out);
  }
  return out;
}

function categoryWords(s) {
  return String(s || "").toLowerCase().replace(/[^a-z0-9 ]/g, " ").split(/\s+/).filter(Boolean);
}

/** Best Etsy taxonomy leaf id for a Wonni "A > B > C" category path (weighted word overlap). */
function matchEtsyTaxonomyId(nodes, title, category) {
  if (!Array.isArray(nodes) || nodes.length === 0) return ETSY_FALLBACK_TAXONOMY_ID;
  const path = String(category || "").split(">").map((s) => s.trim()).filter(Boolean);
  const leaf = path.length ? path[path.length - 1] : "";

  const weights = new Map();
  const add = (text, w) => {
    for (const word of categoryWords(text)) weights.set(word, (weights.get(word) || 0) + w);
  };
  add(leaf, 3);
  add(path.join(" "), 1);
  add(title, 0.5);
  if (weights.size === 0) return ETSY_FALLBACK_TAXONOMY_ID;

  let bestId = ETSY_FALLBACK_TAXONOMY_ID;
  let bestScore = 0;
  for (const n of nodes) {
    const nameWords = new Set(categoryWords(n.name));
    let score = 0;
    for (const [word, w] of weights) if (nameWords.has(word)) score += w;
    if (score > bestScore) { bestScore = score; bestId = n.id; }
  }
  return bestScore > 0 ? bestId : ETSY_FALLBACK_TAXONOMY_ID;
}

async function resolveEtsyTaxonomyId(clientId, title, category) {
  return matchEtsyTaxonomyId(await getTaxonomyLeafNodes(clientId), title, category);
}

// ── Shop-setup lookups ────────────────────────────────────────────────────

/** The shop's default shipping profile: the first one not meant for pre-orders. */
function pickShippingProfile(profiles = []) {
  const list = Array.isArray(profiles) ? profiles : [];
  return list.find((p) => !/pre-?orders?/i.test(String(p.title || ""))) || list[0] || null;
}

/** The shop's default processing profile: "ready to ship" over made-to-order (the
 *  first one listed was the 1–10 week made-to-order profile on the test shop). */
function pickReadinessState(states = []) {
  const list = Array.isArray(states) ? states : [];
  return list.find((s) => s.readiness_state === "ready_to_ship") || list[0] || null;
}

async function firstShippingProfileId(shopId, auth) {
  const { status, data } = await etsyReq("GET", `/v3/application/shops/${shopId}/shipping-profiles`, auth);
  return status === 200 ? pickShippingProfile(data.results)?.shipping_profile_id ?? null : null;
}
/** Etsy's return policies live under `/policies/return` (the old `/return-policies`
 *  path 404s, which made every create fail with "missing return policy"). */
async function firstReturnPolicyId(shopId, auth) {
  const { status, data } = await etsyReq("GET", `/v3/application/shops/${shopId}/policies/return`, auth);
  return status === 200 ? data.results?.[0]?.return_policy_id ?? null : null;
}

/** Processing profile ("readiness state") for physical listings. Best-effort: null
 *  (omitted from the payload) if the shop has none / lookup fails. */
async function firstReadinessStateId(shopId, auth) {
  const { status, data } = await etsyReq("GET", `/v3/application/shops/${shopId}/readiness-state-definitions`, auth);
  return status === 200 ? pickReadinessState(data.results)?.readiness_state_id ?? null : null;
}

// ── Image upload (multipart) ──────────────────────────────────────────────

function downloadBuffer(url) {
  return new Promise((resolve, reject) => {
    https.get(url, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
        return resolve(downloadBuffer(res.headers.location));
      }
      const chunks = [];
      res.on("data", (c) => chunks.push(c));
      res.on("end", () => resolve(Buffer.concat(chunks)));
      res.on("error", reject);
    }).on("error", reject);
  });
}

// Etsy takes up to 20 photos per listing. `idsByUrl` (optional Map) collects each
// uploaded photo's listing_image_id, which variation images refer to.
const ETSY_MAX_IMAGES = 20;

async function uploadListingImages(shopId, listingId, imageUrls, { accessToken, clientId }, idsByUrl = null) {
  let rank = 1;
  let uploaded = 0;
  for (const url of imageUrls.slice(0, ETSY_MAX_IMAGES)) {
    try {
      const buf = await downloadBuffer(url);
      const boundary = `----WonniBoundary${Date.now()}${rank}`;
      const body = Buffer.concat([
        Buffer.from(`--${boundary}\r\nContent-Disposition: form-data; name="image"; filename="photo_${rank}.jpg"\r\nContent-Type: image/jpeg\r\n\r\n`),
        buf,
        Buffer.from(`\r\n--${boundary}\r\nContent-Disposition: form-data; name="rank"\r\n\r\n${rank}`),
        Buffer.from(`\r\n--${boundary}\r\nContent-Disposition: form-data; name="overwrite"\r\n\r\ntrue`),
        Buffer.from(`\r\n--${boundary}--\r\n`),
      ]);
      const res = await fetch(`https://openapi.etsy.com/v3/application/shops/${shopId}/listings/${listingId}/images`, {
        method: "POST",
        headers: {
          "x-api-key": clientId,
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": `multipart/form-data; boundary=${boundary}`,
        },
        body,
      });
      if (res.ok) {
        uploaded++;
        if (idsByUrl) {
          const json = await res.json().catch(() => null);
          if (json?.listing_image_id) idsByUrl.set(url, json.listing_image_id);
        }
      } else console.error(`[etsy] image rank ${rank} failed (${res.status})`);
      rank++;
    } catch (e) {
      console.error(`[etsy] image ${url} failed: ${e.message}`);
    }
  }
  return uploaded;
}

// ── Variation images ───────────────────────────────────────────────────────

/**
 * `POST …/variation-images` body: each variation value (or menu item) → its first
 * photo, using the value_ids Etsy assigned in the saved inventory. Pure. Values
 * with no photo, or whose photo did not upload, are left out.
 */
function etsyVariationImagesBody(inventory, propertyName, units, idsByUrl) {
  const valueIds = new Map();
  for (const prod of Array.isArray(inventory?.products) ? inventory.products : []) {
    for (const pv of Array.isArray(prod.property_values) ? prod.property_values : []) {
      if (pv?.property_name !== propertyName) continue;
      (pv.values || []).forEach((val, k) => {
        const id = (pv.value_ids || [])[k];
        if (id != null && !valueIds.has(val)) valueIds.set(val, { property_id: pv.property_id, value_id: id });
      });
    }
  }
  const variation_images = [];
  for (const u of units) {
    const ids = valueIds.get(u.key);
    const imageId = u.photos[0] ? idsByUrl.get(u.photos[0]) : null;
    if (ids && imageId) variation_images.push({ ...ids, image_id: imageId });
  }
  return { variation_images };
}

/** Link each variation's first photo to it on Etsy. Never fails the post. */
async function attachEtsyVariationImages(auth, listingId, product, idsByUrl, req = etsyReq) {
  try {
    const groups = photoGroups(product);
    const varyBy = imageVariesBy(product, groups);
    if (!varyBy || !idsByUrl?.size) return 0;
    const inv = await req("GET", `/v3/application/listings/${listingId}/inventory`, auth);
    if (inv.status !== 200) return 0;
    const body = etsyVariationImagesBody(inv.data, varyBy, photoUnits(product, groups), idsByUrl);
    if (!body.variation_images.length) return 0;
    const res = await req("POST", `/v3/application/shops/${auth.shopId}/listings/${listingId}/variation-images`, { ...auth, body });
    if (res.status !== 200) {
      console.warn(`[etsy] variation images for ${listingId} refused (${res.status}): ${etsyErrorText(res.data)}`);
      return 0;
    }
    return body.variation_images.length;
  } catch (e) {
    console.warn(`[etsy] variation images for ${listingId} failed: ${e.message}`);
    return 0;
  }
}

// ── Payload builders (pure) ───────────────────────────────────────────────

/** `item_weight` / `item_*` fields Etsy needs before it will attach a CALCULATED
 *  shipping profile ("The listing is missing 'item_weight', …"). Weight from
 *  weightLbs + weightOz in ounces (6 oz default), dimensions only when all three
 *  are present — the same inputs eBay's package block uses. */
function etsyItemDimensions(product = {}) {
  const lbs = Number(product.weightLbs);
  const oz = Number(product.weightOz);
  let totalOz = (Number.isFinite(lbs) ? lbs : 0) * 16 + (Number.isFinite(oz) ? oz : 0);
  if (!(totalOz > 0)) totalOz = ETSY_DEFAULT_WEIGHT_OZ;
  const out = { item_weight: Math.round(totalOz * 100) / 100, item_weight_unit: "oz" };
  const [l, w, h] = [product.lengthIn, product.widthIn, product.heightIn].map(Number);
  if ([l, w, h].every((n) => Number.isFinite(n) && n > 0)) {
    Object.assign(out, { item_length: l, item_width: w, item_height: h, item_dimensions_unit: "in" });
  }
  return out;
}

/** `PUT /listings/{id}/inventory` payload for a listing with no variations. Price and
 *  quantity are NOT fields of `PATCH /listings/{id}` (Etsy ignores them there), so
 *  this is how an edit reaches a single-offering listing. */
function singleOfferingInventory(price, quantity, readinessStateId = null) {
  const qty = Number.isFinite(Number(quantity)) && Number(quantity) >= 0 ? Number(quantity) : 1;
  return {
    products: [{
      property_values: [],
      offerings: [{ price: priceAmount(price), quantity: qty, is_enabled: true, ...(readinessStateId ? { readiness_state_id: readinessStateId } : {}) }],
    }],
    price_on_property: [], quantity_on_property: [], sku_on_property: [],
  };
}

function buildEtsyCreateBody(product, { taxonomyId, whenMade, whoMade, isSupply, price, quantity, shippingProfileId, returnPolicyId, readinessStateId }) {
  const title = String(product.title || "").slice(0, 140) || "Product";
  return {
    quantity: Number.isFinite(quantity) && quantity > 0 ? quantity : 1,
    title,
    description: String(product.description || title).slice(0, 65000) || "Product description",
    price: priceAmount(price),
    who_made: whoMade || ETSY_RESALE_DEFAULTS.whoMade,
    when_made: whenMade || recentWhenMade(),
    is_supply: isSupply ?? ETSY_RESALE_DEFAULTS.isSupply,
    taxonomy_id: taxonomyId,
    // `state` can't be set on create — Etsy makes a draft; etsyCreateListingCore PATCHes it active
    // once images are attached.
    type: "physical",
    shipping_profile_id: shippingProfileId,
    ...(returnPolicyId ? { return_policy_id: returnPolicyId } : {}),
    ...(readinessStateId ? { readiness_state_id: readinessStateId } : {}),
    ...etsyItemDimensions(product),
  };
}

// ── Drift (pure) ──────────────────────────────────────────────────────────

function etsyDriftDiff(product, etsyItem) {
  const etsyTitle = etsyItem.title ?? null;
  const etsyPrice = etsyItem.price ? etsyItem.price.amount / etsyItem.price.divisor : null;
  const etsyQuantity = typeof etsyItem.quantity === "number" ? etsyItem.quantity : null;
  const etsyStatus = etsyItem.state === "active" ? "active"
    : etsyItem.state ? String(etsyItem.state).toLowerCase() : "active";

  const wonniTitle = product.title ?? "";
  const wonniPrice = Number(product.listingPrice) || 0;
  const wonniQty = productTotalQuantity(product);

  const diff = [];
  if (etsyTitle && etsyTitle.trim() && etsyTitle.trim() !== wonniTitle.trim()) {
    diff.push({ field: "Title", wonni: wonniTitle, external: etsyTitle, key: "title", value: etsyTitle });
  }
  if (etsyPrice != null && Math.abs(etsyPrice - wonniPrice) >= 0.01) {
    diff.push({ field: "Price", wonni: `$${wonniPrice.toFixed(2)}`, external: `$${etsyPrice.toFixed(2)}`, key: "price", value: etsyPrice });
  }
  if (etsyQuantity != null && etsyQuantity !== wonniQty) {
    diff.push({ field: "Quantity", wonni: String(wonniQty), external: String(etsyQuantity), key: "quantity", value: etsyQuantity });
  }

  return {
    hasDrift: diff.length > 0,
    diff,
    etsyData: {
      title: etsyTitle, price: etsyPrice, quantity: etsyQuantity,
      status: etsyStatus, listingId: String(etsyItem.listing_id ?? ""),
    },
    wonniData: {
      title: wonniTitle, price: wonniPrice, quantity: wonniQty,
      status: product.crossPostStatus?.etsy || "active",
    },
  };
}

/** { title?, price?, quantity? } from a drift diff → product doc updates. */
function etsyImportUpdates(fields = {}) {
  const updates = {};
  if (fields.title != null) updates.title = fields.title;
  if (typeof fields.price === "number") updates.listingPrice = fields.price;
  if (typeof fields.quantity === "number") updates.quantity = fields.quantity;
  return updates;
}

const etsyIdOf = (product) =>
  product.crossPostListingIds?.etsy || product.etsyListingId || null;

// ── Callables ─────────────────────────────────────────────────────────────

/** Create ONE Etsy draft listing for `product` (title may be overridden for a
 *  "Part N of M" listing). Returns the new listing id as a string. */
async function createEtsyDraft(product, data, auth, { price, readinessStateId, title = null }) {
  const { shopId } = auth;
  const shippingProfileId = data.shippingProfileId ?? await firstShippingProfileId(shopId, auth);
  // Optional on Etsy's side (a draft was accepted without one on a shop that has none).
  const returnPolicyId = data.returnPolicyId ?? await firstReturnPolicyId(shopId, auth);
  if (!shippingProfileId) throw new HttpsError("failed-precondition", "etsy_missing_shipping_profile: add a shipping profile in your Etsy shop settings.");

  const taxonomyId = data.taxonomyId != null
    ? Number(data.taxonomyId)
    : await resolveEtsyTaxonomyId(auth.clientId, product.title, product.category || product.artistName);
  const quantity = productTotalQuantity(product);
  const createBody = buildEtsyCreateBody(title ? { ...product, title } : product, {
    taxonomyId, whenMade: data.whenMade, whoMade: data.whoMade, isSupply: data.isSupply,
    price, quantity, shippingProfileId, returnPolicyId, readinessStateId,
  });

  let { status, data: created } = await etsyReq(
    "POST", `/v3/application/shops/${shopId}/listings`, { ...auth, body: createBody },
  );
  // Etsy rolls the "recent" when_made bucket forward each year; take the value
  // its own error lists rather than failing on a stale constant.
  const retryWhenMade = status === 400 && !data.whenMade ? whenMadeFromEnumError(created?.error) : null;
  if (retryWhenMade && retryWhenMade !== createBody.when_made) {
    ({ status, data: created } = await etsyReq(
      "POST", `/v3/application/shops/${shopId}/listings`, { ...auth, body: { ...createBody, when_made: retryWhenMade } },
    ));
  }
  if (status !== 200 && status !== 201) {
    const text = etsyErrorText(created);
    // A calculated shipping profile needs the package size; say which product field is empty.
    if (/calculated shipping profile/i.test(text)) {
      const missing = [["Length", product.lengthIn], ["Width", product.widthIn], ["Height", product.heightIn]]
        .filter(([, v]) => !(Number(v) > 0)).map(([n]) => n);
      throw new HttpsError("failed-precondition",
        `Etsy's shipping profile calculates postage from the package size. Add ${missing.length ? missing.join(", ") : "the box size and weight"} on the product, then post again.`);
    }
    throw new HttpsError("failed-precondition", `Etsy refused the listing (${status}): ${text}`);
  }
  return String(created.listing_id);
}

// ── One product → several Etsy listings ───────────────────────────────────
//
// A listing holds at most 70 / 400 / 4,900 variant combinations (see
// etsy_inventory.js). A bigger product becomes several listings, still ONE
// product in Wonni: `etsyListings: [{groupKey, listingId}]` (only when split;
// the first is mirrored in etsyListingId / crossPostListingIds.etsy) and
// `variants[i].etsyGroupKey`. Same engine as eBay's split.

const isSharedPoolQty = (product) => sharedPoolQuantity(product) !== null;
const etsyListingsOf = (product) =>
  Array.isArray(product.etsyListings) ? product.etsyListings.filter((g) => g?.listingId) : [];

const activeVariantItems = (product) => (Array.isArray(product.variants) ? product.variants : [])
  .map((v, i) => ({ v, i })).filter(({ v }) => v.active !== false);

/** Plan for a product, or null when it is a plain single listing (no split needed
 *  and none exists). */
function planForProduct(product, productId, basePrice) {
  // Plan on the platform view (resolved prices; a menu flattened to one
  // dimension). Item indexes still point into product.variants.
  const view = platformView(product);
  const items = activeVariantItems(view);
  if (items.length < 2) return null;
  const plan = planEtsyListings(items, Array.isArray(view.options) ? view.options : [], {
    productId, basePrice, sharedQuantity: sharedPoolQuantity(product),
    legacyPosted: !!etsyIdOf(product),
  });
  return plan.length > 1 || etsyListingsOf(product).length > 1 ? plan : null;
}

async function deactivateEtsyListing(auth, listingId) {
  const off = await etsyReq("PATCH", `/v3/application/shops/${auth.shopId}/listings/${listingId}`,
    { ...auth, body: { state: "inactive" } });
  if (off.status === 400 && /draft/i.test(etsyErrorText(off.data))) {
    const del = await etsyReq("DELETE", `/v3/application/listings/${listingId}`, auth);
    if (del.status !== 204) console.warn(`[etsy] draft ${listingId} left on Etsy (${del.status}): ${etsyErrorText(del.data)}`);
  } else if (off.status !== 200 && off.status !== 404) {
    throw new HttpsError("internal", `Etsy deactivate failed (${off.status}): ${etsyErrorText(off.data)}`);
  }
}

/**
 * Create / update every Etsy listing of a split product to match `plan`.
 * Existing listings are PATCHed + their inventory replaced; missing ones are
 * created (draft → photos → inventory → publish); listings whose variants all
 * moved away are deactivated. The product doc is written after EVERY listing,
 * so a failure on listing 3 never loses track of 1–2.
 */
async function syncEtsyGroups({ ref, product, productId, plan, auth, price, readinessStateId, data = {}, draftOnly = false }, deps = {}) {
  const upload = deps.upload || uploadListingImages;
  const { shopId } = auth;
  const known = new Map(etsyListingsOf(product).map((g) => [g.groupKey, String(g.listingId)]));
  if (!known.size && etsyIdOf(product)) known.set(groupKeyFor(productId, 0), String(etsyIdOf(product)));

  const baseVariants = Array.isArray(product.variants) ? product.variants : [];
  let nextVariants = baseVariants.slice();
  const listings = [];
  const shared = sharedPoolQuantity(product);

  const persist = (final) => ref.set({
    crossPostStatus: { etsy: final ? (draftOnly ? "draft" : "active") : "pending" },
    crossPostListingIds: { etsy: listings[0].listingId },
    etsyListingId: listings[0].listingId,
    etsyListingUrl: `https://www.etsy.com/listing/${listings[0].listingId}`,
    etsyListings: plan.length > 1 ? listings : admin.firestore.FieldValue.delete(),
    variants: nextVariants,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });

  for (let gi = 0; gi < plan.length; gi++) {
    const { key, items } = plan[gi];
    const title = groupTitle(String(product.title || "Product").slice(0, 140), gi, plan.length, 140);
    // Etsy orders each dropdown by first appearance in `products`: send editor order.
    const variants = inEditorOrder(product, items.map((x) => x.v));
    const payload = buildEtsyInventoryPayload(variants, priceAmount(price), readinessStateId, { sharedQuantity: shared });

    // A listing a previous run of this background job already finished.
    if ((data.skipGroupKeys || []).includes(key) && known.get(key)) {
      listings.push({ groupKey: key, listingId: known.get(key) });
      for (const { i } of items) nextVariants[i] = { ...nextVariants[i], etsyGroupKey: key };
      continue;
    }

    let listingId = known.get(key) || null;
    let state = null;
    if (listingId) {
      const got = await etsyReq("GET", `/v3/application/listings/${listingId}`, auth);
      if (got.status === 404) listingId = null; else state = got.data?.state ?? null;
    }
    let needsPublish = false;
    if (!listingId) {
      listingId = await createEtsyDraft(product, data, auth, { price, readinessStateId, title });
      needsPublish = true;
      // Remember the draft right away so a failure below is resumable.
      listings.push({ groupKey: key, listingId });
      await ref.set({ etsyListings: [...listings], ...(gi === 0 ? { etsyListingId: listingId, crossPostListingIds: { etsy: listingId } } : {}) }, { merge: true });
      listings.pop();
    } else {
      const patch = await etsyReq("PATCH", `/v3/application/shops/${shopId}/listings/${listingId}`, {
        ...auth, body: { title, description: product.description || product.title || "", ...etsyItemDimensions(product) },
      });
      if (patch.status !== 200) throw new HttpsError("internal", `Etsy update failed (${patch.status}): ${etsyErrorText(patch.data)}`);
      needsPublish = state !== "active";
    }

    const imageIds = new Map();
    if (needsPublish) {
      const images = galleryPhotos(product, ETSY_MAX_IMAGES);
      const uploaded = images.length ? await upload(shopId, listingId, images, auth, imageIds) : 0;
      if (uploaded < 1) throw new HttpsError("failed-precondition", `Etsy draft ${listingId} created but no photo uploaded — Etsy needs at least one photo to publish.`);
    }
    const inv = await etsyReq("PUT", `/v3/application/listings/${listingId}/inventory`, { ...auth, body: payload });
    if (inv.status !== 200) throw new HttpsError("internal", `Etsy inventory update failed (${inv.status}) for "${title}": ${etsyErrorText(inv.data)}`);
    if (imageIds.size) await attachEtsyVariationImages(auth, listingId, product, imageIds);
    if (needsPublish && !draftOnly) {
      const pub = await etsyReq("PATCH", `/v3/application/shops/${shopId}/listings/${listingId}`, { ...auth, body: { state: "active" } });
      if (pub.status !== 200) throw new Error(`Etsy publish failed (${pub.status}): ${etsyErrorText(pub.data)}`);
    }

    listings.push({ groupKey: key, listingId: String(listingId) });
    for (const { i } of items) nextVariants[i] = { ...nextVariants[i], etsyGroupKey: key };
    await persist(gi === plan.length - 1);
    if (data.onProgress) await data.onProgress({ groupCount: plan.length, groups: listings.slice() });
    if (gi < plan.length - 1 && data.shouldStop && data.shouldStop()) return Object.assign(listings, { partial: true });
  }

  // Listings no planned group maps to any more (their variants were removed).
  for (const [key, id] of known) {
    if (!plan.some((g) => g.key === key)) await deactivateEtsyListing(auth, id);
  }
  return listings;
}

/**
 * Advanced setting (Settings › Advanced): post to Etsy as DRAFTS only. Etsy charges
 * its listing fee at publish, so drafts are free — useful for checking what Etsy
 * accepts. users/{uid}/sellingSettings/default.etsyPublishAsDraft; off by default.
 */
async function etsyPublishAsDraft(db, uid) {
  try {
    const snap = await db.collection("users").doc(uid).collection("sellingSettings").doc("default").get();
    return snap.exists && snap.data()?.etsyPublishAsDraft === true;
  } catch (e) {
    console.warn(`[etsy] could not read etsyPublishAsDraft: ${e.message}`);
    return false;
  }
}

// Core create-listing logic, shared by the `etsyCreateListing` callable and
// any other server-side caller (e.g. cross_post.js's rule-driven cross-post)
// that needs to post to Etsy without going through another Cloud Function
// over HTTP. Assumes `uid` is already authenticated and `data` already
// contract-validated (or, for an internal caller, just `{ productId }`) —
// mirrors the `recordSale` / `recordSaleCore` split in sales.js.
async function etsyCreateListingCore(uid, data) {
  const db = admin.firestore();
  const product = await loadOwnedProduct(db, uid, data.productId);
  if (!product) throw new HttpsError("not-found", "Product not found.");
  const ref = db.collection("products").doc(data.productId);

  if (product.crossPostStatus?.etsy === "active" && etsyIdOf(product)) {
    return { success: true, listingId: String(etsyIdOf(product)) };
  }

  const draftOnly = data.draftOnly ?? await etsyPublishAsDraft(db, uid);
  await ref.set({ crossPostStatus: { etsy: "pending" } }, { merge: true });
  try {
    const auth = await getActiveEtsyToken(uid);
    const { shopId } = auth;

    const price = resolveListingPrice(product);
    const readinessStateId = await firstReadinessStateId(shopId, auth);

    // Too many variants for one Etsy listing → several listings.
    const splitPlan = planForProduct(product, data.productId, priceAmount(price));
    if (splitPlan) {
      const listings = await syncEtsyGroups({ ref, product, productId: data.productId, plan: splitPlan, auth, price, readinessStateId, data, draftOnly });
      return { success: true, listingId: listings[0].listingId, listings: [...listings], partial: !!listings.partial, ...(draftOnly ? { draft: true } : {}) };
    }

    // A previous attempt may have created the Etsy draft and then failed on photos
    // or publish: reuse it instead of leaving a second orphan draft in the shop.
    let etsyListingId = await reusableEtsyDraft(product, auth);
    if (!etsyListingId) {
      etsyListingId = await createEtsyDraft(product, data, auth, { price, readinessStateId });
      // Remember the draft right away so a failure below is resumable.
      await ref.set({ etsyListingId, crossPostListingIds: { etsy: etsyListingId } }, { merge: true });
    }

    const images = galleryPhotos(product, ETSY_MAX_IMAGES);
    const imageIds = new Map();
    const uploaded = images.length ? await uploadListingImages(shopId, etsyListingId, images, auth, imageIds) : 0;

    const variants = inEditorOrder(product, (platformView(product).variants || []).filter((v) => v.active !== false));
    if (variants.length > 1) {
      try {
        const inv = await etsyReq("PUT", `/v3/application/listings/${etsyListingId}/inventory`,
          { ...auth, body: buildEtsyInventoryPayload(variants, priceAmount(price), readinessStateId, { sharedQuantity: sharedPoolQuantity(product) }) });
        // Draft mode exists to see what Etsy accepts, so a rejection must show.
        if (draftOnly && inv.status !== 200) throw new Error(`Etsy inventory rejected (${inv.status}): ${etsyErrorText(inv.data)}`);
        if (inv.status === 200) await attachEtsyVariationImages({ ...auth, shopId }, etsyListingId, product, imageIds);
      } catch (e) {
        if (draftOnly) throw e;
        console.warn(`[etsyCreateListing] inventory update failed: ${e.message}`);
      }
    }

    // Publish: drafts need ≥1 image before Etsy will accept state=active.
    if (uploaded < 1) {
      throw new HttpsError("failed-precondition", `Etsy draft ${etsyListingId} created but no photo uploaded — Etsy needs at least one photo to publish.`);
    }
    if (!draftOnly) {
      const pub = await etsyReq("PATCH", `/v3/application/shops/${shopId}/listings/${etsyListingId}`,
        { ...auth, body: { state: "active" } });
      if (pub.status !== 200) {
        throw new Error(`Etsy publish failed (${pub.status}): ${JSON.stringify(pub.data)}`);
      }
    }

    await ref.set({
      crossPostStatus: { etsy: draftOnly ? "draft" : "active" },
      crossPostListingIds: { etsy: etsyListingId },
      etsyListingId,
      etsyListingUrl: `https://www.etsy.com/listing/${etsyListingId}`,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });

    return { success: true, listingId: etsyListingId, ...(draftOnly ? { draft: true } : {}) };
  } catch (err) {
    await ref.set({ crossPostStatus: { etsy: "failed" } }, { merge: true });
    if (err instanceof HttpsError) throw err;
    console.error(`[etsyCreateListing] ${data.productId}: ${err.stack || err.message}`);
    throw new HttpsError("internal", `Etsy listing failed: ${err.message}`);
  }
}

/** Etsy's error body as one readable line (it is either {error} or an array of {message}). */
function etsyErrorText(body) {
  if (!body) return "";
  if (typeof body === "string") return body;
  if (Array.isArray(body)) return body.map((e) => e?.message || JSON.stringify(e)).join("; ");
  return body.error || body.message || JSON.stringify(body);
}

/** The product's remembered Etsy listing id when it is still a draft on Etsy (a
 *  create that failed after the draft existed), else null. */
async function reusableEtsyDraft(product, auth) {
  const id = etsyIdOf(product);
  if (!id || product.crossPostStatus?.etsy === "active") return null;
  const { status, data } = await etsyReq("GET", `/v3/application/listings/${id}`, auth);
  return status === 200 && data?.state === "draft" ? String(id) : null;
}

exports.etsyCreateListing = onCall(
  { timeoutSeconds: 120, memory: "512MiB" },
  validated("etsyCreateListing", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    return etsyCreateListingCore(uid, data);
  }),
);

exports.etsyUpdateListing = onCall(
  { timeoutSeconds: 60 },
  validated("etsyUpdateListing", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();
    const product = await loadOwnedProduct(db, uid, data.productId);
    if (!product) throw new HttpsError("not-found", "Product not found.");
    const etsyId = etsyIdOf(product);
    if (!etsyId) throw new HttpsError("failed-precondition", "No Etsy listing id on record.");

    const auth = await getActiveEtsyToken(uid);
    const price = resolveListingPrice(product);

    const updatePlan = planForProduct(product, data.productId, priceAmount(price));
    if (updatePlan) {
      const readiness = await firstReadinessStateId(auth.shopId, auth);
      await syncEtsyGroups({
        ref: db.collection("products").doc(data.productId), product, productId: data.productId,
        plan: updatePlan, auth, price, readinessStateId: readiness, data,
      });
      return { success: true };
    }

    const { status, data: res } = await etsyReq(
      "PATCH", `/v3/application/shops/${auth.shopId}/listings/${etsyId}`,
      { ...auth, body: {
        title: String(product.title || "").slice(0, 140),
        description: product.description || product.title || "",
        ...etsyItemDimensions(product),
      } },
    );

    if (status === 404) {
      await db.collection("products").doc(data.productId).set(
        { crossPostStatus: { etsy: "deleted" } }, { merge: true });
      throw new HttpsError("not-found", "Etsy listing not found — it may have been deleted.");
    }
    if (status !== 200) throw new HttpsError("internal", `Etsy update failed (${status}): ${etsyErrorText(res)}`);

    // Price and quantity live on the inventory resource, not the listing PATCH.
    const variants = inEditorOrder(product, (platformView(product).variants || []).filter((v) => v.active !== false));
    const readinessStateId = await firstReadinessStateId(auth.shopId, auth);
    const inventory = variants.length > 1
      ? buildEtsyInventoryPayload(variants, priceAmount(price), readinessStateId, { sharedQuantity: sharedPoolQuantity(product) })
      : singleOfferingInventory(price, productTotalQuantity(product), readinessStateId);
    const inv = await etsyReq("PUT", `/v3/application/listings/${etsyId}/inventory`, { ...auth, body: inventory });
    if (inv.status !== 200) throw new HttpsError("internal", `Etsy price/quantity update failed (${inv.status}): ${etsyErrorText(inv.data)}`);
    await db.collection("products").doc(data.productId).set(
      { updatedAt: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
    return { success: true };
  }),
);

exports.etsyDeleteListing = onCall(
  { timeoutSeconds: 30 },
  validated("etsyDeleteListing", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();
    const product = await loadOwnedProduct(db, uid, data.productId);
    if (!product) throw new HttpsError("not-found", "Product not found.");
    const etsyId = etsyIdOf(product);
    if (!etsyId) return { success: true };

    const auth = await getActiveEtsyToken(uid);
    // An active listing is deactivated (Etsy keeps it as inactive, no fee to
    // re-activate). A draft cannot be deactivated; it is deleted outright, which
    // needs the `listings_d` scope (connections made before 2026-10-21 lack it —
    // the draft then stays in the shop's Drafts and is logged).
    // A split product has several listings; take every one down.
    const ids = etsyListingsOf(product).length
      ? etsyListingsOf(product).map((g) => String(g.listingId))
      : [String(etsyId)];
    for (const id of ids) await deactivateEtsyListing(auth, id);

    await db.collection("products").doc(data.productId).set({
      crossPostStatus: { etsy: "" },
      crossPostListingIds: { etsy: admin.firestore.FieldValue.delete() },
      etsyListingId: admin.firestore.FieldValue.delete(),
      etsyListingUrl: admin.firestore.FieldValue.delete(),
      etsyListings: admin.firestore.FieldValue.delete(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    return { success: true };
  }),
);

exports.etsyCheckShopSetup = onCall(
  { timeoutSeconds: 60 },
  validated("etsyCheckShopSetup", async (_data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const auth = await getActiveEtsyToken(uid);
    const [shippingId, returnId] = await Promise.all([
      firstShippingProfileId(auth.shopId, auth),
      firstReturnPolicyId(auth.shopId, auth),
    ]);
    return { hasShippingProfile: shippingId !== null, hasReturnPolicy: returnId !== null };
  }),
);

exports.etsyPullSync = onCall(
  { memory: "512MiB", timeoutSeconds: 60 },
  validated("etsyPullSync", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();
    const product = await loadOwnedProduct(db, uid, data.productId);
    if (!product) throw new HttpsError("not-found", "Product not found.");
    const etsyId = etsyIdOf(product);
    if (!etsyId) throw new HttpsError("not-found", "No Etsy listing id on record.");

    const auth = await getActiveEtsyToken(uid);
    const { status, data: item } = await etsyReq("GET", `/v3/application/listings/${etsyId}`, auth);
    if (status !== 200) throw new HttpsError("not-found", `Etsy listing ${etsyId} not found (${status}).`);
    const extra = etsyListingsOf(product).slice(1);
    if (!extra.length) return etsyDriftDiff(product, item);
    // Split product: title from the first listing ("Part N of M" stripped),
    // quantity summed over every listing (each holds a share of the variants).
    const others = await Promise.all(extra.map((g) => etsyReq("GET", `/v3/application/listings/${g.listingId}`, auth)));
    const all = [item, ...others.filter((r) => r.status === 200).map((r) => r.data)];
    const quantity = all.reduce((n, l) => n + (typeof l.quantity === "number" ? l.quantity : 0), 0);
    return etsyDriftDiff(product, { ...item, title: stripGroupTitle(item.title), quantity: isSharedPoolQty(product) ? item.quantity : quantity });
  }),
);

exports.etsyImportPullSync = onCall(
  { memory: "512MiB", timeoutSeconds: 30 },
  validated("etsyImportPullSync", async (data, request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const db = admin.firestore();
    await loadOwnedProduct(db, uid, data.productId); // ownership check
    const updates = etsyImportUpdates(data.fields);
    updates.updatedAt = admin.firestore.FieldValue.serverTimestamp();
    await db.collection("products").doc(data.productId).set(updates, { merge: true });
    return { success: true };
  }),
);

exports.getEtsyCategories = onCall(
  { timeoutSeconds: 60 },
  validated("getEtsyCategories", async (_data, request) => {
    if (!request.auth?.uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const auth = await getActiveEtsyToken(request.auth.uid);
    return { categories: await getTaxonomyLeafNodes(auth.clientId) };
  }),
);

exports.suggestEtsyCategory = onCall(
  { timeoutSeconds: 60 },
  validated("suggestEtsyCategory", async (data, request) => {
    if (!request.auth?.uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const auth = await getActiveEtsyToken(request.auth.uid);
    const nodes = await getTaxonomyLeafNodes(auth.clientId);
    const taxonomyId = matchEtsyTaxonomyId(nodes, data.title, data.category);
    return { taxonomyId, taxonomyName: nodes.find((n) => n.id === taxonomyId)?.name || "Other" };
  }),
);

exports.getEtsyShippingProfiles = onCall(
  { timeoutSeconds: 60 },
  validated("getEtsyShippingProfiles", async (_data, request) => {
    if (!request.auth?.uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const auth = await getActiveEtsyToken(request.auth.uid);
    const { status, data } = await etsyReq("GET", `/v3/application/shops/${auth.shopId}/shipping-profiles`, auth);
    if (status !== 200) throw new HttpsError("internal", `Failed to fetch shipping profiles (${status}).`);
    return { profiles: (data.results || []).map((p) => ({ id: p.shipping_profile_id, title: p.title })) };
  }),
);

exports.getEtsyReturnPolicies = onCall(
  { timeoutSeconds: 60 },
  validated("getEtsyReturnPolicies", async (_data, request) => {
    if (!request.auth?.uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const auth = await getActiveEtsyToken(request.auth.uid);
    // `/policies/return`, same as firstReturnPolicyId; `/return-policies` 404s.
    const { status, data } = await etsyReq("GET", `/v3/application/shops/${auth.shopId}/policies/return`, auth);
    if (status !== 200) throw new HttpsError("internal", `Failed to fetch return policies (${status}).`);
    return {
      policies: (data.results || []).map((p) => ({
        id: p.return_policy_id,
        name: `${p.accepts_returns ? "Accepts" : "No"} returns / ${p.accepts_exchanges ? "Accepts" : "No"} exchanges`,
      })),
    };
  }),
);

exports._internal = {
  matchEtsyTaxonomyId, categoryWords, buildEtsyInventoryPayload, buildEtsyCreateBody, ETSY_MAX_PRODUCTS, etsyGroupLimit, planEtsyListings,
  etsyVariationImagesBody, attachEtsyVariationImages,
  etsyDriftDiff, etsyImportUpdates, productTotalQuantity, priceAmount, etsyIdOf,
  etsyCreateListingCore, syncEtsyGroups, planForProduct, etsyListingsOf,
  recentWhenMade, whenMadeFromEnumError, flattenTaxonomyLeaves, pickShippingProfile,
  pickReadinessState, etsyItemDimensions, singleOfferingInventory, etsyErrorText,
  ETSY_RESALE_DEFAULTS,
};
