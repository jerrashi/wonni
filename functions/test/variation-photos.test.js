"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const vp = require("../variation_photos");

const U = (n) => `https://img.example/${n}.jpg`;
const tag = (first, second) => [
  { optionName: "Member", value: first },
  ...(second ? [{ optionName: "Size", value: second }] : []),
];

// Grid: Hanni/Hyein × S/M. Listing photos P1, P2; Hanni 1/2, Hyein 1; a Hanni-S photo.
function grid(overrides = {}) {
  const assets = [
    { url: U("P1") }, { url: U("hanni1"), variantTags: tag("Hanni") }, { url: U("P2") },
    { url: U("hanni2"), variantTags: tag("Hanni") }, { url: U("hyein1"), variantTags: tag("Hyein") },
    { url: U("hanniS"), variantTags: tag("Hanni", "S") },
  ];
  return {
    listingImages: assets.map((a) => a.url),
    imageAssets: assets,
    options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M"] }],
    variants: ["Hanni", "Hyein"].flatMap((m) => ["S", "M"].map((s) => ({ id: m + s, active: true, optionValues: { Member: m, Size: s } }))),
    ...overrides,
  };
}

// Menu: Hoodie S/M + Keychain, with a Hoodie-M photo, a Hoodie photo and a Keychain photo.
function menu() {
  const tagI = (first, second) => [{ optionName: "Item", value: first }, ...(second ? [{ optionName: "Size", value: second }] : [])];
  const assets = [
    { url: U("P1") }, { url: U("hoodie"), variantTags: tagI("Hoodie") }, { url: U("hoodieM"), variantTags: tagI("Hoodie", "M") },
    { url: U("key"), variantTags: tagI("Keychain") },
  ];
  return {
    listingImages: assets.map((a) => a.url),
    imageAssets: assets,
    options: [{ name: "Item", values: ["Hoodie", "Keychain"] }, { name: "Size", values: ["S", "M"] }],
    variants: [
      { id: "hs", active: true, optionValues: { Item: "Hoodie", Size: "S" } },
      { id: "hm", active: true, optionValues: { Item: "Hoodie", Size: "M" } },
      { id: "k", active: true, optionValues: { Item: "Keychain" } },
    ],
  };
}

test("groups: listing, per-variation and per-sub-variation photos, in listing order", () => {
  const g = vp.photoGroups(grid());
  assert.deepEqual(g.listing, [U("P1"), U("P2")]);
  assert.deepEqual(g.byVariation.get("Hanni"), [U("hanni1"), U("hanni2")]);
  assert.deepEqual(g.byVariation.get("Hyein"), [U("hyein1")]);
  assert.deepEqual(g.bySub.get("Hanni\u0000S"), [U("hanniS")]);
});

test("grid: every size shows its member's photos (size photos are Mercari only)", () => {
  const p = grid();
  assert.deepEqual(vp.variantPhotos(p, p.variants[0]), [U("hanni1"), U("hanni2")]);
  assert.deepEqual(vp.variantPhotos(p, p.variants[3]), [U("hyein1")]);
  assert.equal(vp.imageVariesBy(p), "Member");
});

test("menu: an item shows its own photos, else its variation's", () => {
  const p = menu();
  assert.deepEqual(vp.variantPhotos(p, p.variants[0]), [U("hoodie")]);
  assert.deepEqual(vp.variantPhotos(p, p.variants[1]), [U("hoodieM")]);
  assert.deepEqual(vp.variantPhotos(p, p.variants[2]), [U("key")]);
  assert.equal(vp.imageVariesBy(p), "Item - Size");
});

test("gallery: listing photos, then one per variation, then the rest", () => {
  assert.deepEqual(vp.galleryPhotos(grid()), [U("P1"), U("P2"), U("hanni1"), U("hyein1"), U("hanni2")]);
  assert.deepEqual(vp.galleryPhotos(grid(), 3), [U("P1"), U("P2"), U("hanni1")]);
  assert.deepEqual(vp.galleryPhotos(menu()), [U("P1"), U("hoodie"), U("hoodieM"), U("key")]);
});

test("photos vary off: tags ignored, every photo is a listing photo", () => {
  const p = grid({ photosVaryByVariation: false });
  assert.equal(vp.imageVariesBy(p), null);
  assert.deepEqual(vp.variantPhotos(p, p.variants[0]), []);
  assert.deepEqual(vp.galleryPhotos(p), p.listingImages);
});

test("sub-variation photos off: they count as their variation's", () => {
  const p = grid({ photosVaryBySubVariation: false });
  assert.deepEqual(vp.photoGroups(p).byVariation.get("Hanni"), [U("hanni1"), U("hanni2"), U("hanniS")]);
});

