// Manage variations rules (variations.js) on the user's two real listings: a merch MENU
// (Hoodie S/M/L + Keychain with no size) and a GRID (T-shirt, Hanni/Hyein × S/M/L).
// Mirrors iOS VariationsEditorTests so both clients behave the same.
import test from "node:test";
import assert from "node:assert/strict";
import { variationsModel, FLAGS, MERCARI_ORDER_FIELD, MERCARI_EXCLUDED_FIELD } from "./variations.js";

const variant = (id, optionValues, extra = {}) => ({ id, sku: id, active: true, quantity: 3, optionValues, ...extra });

const menu = () => ({
  listingPrice: 30,
  options: [{ name: "Item", values: ["Hoodie", "Keychain"] }, { name: "Size", values: ["S", "M", "L"] }],
  variants: [
    variant("hs", { Item: "Hoodie", Size: "S" }, { ebayOfferId: "OFF-1" }),
    variant("hm", { Item: "Hoodie", Size: "M" }),
    variant("hl", { Item: "Hoodie", Size: "L" }, { price: 58 }),
    variant("k", { Item: "Keychain" }, { quantity: 5 }),
  ],
  variationPrices: { Hoodie: 55 },
});

const grid = () => ({
  listingPrice: 30,
  quantityVariesByVariant: true,
  options: [{ name: "Member", values: ["Hanni", "Hyein"] }, { name: "Size", values: ["S", "M", "L"] }],
  variants: ["Hanni", "Hyein"].flatMap((m) => ["S", "M", "L"].map((s) => variant(`${m}${s}`, { Member: m, Size: s }, { quantity: 2 }))),
});

const apply = (p, patch) => ({ ...p, ...patch });

test("shape: menu vs grid", () => {
  assert.equal(variationsModel(menu()).shape, "menu");
  assert.equal(variationsModel(grid()).shape, "grid");
});

test("rows group sizes under their variation", () => {
  const rows = variationsModel(menu()).rows();
  assert.deepEqual(rows.map((r) => r.value), ["Hoodie", "Keychain"]);
  assert.deepEqual(rows[0].subs.map((s) => s.name), ["S", "M", "L"]);
  assert.equal(rows[0].price, 55);
  assert.equal(rows[0].quantity, 9);
  assert.equal(rows[1].variantId, "k");
});

test("price: own → variation's → listing; sub prices off ignore an own price", () => {
  const m = variationsModel(menu());
  assert.deepEqual(menu().variants.map((v) => m.priceOf(v)), [55, 55, 58, 30]);
  const off = variationsModel({ ...menu(), [FLAGS.subPrice]: false });
  assert.equal(off.priceOf(menu().variants[2]), 55);
});

test("a size priced the same as its variation follows it", () => {
  const patch = variationsModel(menu()).settingSubPrice("hl", 55);
  assert.equal(patch.variants[2].price, null);
  assert.equal(patch.variants[0].ebayOfferId, "OFF-1", "fields the editor doesn't know survive");
});

test("pooling: every size gets its variation's total", () => {
  const p = grid();
  p.variants[0].quantity = 1;
  const patch = variationsModel(p).setting(FLAGS.subQuantity, false);
  assert.deepEqual(patch.variants.map((v) => v.quantity), [5, 5, 5, 6, 6, 6]);
  const pooled = variationsModel(apply(p, patch));
  assert.equal(pooled.pooled, true);
  assert.deepEqual(pooled.rows().map((r) => r.quantity), [5, 6]);
});

test("rename a variation: price key and photo tags move", () => {
  const p = { ...menu(), imageAssets: [{ id: "x", url: "x", variantTags: [{ optionName: "Item", value: "Hoodie" }] }] };
  const { patch } = variationsModel(p).renamingVariation("Hoodie", "Sweatshirt");
  const next = variationsModel(apply(p, patch));
  assert.deepEqual(next.rows().map((r) => r.value), ["Sweatshirt", "Keychain"]);
  assert.equal(next.variationPrices.Sweatshirt, 55);
  assert.deepEqual(next.rows()[0].photos.map((x) => x.id), ["x"]);
  assert.equal(variationsModel(menu()).renamingVariation("Hoodie", "Keychain").error, "nameTaken");
});

test("add a size to one variation only; a lone variation keeps its variant", () => {
  const { patch } = variationsModel(menu()).addingSub("Hoodie", "XL", "P", () => "new1");
  let next = variationsModel(apply(menu(), patch));
  assert.deepEqual(next.rows()[0].subs.map((s) => s.name), ["S", "M", "L", "XL"]);
  assert.deepEqual(next.rows()[1].subs, []);
  const lone = variationsModel(menu()).addingSub("Keychain", "Mini", "P");
  next = variationsModel(apply(menu(), lone.patch));
  assert.deepEqual(next.rows()[1].subs.map((s) => s.variantId), ["k"]);
});

