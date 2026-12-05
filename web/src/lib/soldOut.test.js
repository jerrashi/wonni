import test from "node:test";
import assert from "node:assert/strict";
import { isSoldOut, splitSoldOut, startingRestockQuantity } from "./soldOut.js";

test("sold out = server saleStatus sold, never a draft", () => {
  assert.equal(isSoldOut({ saleStatus: "sold" }), true);
  assert.equal(isSoldOut({ saleStatus: "sold", isDraft: true }), false);
  assert.equal(isSoldOut({ saleStatus: "active" }), false);
  assert.equal(isSoldOut({}), false);
});

test("split keeps each side's order", () => {
  const [a, b] = splitSoldOut([{ id: 1 }, { id: 2, saleStatus: "sold" }, { id: 3 }, { id: 4, saleStatus: "sold" }]);
  assert.deepEqual(a.map((p) => p.id), [1, 3]);
  assert.deepEqual(b.map((p) => p.id), [2, 4]);
});

test("restock offers the quantity it had before selling out", () => {
  assert.equal(startingRestockQuantity({ quantityBeforeSoldOut: 5, quantity: 0 }), 5);
  assert.equal(startingRestockQuantity({ quantity: 0 }), 1);
  assert.equal(startingRestockQuantity({ quantityBeforeSoldOut: 5000 }), 999);
});