test("regression: no tags at all = today's gallery, nothing varies", () => {
  const p = grid();
  p.imageAssets = p.imageAssets.map(({ url }) => ({ url }));
  assert.equal(vp.imageVariesBy(p), null);
  assert.deepEqual(vp.galleryPhotos(p, 12), p.listingImages);
});

test("storage paths and URLs compare after normalizing", () => {
  const p = grid();
  p.listingImages = ["users/u/p/0.jpg"];
  p.imageAssets = [{ url: "users/u/p/0.jpg", variantTags: tag("Hanni") }];
  assert.equal(vp.photoGroups(p).byVariation.get("Hanni").length, 1);
});

test("Etsy variation images: each member's first photo → its value_id", async () => {
  process.env.ETSY_CLIENT_ID = process.env.ETSY_CLIENT_ID || "x";
  const { etsyVariationImagesBody, attachEtsyVariationImages } = require("../etsy_listing")._internal;
  const p = grid();
  const inventory = { products: [
    { property_values: [{ property_id: 513, property_name: "Member", value_ids: [111], values: ["Hanni"] }, { property_id: 514, property_name: "Size", value_ids: [7], values: ["S"] }] },
    { property_values: [{ property_id: 513, property_name: "Member", value_ids: [222], values: ["Hyein"] }, { property_id: 514, property_name: "Size", value_ids: [7], values: ["S"] }] },
  ] };
  const ids = new Map([[U("hanni1"), 9001], [U("hyein1"), 9002]]);
  const body = etsyVariationImagesBody(inventory, "Member", vp.photoUnits(p), ids);
  assert.deepEqual(body.variation_images, [
    { property_id: 513, value_id: 111, image_id: 9001 },
    { property_id: 513, value_id: 222, image_id: 9002 },
  ]);

  const calls = [];
  const req = async (method, path, opts) => {
    calls.push({ method, path, body: opts.body });
    return method === "GET" ? { status: 200, data: inventory } : { status: 200, data: {} };
  };
  const n = await attachEtsyVariationImages({ shopId: "S1", accessToken: "t", clientId: "c" }, "L1", p, ids, req);
  assert.equal(n, 2);
  assert.equal(calls[1].path, "/v3/application/shops/S1/listings/L1/variation-images");
});

test("Etsy variation images: nothing tagged = no calls; a refusal never throws", async () => {
  const { attachEtsyVariationImages } = require("../etsy_listing")._internal;
  const p = grid();
  p.imageAssets = p.imageAssets.map(({ url }) => ({ url }));
  let calls = 0;
  assert.equal(await attachEtsyVariationImages({ shopId: "S" }, "L", p, new Map([["x", 1]]), async () => { calls++; return { status: 200 }; }), 0);
  assert.equal(calls, 0);
  const boom = async () => { throw new Error("network"); };
  assert.equal(await attachEtsyVariationImages({ shopId: "S" }, "L", grid(), new Map([[U("hanni1"), 1]]), boom), 0);
});

test("TikTok: each SKU's first sales attribute carries its member's photo", () => {
  const { buildTiktokSkus } = require("../tiktok_listing")._internal;
  const p = { ...grid(), listingPrice: 30 };
  const uris = new Map([[U("hanni1"), "tt-hanni"], [U("hyein1"), "tt-hyein"]]);
  const skus = buildTiktokSkus(p, "P1", { warehouseId: "W", imageUriByUrl: uris });
  assert.deepEqual(skus.map((s) => s.sales_attributes[0].sku_img?.uri), ["tt-hanni", "tt-hanni", "tt-hyein", "tt-hyein"]);
  assert.ok(skus.every((s) => !s.sales_attributes[1].sku_img));
});

test("TikTok: a menu is one sales attribute per item with its own photo", () => {
  const { buildTiktokSkus } = require("../tiktok_listing")._internal;
  const p = { ...menu(), listingPrice: 30 };
  const uris = new Map([[U("hoodie"), "a"], [U("hoodieM"), "b"], [U("key"), "c"]]);
  const skus = buildTiktokSkus(p, "P1", { warehouseId: "W", imageUriByUrl: uris });
  assert.deepEqual(skus.map((s) => s.sales_attributes.map((a) => [a.name, a.value_name, a.sku_img?.uri])), [
    [["Item - Size", "Hoodie - S", "a"]], [["Item - Size", "Hoodie - M", "b"]], [["Item - Size", "Keychain", "c"]],
  ]);
});
