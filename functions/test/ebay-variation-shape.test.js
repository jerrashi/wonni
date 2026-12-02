"use strict";
// eBay posting of grids vs menus (variation_model.js): a grid keeps both
// dimensions, a menu posts as one flattened dimension, offers carry the
// variation-aware price, and the doc keeps its real option values.
const { test } = require("node:test");
const assert = require("node:assert/strict");
process.env.EBAY_CLIENT_ID = "x";
process.env.EBAY_CLIENT_SECRET = "y";

// Swap the transport before ebay_listing.js destructures it.
const auth = require("../ebay_auth");
let log = [];
auth.ebayRequest = async (_uid, method, path, body) => {
  log.push({ method, path, body });
  if (path.endsWith("/bulk_create_or_replace_inventory_item")) {
    return { responses: body.requests.map((r) => ({ sku: r.sku, statusCode: 200 })) };
  }
  if (path.endsWith("/bulk_create_offer")) {
    return { responses: body.requests.map((r) => ({ sku: r.sku, statusCode: 200, offerId: `OFF-${r.sku}` })) };
  }
  if (path.endsWith("/publish_by_inventory_item_group")) return { listingId: "999" };
  return {};
};
const { _internal } = require("../ebay_listing");

function ctxFor(product) {
  const writes = [];
  return {
    writes,
    ctx: {
      uid: "u", product, productId: "P1", title: "Merch", description: "d",
      basePrice: 30, categoryId: "1", listingPolicies: {}, merchantLocationKey: "loc",
      categoryAspects: [], brand: null, conditionEnum: "NEW", conditionDescriptors: null,
      docRef: { update: async (patch) => { writes.push(patch); } },
    },
  };
}

const variant = (id, ov, extra = {}) => ({ id, sku: id, active: true, quantity: 2, optionValues: ov, ...extra });

const groupCall = () => log.find((c) => c.method === "PUT" && c.path.includes("/inventory_item_group/"));
const items = () => log.find((c) => c.path.endsWith("/bulk_create_or_replace_inventory_item")).body.requests;
const offers = () => log.find((c) => c.path.endsWith("/bulk_create_offer")).body.requests;

test("menu: posts as ONE dimension 'Item - Size' with 'Hoodie - S' … 'Keychain'", async () => {
  log = [];
  const product = {
    listingPrice: 30, quantityVariesByVariant: true,
    variationPrices: { Hoodie: 55, Keychain: 12 },
    options: [{ name: "Item", values: ["Hoodie", "Keychain"] }, { name: "Size", values: ["S", "M"] }],
    variants: [
      variant("hs", { Item: "Hoodie", Size: "S" }),
      variant("hm", { Item: "Hoodie", Size: "M" }, { price: 58 }),
      variant("k", { Item: "Keychain" }),
    ],
  };
  const { ctx, writes } = ctxFor(product);
  await _internal.postMultiVariant(ctx);

  assert.deepEqual(groupCall().body.variesBy.specifications, [
    { name: "Item - Size", values: ["Hoodie - S", "Hoodie - M", "Keychain"] },
  ]);
  assert.deepEqual(items().map((r) => r.product.aspects["Item - Size"]), [["Hoodie - S"], ["Hoodie - M"], ["Keychain"]]);
  assert.ok(items().every((r) => !("Size" in r.product.aspects) && !("Item" in r.product.aspects)));
  // Own price, else the variation's.
  assert.deepEqual(offers().map((o) => o.pricingSummary.price.value), ["55.00", "58.00", "12.00"].map((x) => x));

  // The doc keeps its real option values; only eBay pointers were added.
  const saved = writes.at(-1).variants;
  assert.deepEqual(saved.map((v) => v.optionValues), product.variants.map((v) => v.optionValues));
  assert.equal(saved[1].price, 58);
  assert.equal(saved[0].price, undefined);
  assert.equal(saved[2].ebayOfferId, `OFF-${saved[2].ebayVariantSku}`);
});

test("regression: a grid posts with both dimensions", async () => {
  log = [];
  const product = {
    listingPrice: 30, quantityVariesByVariant: true,
    options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M"] }],
    variants: ["Hanni", "Hyein"].flatMap((m) => ["S", "M"].map((s) => variant(`${m}${s}`, { Member: m, Size: s }))),
  };
  const { ctx } = ctxFor(product);
  await _internal.postMultiVariant(ctx);
  assert.deepEqual(groupCall().body.variesBy.specifications, [
    { name: "Member", values: ["Hanni", "Hyein"] },
    { name: "Size", values: ["S", "M"] },
  ]);
  assert.deepEqual(offers().map((o) => o.pricingSummary.price.value), ["30.00", "30.00", "30.00", "30.00"]);
});

test("grid with member photos: photos switch by Member; each item carries its member's photos", async () => {
  log = [];
  const U = (n) => `https://img.example/${n}.jpg`;
  const assets = [
    { url: U("P1") },
    { url: U("hanni1"), variantTags: [{ optionName: "Member", value: "Hanni" }] },
    { url: U("hyein1"), variantTags: [{ optionName: "Member", value: "Hyein" }] },
    { url: U("hanniS"), variantTags: [{ optionName: "Member", value: "Hanni" }, { optionName: "Size", value: "S" }] },
  ];
  const product = {
    listingPrice: 30, quantityVariesByVariant: true,
    listingImages: assets.map((a) => a.url), imageAssets: assets,
    options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M"] }],
    variants: ["Hanni", "Hyein"].flatMap((m) => ["S", "M"].map((s) => variant(`${m}${s}`, { Member: m, Size: s }))),
  };
  const { ctx } = ctxFor(product);
  await _internal.postMultiVariant(ctx);
  const group = groupCall().body;
  assert.deepEqual(group.variesBy.aspectsImageVariesBy, ["Member"]);
  assert.deepEqual(group.imageUrls, [U("P1"), U("hanni1"), U("hyein1")]);
  // Size photos are Mercari only on a grid: Hanni S shows Hanni's photos.
  assert.deepEqual(items().map((r) => r.product.imageUrls), [[U("hanni1")], [U("hanni1")], [U("hyein1")], [U("hyein1")]]);
});

test("regression: no tagged photos = no aspectsImageVariesBy, the listing's photos on every item", async () => {
  log = [];
  const product = {
    listingPrice: 30, quantityVariesByVariant: true, listingImages: ["https://img.example/a.jpg"],
    options: [{ name: "Size", values: ["S", "M"] }],
    variants: [variant("s", { Size: "S" }), variant("m", { Size: "M" })],
  };
  const { ctx } = ctxFor(product);
  await _internal.postMultiVariant(ctx);
  assert.equal(groupCall().body.variesBy.aspectsImageVariesBy, undefined);
  assert.ok(items().every((r) => r.product.imageUrls[0] === "https://img.example/a.jpg"));
});
