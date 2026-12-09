import { test } from "node:test";
import assert from "node:assert/strict";
import { CONDITIONS, normalizeCondition, conditionLabel } from "./conditions.js";

test("five conditions; legacy values merge (2026-12-10)", () => {
  assert.deepEqual(CONDITIONS.map(([v]) => v), ["new", "likenew", "good", "fair", "forparts"]);
  assert.equal(normalizeCondition("poor"), "fair");
  assert.equal(normalizeCondition("newWithoutTags"), "likenew");
  assert.equal(normalizeCondition("forParts"), "forparts");
  assert.equal(conditionLabel("poor"), "Fair");
  assert.equal(conditionLabel("nope"), null);
});
