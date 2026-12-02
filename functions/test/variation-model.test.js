"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const vm = require("../variation_model");

const v = (id, first, second, extra = {}) => ({
  id, sku: `s-${id}`, active: true, quantity: 3,
  optionValues: second ? { Item: first, Size: second } : { Item: first },
  ...extra,
});

// Listing 1 (user's example): Hoodie S/M/L + Keychain with no size.
const menu = () => ({
  listingPrice: 30,
  options: [{ name: "Item", values: ["Hoodie", "Keychain"] }, { name: "Size", values: ["S", "M", "L"] }],
  variants: [v("h-s", "Hoodie", "S"), v("h-m", "Hoodie", "M"), v("h-l", "Hoodie", "L"), v("k", "Keychain", null)],
});

// Listing 2: T-shirt, Hanni/Hyein × S/M/L.
const grid = () => ({
  listingPrice: 30,
  options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M", "L"] }],
  variants: ["Hanni", "Hyein"].flatMap((m) => ["S", "M", "L"].map((s) => ({
    id: `${m}-${s}`, sku: `${m}${s}`, active: true, quantity: 2, optionValues: { Member: m, Size: s },
  }))),
});

test("shape: same sizes under every variation is a grid", () => {
  assert.equal(vm.variationShape(grid()), "grid");
});

test("shape: a variation with no sub-variation makes it a menu", () => {
  assert.equal(vm.variationShape(menu()), "menu");
});

test("shape: different sub-variations per variation is a menu", () => {
  const p = grid();
  p.variants = p.variants.filter((x) => x.id !== "Hyein-L");
  assert.equal(vm.variationShape(p), "menu");
});

test("shape: an inactive variant does not count", () => {
  const p = grid();
  p.variants.find((x) => x.id === "Hyein-L").active = false;
  assert.equal(vm.variationShape(p), "menu");
  const q = menu();
  q.variants.find((x) => x.id === "k").active = false;
  assert.equal(vm.variationShape(q), "grid");
});

test("shape: one option, or none", () => {
  assert.equal(vm.variationShape({ options: [{ name: "Size" }], variants: [{ optionValues: { Size: "S" } }] }), "single");
  assert.equal(vm.variationShape({ variants: [] }), "none");
});

test("platform view: a menu posts as one dimension, 'Hoodie - S' … 'Keychain'", () => {
  const view = vm.platformView(menu());
  assert.deepEqual(view.options, [{ name: "Item - Size", values: ["Hoodie - S", "Hoodie - M", "Hoodie - L", "Keychain"] }]);
  assert.deepEqual(view.variants.map((x) => x.optionValues), [
    { "Item - Size": "Hoodie - S" }, { "Item - Size": "Hoodie - M" }, { "Item - Size": "Hoodie - L" }, { "Item - Size": "Keychain" },
  ]);
  assert.deepEqual(view.variants[3].attributes, [{ name: "Item - Size", value: "Keychain" }]);
});

test("regression: a grid keeps both dimensions (never flattened)", () => {
  const p = grid();
  const view = vm.platformView(p);
  assert.deepEqual(view.options, p.options);
  assert.deepEqual(view.variants.map((x) => x.optionValues), p.variants.map((x) => x.optionValues));
});

test("platform view keeps order, length and pointers, and never touches the doc", () => {
  const p = menu();
  p.variants[1].ebayOfferId = "OFF-1";
  const before = JSON.stringify(p);
  const view = vm.platformView(p);
  assert.equal(view.variants.length, 4);
  assert.equal(view.variants[1].ebayOfferId, "OFF-1");
  assert.equal(view.variants[1].sku, "s-h-m");
  assert.equal(JSON.stringify(p), before);
});

test("price: own price, then the variation's, then the listing's (null)", () => {
  const p = menu();
  p.variationPrices = { Hoodie: 55, Keychain: 12 };
  p.variants[2].price = 58;
  assert.deepEqual(p.variants.map((x) => vm.resolvedVariantPrice(p, x)), [55, 55, 58, 12]);
  delete p.variationPrices.Keychain;
  assert.equal(vm.resolvedVariantPrice(p, p.variants[3]), null);
});

test("price: sub-variations not varying ignore a size's own price", () => {
  const p = menu();
  p.variationPrices = { Hoodie: 55 };
  p.variants[2].price = 58;
  p.priceVariesBySubVariation = false;
  assert.equal(vm.resolvedVariantPrice(p, p.variants[2]), 55);
});

test("price: variations not varying = the listing price for everyone", () => {
  const p = menu();
  p.variationPrices = { Hoodie: 55 };
  p.variants[2].price = 58;
  p.priceVariesByVariant = false;
  assert.ok(p.variants.every((x) => vm.resolvedVariantPrice(p, x) === null));
});

test("price: blank, zero and junk prices fall through", () => {
  const p = menu();
  p.variationPrices = { Hoodie: 0 };
  p.variants[0].price = "";
  assert.equal(vm.resolvedVariantPrice(p, p.variants[0]), null);
  p.variants[0].price = "abc";
  assert.equal(vm.resolvedVariantPrice(p, p.variants[0]), null);
});

test("platform view carries the resolved price", () => {
  const p = grid();
  p.variationPrices = { Hyein: 32 };
  const view = vm.platformView(p);
  assert.deepEqual(view.variants.map((x) => x.price), [null, null, null, 32, 32, 32]);
});

test("variation pool only with per-variant quantities and sub-variations not varying", () => {
  const p = grid();
  assert.equal(vm.isVariationPool(p), false); // unset = shared pool for the whole product
  p.quantityVariesByVariant = true;
  assert.equal(vm.isVariationPool(p), false);
  p.quantityVariesBySubVariation = false;
  assert.equal(vm.isVariationPool(p), true);
  p.quantityVariesByVariant = false;
  assert.equal(vm.isVariationPool(p), false);
});

test("siblings: every variant under the same variation", () => {
  const p = grid();
  assert.deepEqual(vm.siblingIndexes(p, 4), [3, 4, 5]);
  assert.deepEqual(vm.siblingIndexes(menu(), 3), [3]);
  assert.deepEqual(vm.siblingIndexes(p, 99), []);
});

test("option names fall back to the variants' keys", () => {
  const p = grid();
  delete p.options;
  assert.deepEqual(vm.optionNames(p), ["Member", "Size"]);
  assert.equal(vm.variationShape(p), "grid");
});

test("Etsy: a menu is one property with 'Hoodie - S' … 'Keychain' and no switched-off fillers", () => {
  const { buildEtsyInventoryPayload } = require("../etsy_inventory");
  const p = menu();
  p.variationPrices = { Hoodie: 55, Keychain: 12 };
  const body = buildEtsyInventoryPayload(vm.platformView(p).variants, 30, null, { sharedQuantity: null });
  assert.equal(body.products.length, 4);
  assert.ok(body.products.every((x) => x.property_values.length === 1 && x.property_values[0].property_name === "Item - Size"));
  assert.deepEqual(body.products.map((x) => x.property_values[0].values[0]), ["Hoodie - S", "Hoodie - M", "Hoodie - L", "Keychain"]);
  assert.deepEqual(body.products.map((x) => x.offerings[0].price), [55, 55, 55, 12]);
  assert.ok(body.products.every((x) => x.offerings[0].is_enabled));
});

test("Etsy: a grid keeps two properties", () => {
  const { buildEtsyInventoryPayload } = require("../etsy_inventory");
  const body = buildEtsyInventoryPayload(vm.platformView(grid()).variants, 30, null, {});
  assert.equal(body.products.length, 6);
  assert.ok(body.products.every((x) => x.property_values.length === 2));
});
