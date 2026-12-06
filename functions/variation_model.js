"use strict";

/**
 * Variations and sub-variations: shape, price, stock and the view the platforms get.
 *
 * The first option is the VARIATION (Member, Item, Color), the second the
 * SUB-VARIATION (Size, Option). Fields on `products/{id}` (same names on web and
 * iOS, mock: Wonni Mocks › Variation photos v12):
 *
 *   priceVariesByVariant         false → every variant sells at `listingPrice`.
 *                                unset/true → per-variant prices (today's behavior).
 *   variationPrices              { "<variation value>": number } — a variation's price.
 *   priceVariesBySubVariation    false → a variant's own `price` is ignored and it
 *                                sells at its variation's price.
 *   quantityVariesBySubVariation false (with quantityVariesByVariant === true) →
 *                                one stock number per VARIATION: every variant under
 *                                it carries the same `quantity` ("3 hoodies, any
 *                                size"); a sale moves all of them together.
 *
 * Price of one variant: own price (when sub-variations vary) → its variation's
 * price → `listingPrice`.
 *
 * Shape (decided 2026-12-02 with the user):
 *   grid  every variation has the same sub-variations (Hanni/Hyein × S/M/L) — posts
 *         with BOTH dimensions everywhere; never flattened.
 *   menu  they differ, incl. a variation with none (Hoodie S/M/L + Keychain) —
 *         eBay, Etsy and TikTok can't express that, so it posts as ONE dimension
 *         "Hoodie - S", "Keychain".
 * Mercari is one listing per variant either way.
 */

const { isSharedPool } = require("./quantity_model");

const FLAT_JOIN = " - ";

const asText = (val) => (val == null ? "" : Array.isArray(val) ? val.map(String).join(", ") : String(val));

/** Option names in order: `product.options`, else the keys the variants use. */
function optionNames(product) {
  const fromOptions = (Array.isArray(product?.options) ? product.options : []).map((o) => o?.name).filter(Boolean);
  if (fromOptions.length) return fromOptions;
  const seen = [];
  for (const v of variantsOf(product)) {
    for (const k of Object.keys(v?.optionValues || {})) if (!seen.includes(k)) seen.push(k);
  }
  return seen;
}

function variantsOf(product) {
  return Array.isArray(product?.variants) ? product.variants : [];
}

/** A variant's value for one option name ("" when it has none). */
function valueOf(v, name) {
  if (!v || !name) return "";
  const direct = v.optionValues?.[name];
  if (direct != null && direct !== "") return asText(direct);
  const attr = (Array.isArray(v.attributes) ? v.attributes : []).find((a) => a?.name === name);
  return attr ? asText(attr.value) : "";
}

/** The variation (first option value) a variant belongs to. */
function variationOf(product, v) {
  return valueOf(v, optionNames(product)[0]);
}

/** "none" (no variants) | "single" (one option) | "grid" | "menu". Active variants only. */
function variationShape(product) {
  const active = variantsOf(product).filter((v) => v && v.active !== false);
  const names = optionNames(product);
  if (!active.length || !names.length) return "none";
  if (names.length < 2) return "single";
  const subsByVariation = new Map();
  for (const v of active) {
    const first = valueOf(v, names[0]);
    if (!subsByVariation.has(first)) subsByVariation.set(first, new Set());
    const second = valueOf(v, names[1]);
    if (second) subsByVariation.get(first).add(second);
  }
  const key = (set) => [...set].sort().join("\u0000");
  const sets = [...subsByVariation.values()].map(key);
  // No variant uses the second option at all: really a one-option product.
  if (sets.every((k) => k === "")) return "single";
  return sets.every((k) => k === sets[0]) ? "grid" : "menu";
}

const isMenu = (product) => variationShape(product) === "menu";

const positive = (x) => {
  const n = Number(x);
  return x != null && x !== "" && Number.isFinite(n) && n > 0 ? n : null;
};

/**
 * The price this variant sells at, or null = the listing price. Never throws;
 * callers resolve null with `resolveListingPrice` / `variantPriceOr`.
 */
function resolvedVariantPrice(product, v) {
  if (product?.priceVariesByVariant === false) return null;
  const ofVariation = positive(product?.variationPrices?.[variationOf(product, v)]);
  if (product?.priceVariesBySubVariation === false) return ofVariation;
  return positive(v?.price) ?? ofVariation;
}

/** One stock number per variation (see header). */
function isVariationPool(product) {
  return !isSharedPool(product)
    && product?.quantityVariesBySubVariation === false
    && optionNames(product).length >= 2;
}

/** Indexes of the variants that share `variantIndex`'s variation (itself included). */
function siblingIndexes(product, variantIndex) {
  const variants = variantsOf(product);
  const me = variants[variantIndex];
  if (!me) return [];
  const first = variationOf(product, me);
  return variants.map((v, i) => (v && variationOf(product, v) === first ? i : -1)).filter((i) => i >= 0);
}

