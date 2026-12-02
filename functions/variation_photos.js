"use strict";

/**
 * Which photos each variant shows on eBay / Etsy / TikTok (mock: Wonni Mocks ›
 * Variation photos v12).
 *
 * Every photo stays in the listing's photo list; `imageAssets[].variantTags`
 * ([{optionName, value}]) places it:
 *   no tag on the first option          → a listing (product) photo
 *   tagged [first = Hoodie]              → a VARIATION photo of Hoodie
 *   tagged [first = Hoodie, second = M]  → a SUB-VARIATION photo of Hoodie - M
 * Switches on `products/{id}` (unset = on):
 *   photosVaryByVariation    false → tags are ignored; every photo is a listing photo
 *   photosVaryBySubVariation false → sub-variation photos count as their variation's
 *
 * What the platforms can show (decided with the user 2026-12-02):
 *   grid  photos switch with the FIRST option; sub-variation photos are Mercari only.
 *   menu  posted flattened ("Hoodie - M"), so each item shows its own photos, or its
 *         variation's when it has none.
 * Gallery (the listing's main photos): listing photos first, then the first photo of
 * each variation, then the rest of the variation photos while there is room.
 * Mercari is per-variant and built on the phone (MercariVariantSplit), not here.
 */

const { listingImagesFor } = require("./platform_adapters");
const { optionNames, valueOf, variationShape, flatOptionName } = require("./variation_model");

/** The URL form listingImagesFor produces, so tags and photos compare equal. */
const normalizeUrl = (u) => listingImagesFor({ listingImages: [u] })[0] || "";

function tagsByUrl(product) {
  const map = new Map();
  for (const a of Array.isArray(product?.imageAssets) ? product.imageAssets : []) {
    if (!a || typeof a !== "object" || !a.url) continue;
    map.set(normalizeUrl(a.url), Array.isArray(a.variantTags) ? a.variantTags : []);
  }
  return map;
}

const SEP = "\u0000";

/**
 * Every listing photo sorted into listing / per-variation / per-sub-variation,
 * in listing order, with the product's switches applied.
 */
function photoGroups(product) {
  const all = listingImagesFor(product || {});
  const names = optionNames(product);
  const groups = { listing: [], byVariation: new Map(), bySub: new Map() };
  const add = (map, key, url) => { if (!map.has(key)) map.set(key, []); map.get(key).push(url); };
  const vary = product?.photosVaryByVariation !== false;
  const subVary = product?.photosVaryBySubVariation !== false;
  const tags = tagsByUrl(product);
  for (const url of all) {
    const t = vary && names.length ? tags.get(url) || [] : [];
    const first = t.find((x) => x?.optionName === names[0])?.value;
    const second = names[1] ? t.find((x) => x?.optionName === names[1])?.value : undefined;
    if (first == null || first === "") groups.listing.push(url);
    else if (second != null && second !== "" && subVary) add(groups.bySub, `${first}${SEP}${second}`, url);
    else add(groups.byVariation, String(first), url);
  }
  return groups;
}

const hasVariationPhotos = (g) => g.byVariation.size > 0 || g.bySub.size > 0;

/** The photos one variant shows on eBay / Etsy / TikTok ([] = the listing's). */
function variantPhotos(product, v, groups = photoGroups(product), shape = variationShape(product)) {
  const names = optionNames(product);
  const first = valueOf(v, names[0]);
  const own = groups.byVariation.get(first) || [];
  if (shape === "menu") {
    const sub = groups.bySub.get(`${first}${SEP}${valueOf(v, names[1])}`) || [];
    return sub.length ? sub : own;
  }
  return own;
}

/**
 * The option the platforms switch photos on, or null when nothing varies:
 * the first option for a grid / one-option product, the flattened one for a menu.
 */
function imageVariesBy(product, groups = photoGroups(product)) {
  if (!hasVariationPhotos(groups)) return null;
  const shape = variationShape(product);
  if (shape === "menu") return flatOptionName(product);
  if (shape === "grid" || shape === "single") return optionNames(product)[0];
  return null;
}

/**
 * One entry per photo "unit" the platform shows: a variation for a grid, an item
 * ("Hoodie - M") for a menu. `key` is the value the platform sees for that unit.
 */
function photoUnits(product, groups = photoGroups(product)) {
  const shape = variationShape(product);
  const names = optionNames(product);
  const units = [];
  const seen = new Set();
  for (const v of Array.isArray(product?.variants) ? product.variants : []) {
    if (!v || v.active === false) continue;
    const first = valueOf(v, names[0]);
    const key = shape === "menu" ? [first, valueOf(v, names[1])].filter(Boolean).join(" - ") : first;
    if (!key || seen.has(key)) continue;
    seen.add(key);
    units.push({ key, photos: variantPhotos(product, v, groups, shape) });
  }
  return units;
}

/** The listing's main photos: listing photos, one per unit, then the rest. */
function galleryPhotos(product, limit, groups = photoGroups(product)) {
  if (!hasVariationPhotos(groups)) return listingImagesFor(product || {}, limit);
  const units = photoUnits(product, groups);
  const out = [];
  const push = (u) => { if (u && !out.includes(u)) out.push(u); };
  groups.listing.forEach(push);
  units.forEach((u) => push(u.photos[0]));
  units.forEach((u) => u.photos.slice(1).forEach(push));
  return typeof limit === "number" ? out.slice(0, limit) : out;
}

module.exports = {
  normalizeUrl, photoGroups, hasVariationPhotos, variantPhotos, imageVariesBy, photoUnits, galleryPhotos,
};
