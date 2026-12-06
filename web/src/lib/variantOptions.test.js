import test from "node:test";
import assert from "node:assert/strict";
import { variantsAfterOptionsChange } from "./variantOptions.js";

const add = (variants, options, name, values) =>
  variantsAfterOptionsChange(variants, [...options, { id: name, name, values }], { isNewOption: true, newOptionName: name, addedValues: values }, "p1");

test("a first option makes one row per value", () => {
  const rows = add([], [], "Member", ["Hanni", "Hyein"]);
  assert.deepEqual(rows.map((v) => v.optionValues), [{ Member: "Hanni" }, { Member: "Hyein" }]);
  assert.ok(rows.every((v) => v.id && v.active));
});

test("a second option makes a sub-variation under every variation", () => {
  const first = add([], [], "Member", ["Hanni", "Hyein"]);
  const rows = add(first, [{ id: "Member", name: "Member", values: ["Hanni", "Hyein"] }], "Size", ["S", "M"]);
  assert.equal(rows.length, 4);
  assert.deepEqual(
    rows.map((v) => `${v.optionValues.Member}/${v.optionValues.Size}`).sort(),
    ["Hanni/M", "Hanni/S", "Hyein/M", "Hyein/S"]
  );
  // The existing rows keep their ids (they become the first size).
  assert.ok(first.every((v) => rows.some((r) => r.id === v.id)));
});

test("a declined removal changes nothing", () => {
  const rows = add([], [], "Member", ["Hanni"]);
  const out = variantsAfterOptionsChange(rows, [], { removeOption: "Member" }, "p1", () => false);
  assert.equal(out, null);
});
