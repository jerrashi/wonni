/**
 * etsy.test.js — pure logic of the Etsy CRUD port (contracts/etsy.js impl in
 * etsy_listing.js). The Etsy HTTP layer isn't injectable, so the callables need
 * an emulator / manual smoke; covered here: taxonomy matching, inventory +
 * create payload builders, drift diff (rebased on products/), field import.
 */

"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { _internal } = require("../etsy_listing");
const { RequestSchemas } = require("../contracts");

const {
  matchEtsyTaxonomyId, buildEtsyInventoryPayload, buildEtsyCreateBody,
  etsyDriftDiff, etsyImportUpdates, productTotalQuantity, priceAmount, etsyIdOf,
} = _internal;

const FALLBACK = 69150398;
const NODES = [
  { id: 1, name: "Clothing > Men's Clothing > Shirts & Tees" },
  { id: 2, name: "Accessories > Keychains & Lanyards" },
  { id: 3, name: "Electronics & Accessories > Headphones" },
];

// ── taxonomy match ─────────────────────────────────────────────────────────

test("matchEtsyTaxonomyId: falls back when there are no nodes / no signal", () => {
  assert.equal(matchEtsyTaxonomyId([], "x", "y"), FALLBACK);
  assert.equal(matchEtsyTaxonomyId(NODES, "", ""), FALLBACK);
});

test("matchEtsyTaxonomyId: leaf segment of the category path dominates", () => {
  assert.equal(matchEtsyTaxonomyId(NODES, "Cool band merch", "Music > Merch > Headphones"), 3);
  assert.equal(matchEtsyTaxonomyId(NODES, "Photocard holder", "Accessories > Keychains"), 2);
});

// ── inventory payload ──────────────────────────────────────────────────────

test("buildEtsyInventoryPayload: optionValues → property_values, price override, qty", () => {
  const { products } = buildEtsyInventoryPayload([
    { sku: "TEE-S", quantity: 3, optionValues: { Size: "S" } },
    { sku: "TEE-M", quantity: 0, price: 25, optionValues: { Size: "M" } },
  ], 18);
  assert.equal(products[0].sku, "TEE-S");
  assert.deepEqual(products[0].property_values[0], { property_id: 513, property_name: "Size", scale_id: null, value_ids: [], values: ["S"] });
  assert.equal(products[0].offerings[0].price, 18, "no override → base price");
  assert.equal(products[0].offerings[0].quantity, 3);
  assert.equal(products[1].offerings[0].price, 25, "variant price override wins");
  assert.equal(products[1].offerings[0].quantity, 0);
});

test("buildEtsyInventoryPayload: falls back to a 'Regular' Size property when a variant has no options", () => {
  const { products } = buildEtsyInventoryPayload([{ sku: "X", quantity: 1 }], 10);
  assert.deepEqual(products[0].property_values, [{ property_id: 513, property_name: "Size", scale_id: null, value_ids: [], values: ["Regular"] }]);
});

test("buildEtsyInventoryPayload: enforces Etsy's $0.20 price floor", () => {
  const { products } = buildEtsyInventoryPayload([{ sku: "X", quantity: 1, price: 0.05 }], 0.05);
  assert.equal(products[0].offerings[0].price, 0.2);
});

// ── create body ────────────────────────────────────────────────────────────

test("buildEtsyCreateBody: truncates the title, floors the price, carries setup ids", () => {
  const body = buildEtsyCreateBody(
    { title: "T".repeat(200), description: "" },
    { taxonomyId: 5, whenMade: "2020_2024", whoMade: "someone_else", price: 0.1, quantity: 4, shippingProfileId: 99, returnPolicyId: 77 },
  );
  assert.equal(body.title.length, 140);
  assert.equal(body.price, 0.2);
  assert.equal(body.quantity, 4);
  assert.equal(body.state, undefined, "Etsy creates drafts only; state is set by a follow-up PATCH");
  assert.equal(body.type, "physical");
  assert.equal(body.readiness_state_id, undefined, "omitted when the shop has no processing profile");
  assert.equal(body.shipping_profile_id, 99);
  assert.equal(body.return_policy_id, 77);
  assert.equal(body.description, body.title, "empty description falls back to the title");
});