test("delete the last size leaves the variation; delete a variation turns the menu into a grid", () => {
  const p = { ...menu(), variants: [variant("hs", { Item: "Hoodie", Size: "S" }), variant("k", { Item: "Keychain" })] };
  const one = variationsModel(p).deletingSub("hs");
  assert.equal(variationsModel(apply(p, one.patch)).rows()[0].variantId, "hs");
  const gone = variationsModel(menu()).deletingVariation("Keychain");
  assert.equal(variationsModel(apply(menu(), gone.patch)).shape, "grid");
  assert.equal(variationsModel({ ...menu(), variants: [variant("k", { Item: "Keychain" })] }).deletingVariation("Keychain").error, "lastVariation");
});

const withPhotos = (p) => {
  const imageAssets = [
    { id: "P1", url: "P1" }, { id: "P2", url: "P2" },
    { id: "hanni1", url: "hanni1", variantTags: [{ optionName: "Member", value: "Hanni" }] },
    { id: "hanniS", url: "hanniS", variantTags: [{ optionName: "Member", value: "Hanni" }, { optionName: "Size", value: "S" }] },
  ];
  return { ...p, imageAssets, images: imageAssets.map((a) => a.url), listingImages: imageAssets.map((a) => a.url) };
};

test("Mercari: default order is size, variation, then listing photos", () => {
  const m = variationsModel(withPhotos(grid()));
  assert.deepEqual(m.mercariOrder(), ["sub", "var", "P1", "P2"]);
  assert.deepEqual(m.mercariPhotos({ Member: "Hanni", Size: "S" }).map((x) => x.url), ["hanniS", "hanni1", "P1", "P2"]);
});

test("Mercari: custom order, a left-out photo, a photo no longer listed", () => {
  const p = { ...withPhotos(grid()), [MERCARI_ORDER_FIELD]: ["P2", "var", "sub", "P1", "gone"], [MERCARI_EXCLUDED_FIELD]: ["P1"] };
  const m = variationsModel(p);
  assert.deepEqual(m.mercariOrder(), ["P2", "var", "sub", "P1"]);
  assert.deepEqual(m.mercariPhotos({ Member: "Hanni", Size: "S" }).map((x) => x.url), ["P2", "hanni1", "hanniS"]);
});

test("delete photos takes them off the listing", () => {
  const { patch, urls } = variationsModel(withPhotos(grid())).deletingPhotos(new Set(["hanni1", "P2"]));
  assert.deepEqual(urls.sort(), ["P2", "hanni1"]);
  assert.deepEqual(patch.images, ["P1", "hanniS"]);
});

test("added photos join the listing, tagged", () => {
  const patch = variationsModel(grid()).addingPhotos(["u1"], { Member: "Hyein" });
  const m = variationsModel(apply(grid(), patch));
  assert.deepEqual(m.rows()[1].photos.map((x) => x.url), ["u1"]);
  assert.deepEqual(patch.images, ["u1"]);
});

test("flags default to what the data already does", () => {
  const plain = variationsModel(grid());
  assert.equal(plain.photosVary, false);
  assert.equal(plain.priceVaries, false);
  assert.equal(plain.quantityVaries, true);
  const tagged = variationsModel(withPhotos(grid()));
  assert.equal(tagged.photosVary, true);
  assert.equal(tagged.subPhotosVary, true);
  assert.equal(variationsModel(menu()).priceVaries, true);
});

test("first sub-variation anywhere starts the option (Type + name)", () => {
  const flat = () => ({
    listingPrice: 30,
    options: [{ name: "Member", values: ["Hanni", "Hyein"] }],
    variants: [variant("h", { Member: "Hanni" }, { ebayOfferId: "OFF-1" }), variant("y", { Member: "Hyein" })],
  });
  assert.equal(variationsModel(flat()).addingSub("Hanni", "S", "P").error, "noSubOption");
  assert.equal(variationsModel(flat()).addingSub("Hanni", "S", "P", undefined, "member").error, "nameTaken");
  const { patch } = variationsModel(flat()).addingSub("Hanni", "S", "P", () => "o2", " Size ");
  assert.deepEqual(patch.options.map((o) => o.name), ["Member", "Size"]);
  assert.deepEqual(patch.options[1].values, ["S"]);
  const next = variationsModel(apply(flat(), patch));
  assert.equal(next.secondary, "Size");
  assert.deepEqual(next.rows()[0].subs.map((s) => s.variantId), ["h"]); // keeps its SKU + eBay offer
  assert.equal(next.rows()[0].subs.length, 1);
  assert.deepEqual(next.rows()[1].subs, []);
  // once it exists the type name is ignored
  const more = next.addingSub("Hyein", "M", "P", () => "n", "Color");
  assert.deepEqual(more.patch.options.map((o) => o.name), ["Member", "Size"]);
});