/** The single option name a menu posts under: "Item - Option". */
function flatOptionName(product) {
  const [a, b] = optionNames(product);
  return b ? `${a}${FLAT_JOIN}${b}` : a;
}

/** "Hoodie - M", or "Keychain" for a variation with no sub-variation. */
function flatValue(product, v) {
  const [a, b] = optionNames(product);
  return [valueOf(v, a), valueOf(v, b)].filter(Boolean).join(FLAT_JOIN);
}

/**
 * The variant as eBay / Etsy / TikTok should see it: its resolved price (null =
 * listing price) and, for a menu, one flattened option value. Every other field
 * (SKUs, offer ids, group keys, quantity) is kept, so builders that read
 * pointers off it still work. NEVER write these back to the product doc.
 */
function platformVariant(product, v, menu = isMenu(product)) {
  if (!v) return v;
  const out = { ...v, price: resolvedVariantPrice(product, v) };
  if (menu) {
    const name = flatOptionName(product);
    const value = flatValue(product, v);
    out.optionValues = { [name]: value };
    out.attributes = [{ name, value }];
  }
  return out;
}

/**
 * A read-only copy of the product with platform-ready `options` and `variants`
 * (same order and length as the doc's, so indexes still line up). Use it to BUILD
 * payloads; keep using the real product for anything written back.
 */
/**
 * Sort key for a variant in the order the editor shows it: its variation's place in
 * `options[0].values`, then its sub-variation's in `options[1].values` (a value the
 * option list lacks goes after the listed ones). The variants array itself is in
 * creation order, which is not what the seller arranged.
 */
function variantOrderKey(product, v) {
  const opts = Array.isArray(product?.options) ? product.options : [];
  return optionNames(product).slice(0, 2).map((name) => {
    const list = (opts.find((o) => o?.name === name)?.values || []).map(asText);
    const at = list.indexOf(valueOf(v, name));
    return at === -1 ? list.length : at;
  });
}

/** Compare two variants by `variantOrderKey`; stable for equal keys. */
function compareVariantOrder(product, a, b) {
  const ka = variantOrderKey(product, a);
  const kb = variantOrderKey(product, b);
  for (let i = 0; i < Math.max(ka.length, kb.length); i++) {
    const d = (ka[i] ?? 0) - (kb[i] ?? 0);
    if (d) return d;
  }
  return 0;
}

/** Order `values` (already mapped/displayed) the way `rawOrder` lists them; unknowns keep their order, last. */
function orderValuesLike(values, rawOrder, mapValue = (x) => x) {
  const rank = new Map();
  (rawOrder || []).forEach((raw, i) => { const m = String(mapValue(raw)); if (!rank.has(m)) rank.set(m, i); });
  return values
    .map((val, i) => ({ val, i, r: rank.has(String(val)) ? rank.get(String(val)) : Infinity }))
    .sort((a, b) => a.r - b.r || a.i - b.i)
    .map((x) => x.val);
}

/**
 * `list` (variants, or wrappers via `pick`) sorted into editor order. Platform-view
 * variants are matched back to the doc's by id, since a menu's view values are
 * flattened ("Hoodie - S") and can't be ranked against `product.options`.
 */
function inEditorOrder(product, list, pick = (x) => x) {
  const byId = new Map(variantsOf(product).filter((v) => v?.id != null).map((v) => [v.id, v]));
  const orig = (x) => { const v = pick(x); return (v?.id != null && byId.get(v.id)) || v; };
  return list
    .map((x, i) => ({ x, i }))
    .sort((a, b) => compareVariantOrder(product, orig(a.x), orig(b.x)) || a.i - b.i)
    .map(({ x }) => x);
}

function platformView(product) {
  if (!product) return product;
  const variants = variantsOf(product);
  if (!variants.length) return product;
  const menu = isMenu(product);
  const viewVariants = variants.map((v) => platformVariant(product, v, menu));
  if (!menu) return { ...product, variants: viewVariants };
  // The flattened values in editor order ("Hoodie - S", "Hoodie - M", "Keychain").
  const ordered = variants
    .map((v, i) => ({ v, i }))
    .filter(({ v }) => v?.active !== false)
    .sort((a, b) => compareVariantOrder(product, a.v, b.v) || a.i - b.i);
  const values = [];
  for (const { i } of ordered) {
    const val = Object.values(viewVariants[i].optionValues)[0];
    if (val && !values.includes(val)) values.push(val);
  }
  return { ...product, options: [{ name: flatOptionName(product), values }], variants: viewVariants };
}

module.exports = {
  FLAT_JOIN,
  optionNames,
  valueOf,
  variationOf,
  variationShape,
  isMenu,
  resolvedVariantPrice,
  isVariationPool,
  siblingIndexes,
  flatOptionName,
  flatValue,
  platformVariant,
  platformView,
  variantOrderKey,
  compareVariantOrder,
  orderValuesLike,
  inEditorOrder,
};