test("buildEtsyCreateBody / inventory: carry readiness_state_id when the shop has one", () => {
  const body = buildEtsyCreateBody({ title: "T" }, { taxonomyId: 5, whenMade: "x", whoMade: "y", price: 5, quantity: 1, shippingProfileId: 1, returnPolicyId: 2, readinessStateId: 42 });
  assert.equal(body.readiness_state_id, 42);
  const { products } = buildEtsyInventoryPayload([{ sku: "X", quantity: 1 }], 5, 42);
  assert.equal(products[0].offerings[0].readiness_state_id, 42);
});

// ── quantity + drift ───────────────────────────────────────────────────────

test("productTotalQuantity: sums variants, else product.quantity, else 1", () => {
  assert.equal(productTotalQuantity({ quantityVariesByVariant: true, variants: [{ quantity: 2 }, { quantity: 3 }] }), 5);
  assert.equal(productTotalQuantity({ quantity: 7 }), 7);
  assert.equal(productTotalQuantity({}), 1);
});

test("etsyDriftDiff: reports title/price/quantity drift against the product doc", () => {
  const product = { title: "Wonni Title", listingPrice: 20, quantity: 2, crossPostStatus: { etsy: "active" } };
  const r = etsyDriftDiff(product, {
    listing_id: 555, title: "Etsy Title", state: "active",
    price: { amount: 2500, divisor: 100 }, quantity: 5,
  });
  assert.equal(r.hasDrift, true);
  assert.deepEqual(r.diff.map((d) => d.key), ["title", "price", "quantity"]);
  assert.equal(r.diff[1].value, 25);
  assert.equal(r.etsyData.listingId, "555");
  assert.equal(r.wonniData.quantity, 2);
});

test("etsyDriftDiff: no drift when everything matches (variant qty summed)", () => {
  const product = { title: "Same", listingPrice: 12, quantityVariesByVariant: true, variants: [{ quantity: 1 }, { quantity: 2 }] };
  const r = etsyDriftDiff(product, {
    listing_id: 1, title: "Same", state: "active", price: { amount: 1200, divisor: 100 }, quantity: 3,
  });
  assert.equal(r.hasDrift, false);
  assert.deepEqual(r.diff, []);
});

test("etsyImportUpdates: maps known fields, ignores nulls and bad types", () => {
  assert.deepEqual(
    etsyImportUpdates({ title: "New", price: 9.5, quantity: 4 }),
    { title: "New", listingPrice: 9.5, quantity: 4 },
  );
  assert.deepEqual(etsyImportUpdates({ title: null, price: "10" }), {});
});

test("priceAmount: floor + 2dp rounding", () => {
  assert.equal(priceAmount(19.999), 20);
  assert.equal(priceAmount(0), 0.2);
});

test("etsyIdOf: prefers crossPostListingIds.etsy, then etsyListingId", () => {
  assert.equal(etsyIdOf({ crossPostListingIds: { etsy: "111" }, etsyListingId: "222" }), "111");
  assert.equal(etsyIdOf({ etsyListingId: "222" }), "222");
  assert.equal(etsyIdOf({}), null);
});

// ── contract envelope ──────────────────────────────────────────────────────

test("etsy contracts: productId required; legacy credentialSet accepted & ignored", () => {
  const create = RequestSchemas.etsyCreateListing;
  assert.equal(create.safeParse({ productId: "p1", credentialSet: "web" }).success, true);
  assert.equal(create.safeParse({ credentialSet: "web" }).success, false);
  const parsed = create.parse({ productId: "p1", credentialSet: "web", taxonomyId: 42 });
  assert.equal(parsed.taxonomyId, 42);
});

// ── 2026-10-21 live-verified rules (see CLAUDE.md "Etsy posting") ─────────────

