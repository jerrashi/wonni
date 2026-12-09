const test = require("node:test");
const assert = require("node:assert/strict");
const { CONDITIONS, normalizeCondition } = require("../conditions");
const { _internal: ebay } = require("../ebay_listing");

test("conditions: five values, legacy values merge (user rule 2026-12-10)", () => {
  assert.deepEqual(CONDITIONS, ["new", "likenew", "good", "fair", "forparts"]);
  assert.equal(normalizeCondition("newWithoutTags"), "likenew");
  assert.equal(normalizeCondition("poor"), "fair");
  assert.equal(normalizeCondition("forParts"), "forparts");
  assert.equal(normalizeCondition("Used - Like New"), null); // display strings are not values
  assert.equal(normalizeCondition(undefined), null);
});

test("regression: a poor item posts to eBay as Acceptable, not for parts", () => {
  const map = ebay.productConditionToEbayEnum;
  assert.equal(map({ condition: "poor" }), "USED_ACCEPTABLE");
  assert.equal(map({ condition: "fair" }), "USED_ACCEPTABLE");
  assert.equal(map({ condition: "forparts" }), "FOR_PARTS_OR_NOT_WORKING");
  assert.equal(map({ condition: "newWithoutTags" }), "LIKE_NEW");
  assert.equal(map({ condition: "new" }), "NEW");
});
