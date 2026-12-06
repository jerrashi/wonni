const test = require("node:test");
const assert = require("node:assert");
const { platformView, orderValuesLike, compareVariantOrder } = require("../variation_model");

// Variants created out of order: the seller added "L" last but put it first in the list.
const grid = {
  options: [{ name: "Member", values: ["Hyein", "Hanni"] }, { name: "Size", values: ["L", "S", "M"] }],
  variants: [
    { id: "a", optionValues: { Member: "Hanni", Size: "S" } },
    { id: "b", optionValues: { Member: "Hanni", Size: "M" } },
    { id: "c", optionValues: { Member: "Hyein", Size: "S" } },
    { id: "d", optionValues: { Member: "Hyein", Size: "M" } },
    { id: "e", optionValues: { Member: "Hanni", Size: "L" } },
    { id: "f", optionValues: { Member: "Hyein", Size: "L" } },
  ],
};

test("orderValuesLike follows the option list, unknowns last in their own order", () => {
  assert.deepStrictEqual(orderValuesLike(["S", "M", "XS", "L"], ["L", "S", "M"]), ["L", "S", "M", "XS"]);
  // compares mapped values (eBay "XXL" → "2XL")
  assert.deepStrictEqual(orderValuesLike(["M", "2XL"], ["XXL", "M"], (x) => (x === "XXL" ? "2XL" : x)), ["2XL", "M"]);
});

test("compareVariantOrder sorts by variation, then sub-variation", () => {
  const ids = grid.variants.slice().sort((a, b) => compareVariantOrder(grid, a, b)).map((v) => v.id);
  assert.deepStrictEqual(ids, ["f", "c", "d", "e", "a", "b"]);
});

test("regression: a menu's flattened values follow the editor order, not creation order", () => {
  const menu = {
    options: [{ name: "Item", values: ["Keychain", "Hoodie"] }, { name: "Size", values: ["L", "S"] }],
    variants: [
      { id: "1", optionValues: { Item: "Hoodie", Size: "S" } },
      { id: "2", optionValues: { Item: "Keychain" } },
      { id: "3", optionValues: { Item: "Hoodie", Size: "L" } },
    ],
  };
  const view = platformView(menu);
  assert.deepStrictEqual(view.options[0].values, ["Keychain", "Hoodie - L", "Hoodie - S"]);
  assert.deepStrictEqual(view.variants.map((v) => v.id), ["1", "2", "3"]); // indexes still line up
});

const { inEditorOrder } = require("../variation_model");
const { buildEtsyInventoryPayload } = require("../etsy_inventory");

test("regression: Etsy inventory lists variants in editor order (Etsy orders dropdowns by first appearance)", () => {
  const view = platformView(grid).variants;
  const ordered = inEditorOrder(grid, view);
  const payload = buildEtsyInventoryPayload(ordered, 20);
  const firstSeen = (name) => [...new Set(payload.products.map((p) => p.property_values.find((x) => x.property_name === name).values[0]))];
  assert.deepStrictEqual(firstSeen("Member"), ["Hyein", "Hanni"]);
  assert.deepStrictEqual(firstSeen("Size"), ["L", "S", "M"]);
});

test("inEditorOrder ranks a menu's flattened view variants via the doc's own by id", () => {
  const menu = {
    options: [{ name: "Item", values: ["Keychain", "Hoodie"] }, { name: "Size", values: ["L", "S"] }],
    variants: [
      { id: "1", optionValues: { Item: "Hoodie", Size: "S" } },
      { id: "2", optionValues: { Item: "Keychain" } },
      { id: "3", optionValues: { Item: "Hoodie", Size: "L" } },
    ],
  };
  assert.deepStrictEqual(inEditorOrder(menu, platformView(menu).variants).map((v) => v.id), ["2", "3", "1"]);
});