const {
  recentWhenMade, whenMadeFromEnumError, flattenTaxonomyLeaves, pickShippingProfile,
  pickReadinessState, etsyItemDimensions, singleOfferingInventory, etsyErrorText,
} = _internal;

test("when_made: the recent bucket follows the current year and can be read off Etsy's enum error", () => {
  assert.equal(recentWhenMade(new Date("2026-03-01T00:00:00Z")), "2020_2026");
  assert.equal(recentWhenMade(new Date("2027-01-02T00:00:00Z")), "2020_2027");
  assert.equal(
    whenMadeFromEnumError("Invalid value (2020_2024) for enum(made_to_order, 2020_2026, 2010_2019, 2007_2009)"),
    "2020_2026",
  );
  assert.equal(whenMadeFromEnumError("Oh dear, you cannot sell this item on Etsy."), null);
  assert.equal(whenMadeFromEnumError(undefined), null);
});

test("buildEtsyCreateBody: resale defaults, dimensions, optional return policy", () => {
  const body = buildEtsyCreateBody(
    { title: "Card", description: "d", weightLbs: 0.0625, lengthIn: 3.4, widthIn: 2.1, heightIn: 0.01 },
    { taxonomyId: 103, price: 30, quantity: 1, shippingProfileId: 5, returnPolicyId: null, readinessStateId: 9 },
  );
  assert.equal(body.who_made, "someone_else");
  assert.equal(body.when_made, recentWhenMade());
  assert.equal(body.is_supply, true, "a recent item by someone else is only accepted as a supply");
  assert.equal("return_policy_id" in body, false, "no policy → field omitted, not null");
  assert.equal(body.readiness_state_id, 9);
  assert.deepEqual(
    [body.item_weight, body.item_weight_unit, body.item_length, body.item_width, body.item_height, body.item_dimensions_unit],
    [1, "oz", 3.4, 2.1, 0.01, "in"],
  );
  const overridden = buildEtsyCreateBody({ title: "Vase" }, {
    taxonomyId: 1, price: 10, quantity: 1, shippingProfileId: 5, whoMade: "i_did", whenMade: "2010_2019", isSupply: false,
  });
  assert.deepEqual([overridden.who_made, overridden.when_made, overridden.is_supply], ["i_did", "2010_2019", false]);
});

test("etsyItemDimensions: lbs + oz in ounces, 6 oz default, dimensions only when complete", () => {
  assert.deepEqual(etsyItemDimensions({ weightLbs: 1, weightOz: 8 }), { item_weight: 24, item_weight_unit: "oz" });
  assert.deepEqual(etsyItemDimensions({}), { item_weight: 6, item_weight_unit: "oz" });
  assert.deepEqual(etsyItemDimensions({ weightLbs: "x", lengthIn: 4, widthIn: 3 }), { item_weight: 6, item_weight_unit: "oz" });
});

test("flattenTaxonomyLeaves: walks the tree and names leaves by their full path", () => {
  const tree = [
    { id: 1, name: "Paper & Party Supplies", children: [
      { id: 2, name: "Paper", children: [{ id: 3, name: "Stickers", children: [] }, { id: 4, name: "Cards" }] },
    ] },
    { id: 5, name: "Accessories", children: [] },
  ];
  assert.deepEqual(flattenTaxonomyLeaves(tree), [
    { id: 3, name: "Paper & Party Supplies > Paper > Stickers" },
    { id: 4, name: "Paper & Party Supplies > Paper > Cards" },
    { id: 5, name: "Accessories" },
  ]);
  assert.equal(matchEtsyTaxonomyId(flattenTaxonomyLeaves(tree), "Photocard", "Collectibles > Cards"), 4);
});

test("pickShippingProfile / pickReadinessState: skip pre-orders, prefer ready_to_ship", () => {
  const profiles = [{ shipping_profile_id: 1, title: "Pre-Orders" }, { shipping_profile_id: 2, title: "USPS Priority Mail" }];
  assert.equal(pickShippingProfile(profiles).shipping_profile_id, 2);
  assert.equal(pickShippingProfile([profiles[0]]).shipping_profile_id, 1, "only a pre-order profile → still used");
  assert.equal(pickShippingProfile([]), null);
  const states = [{ readiness_state_id: 7, readiness_state: "made_to_order" }, { readiness_state_id: 8, readiness_state: "ready_to_ship" }];
  assert.equal(pickReadinessState(states).readiness_state_id, 8);
  assert.equal(pickReadinessState([states[0]]).readiness_state_id, 7);
  assert.equal(pickReadinessState(undefined), null);
});

test("singleOfferingInventory: one property-less product carrying price + quantity", () => {
  const inv = singleOfferingInventory(12.5, 3, 8);
  assert.equal(inv.products.length, 1);
  assert.deepEqual(inv.products[0].property_values, []);
  assert.deepEqual(inv.products[0].offerings[0], { price: 12.5, quantity: 3, is_enabled: true, readiness_state_id: 8 });
  assert.deepEqual(singleOfferingInventory(0.05, -1).products[0].offerings[0], { price: 0.2, quantity: 1, is_enabled: true });
});

test("etsyErrorText: reads both Etsy error shapes", () => {
  assert.equal(etsyErrorText({ error: "Invalid value" }), "Invalid value");
  assert.equal(etsyErrorText([{ path: "/marketplace", message: "Oh dear" }]), "Oh dear");
  assert.equal(etsyErrorText(null), "");
});

// ── shared quantity pool (quantityVariesByVariant === false) ───────────────

test("regression: shared pool — productTotalQuantity is the master number, not the variant sum", () => {
  const p = { quantity: 2, quantityVariesByVariant: false, variants: [{ quantity: 2 }, { quantity: 2 }, { quantity: 2 }] };
  assert.equal(productTotalQuantity(p), 2);
  assert.equal(productTotalQuantity({ ...p, quantity: 0 }), 0);
});

test("shared pool: unset is the DEFAULT (shared); only an explicit true keeps the per-variant sum", () => {
  const vs = [{ quantity: 2 }, { quantity: 3 }];
  assert.equal(productTotalQuantity({ quantity: 9, variants: vs }), 9);
  assert.equal(productTotalQuantity({ quantity: 9, quantityVariesByVariant: true, variants: vs }), 5);
});

test("regression: shared pool — every variant offering gets the master quantity", () => {
  const variants = [{ sku: "A", quantity: 7, name: "S" }, { sku: "B", quantity: 1, name: "M" }];
  const { products } = buildEtsyInventoryPayload(variants, 10, null, { sharedQuantity: 2 });
  assert.deepEqual(products.map((p) => p.offerings[0].quantity), [2, 2]);
  const per = buildEtsyInventoryPayload(variants, 10, null);
  assert.deepEqual(per.products.map((p) => p.offerings[0].quantity), [7, 1]);
});

test("shared pool at 0 sends 0 to every offering (not the default 1)", () => {
  const { products } = buildEtsyInventoryPayload([{ sku: "A", quantity: 5 }], 10, null, { sharedQuantity: 0 });
  assert.equal(products[0].offerings[0].quantity, 0);
});

// ── *_on_property + property ids + Etsy's product-count limits (2026-11-11) ──

const grid = (a, b, fn = () => ({})) => {
  const out = [];
  for (let i = 0; i < a; i++) for (let j = 0; j < b; j++) out.push({ optionValues: { Series: `S${i}`, Issue: `#${j}` }, quantity: 1, ...fn(i, j) });
  return out;
};

test("regression: differing prices/quantities/SKUs are declared on ALL properties (empty arrays flatten them)", () => {
  const r = buildEtsyInventoryPayload([
    { sku: "A", quantity: 3, price: 10, optionValues: { Size: "S", Color: "Red" } },
    { sku: "B", quantity: 1, price: 12, optionValues: { Size: "M", Color: "Red" } },
  ], 10);
  assert.deepEqual(r.price_on_property, [513, 514]);
  assert.deepEqual(r.quantity_on_property, [513, 514]);
  assert.deepEqual(r.sku_on_property, [513, 514]);
  assert.deepEqual(r.readiness_state_on_property, []);
  assert.deepEqual(r.products[0].property_values.map((p) => p.property_id), [513, 514]);
});

test("shared pool at one price with no SKUs: nothing varies, all three stay empty (4,900-product mode)", () => {
  const r = buildEtsyInventoryPayload(grid(10, 10), 10, null, { sharedQuantity: 5 });
  assert.deepEqual([r.price_on_property, r.quantity_on_property, r.sku_on_property], [[], [], []]);
  assert.equal(r.products.length, 100);
  assert.equal(r.products[0].sku, undefined, "no invented SKU_n");
});

test("only price varies → only price_on_property is set", () => {
  const r = buildEtsyInventoryPayload(grid(2, 2, (i) => ({ price: 10 + i })), 10, null, { sharedQuantity: 1 });
  assert.deepEqual(r.price_on_property, [513, 514]);
  assert.deepEqual(r.quantity_on_property, []);
});

test("limits: 401 combinations that vary per combination is refused with the 400 explanation; the same grid with a shared qty passes", () => {
  const varying = grid(20, 21, (i, j) => ({ quantity: (i + j) % 3 }));
  assert.throws(() => buildEtsyInventoryPayload(varying, 10), /at most 400 variant combinations/);
  assert.doesNotThrow(() => buildEtsyInventoryPayload(varying, 10, null, { sharedQuantity: 2 }));
});

test("limits: one variation type holds at most 70; three types are refused (preview-only on Etsy)", () => {
  const one = Array.from({ length: 71 }, (_, i) => ({ optionValues: { Issue: `#${i}` }, quantity: 1 }));
  assert.throws(() => buildEtsyInventoryPayload(one, 10), /at most 70/);
  assert.throws(() => buildEtsyInventoryPayload([{ optionValues: { A: "1", B: "2", C: "3" } }], 10), /at most 2 variation types/);
});

test("regression: buildEtsyInventoryPayload adds every missing combination switched off (Etsy wants the full set)", () => {
  // A merch menu as two levels: hoodies in M / L, pickets per member.
  const v = (item, opt, extra = {}) => ({ optionValues: { Item: item, Option: opt }, quantity: 2, ...extra });
  const body = buildEtsyInventoryPayload([
    v("Hoodie", "M"), v("Hoodie", "L"), v("Image Picket", "Hanni"), v("Image Picket", "Hyein"),
  ], 30, null, { sharedQuantity: 2 });
  assert.equal(body.products.length, 8);
  const off = body.products.filter((p) => !p.offerings[0].is_enabled);
  assert.deepEqual(off.map((p) => p.property_values.map((x) => x.values[0]).join("/")).sort(),
    ["Hoodie/Hanni", "Hoodie/Hyein", "Image Picket/L", "Image Picket/M"]);
  // Price and quantity don't vary, so the fillers carry the same values.
  assert.ok(off.every((p) => p.offerings[0].price === 30 && p.offerings[0].quantity === 2));
  assert.deepEqual(body.quantity_on_property, []);
});

test("buildEtsyInventoryPayload: a full grid gets no fillers; varying quantity gives fillers 0", () => {
  const grid = buildEtsyInventoryPayload([
    { optionValues: { Color: "Black", Size: "M" }, quantity: 1 },
    { optionValues: { Color: "Black", Size: "L" }, quantity: 3 },
    { optionValues: { Color: "White", Size: "M" }, quantity: 1 },
  ], 20);
  const off = grid.products.filter((p) => !p.offerings[0].is_enabled);
  assert.equal(grid.products.length, 4);
  assert.equal(off.length, 1);
  assert.equal(off[0].offerings[0].quantity, 0);
  assert.equal(buildEtsyInventoryPayload([{ optionValues: { Size: "M" } }, { optionValues: { Size: "L" } }], 9).products.length, 2);
});
