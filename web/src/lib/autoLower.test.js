import { test } from "node:test";
import assert from "node:assert/strict";
import { autoLowerError, autoLowerSummary, autoLowerProblems, nextDropText } from "./autoLower.js";

const now = new Date(2026, 11, 30, 12).getTime();
const at = new Date(2027, 0, 1, 12).getTime();
const autoLower = { amount: 2, everyDays: 3, minPrice: 27 };
const p = { listingPrice: 40, autoLower };

test("a new schedule counts from today and ends on the minimum", () => {
  assert.deepEqual(autoLowerSummary(p, { now }), { text: "Next drop Jan 2 to $38. Reaches $27 on Jan 20.", warn: false });
});
test("the saved date holds until the price or interval is edited", () => {
  const saved = { ...p, autoLowerState: { nextAt: at } };
  assert.match(autoLowerSummary({ ...saved, autoLower: { ...autoLower, amount: 5 } }, { saved, now }).text, /^Next drop Jan 1 to \$35\./);
  assert.match(autoLowerSummary({ ...saved, listingPrice: 41 }, { saved, now }).text, /^Next drop Jan 2 to \$39\./);
});
test("drafts, one last drop, the minimum and a minimum under cost", () => {
  assert.equal(autoLowerSummary({ ...p, isDraft: true }, { now }).text, "Drops to $38 3 days after you post it, down to $27 after 21 days.");
  assert.equal(autoLowerSummary({ ...p, listingPrice: 28.5 }, { now }).text, "Next drop Jan 2 to $27.");
  assert.equal(autoLowerSummary({ ...p, listingPrice: 27 }, { now }).text, "At your minimum price.");
  assert.deepEqual(autoLowerSummary({ ...p, listingPrice: 28, sourcePrice: 30 }, { now }), { text: "Next drop Jan 2 to $27. The minimum is below the $30 you paid.", warn: true });
});
test("what blocks Save", () => {
  assert.equal(autoLowerError(null, 40), null);
  assert.equal(autoLowerError(autoLower, 40), null);
  assert.equal(autoLowerError(autoLower, null), null, "a draft can wait for its price");
  assert.equal(autoLowerError(autoLower, 27), null, "a finished schedule still saves");
  assert.match(autoLowerError({ ...autoLower, amount: null }, 40), /how much/);
  assert.match(autoLowerError({ ...autoLower, minPrice: null }, 40), /minimum price/);
  assert.match(autoLowerError({ ...autoLower, minPrice: 41 }, 40), /below the price/);
});
test("tile text and problems", () => {
  assert.equal(nextDropText({ autoLower, autoLowerState: { nextAt: at, nextPrice: 37.5 } }), " · $37.50 on Jan 1");
  assert.equal(nextDropText({ autoLowerState: { nextAt: at, nextPrice: 38 } }), "", "turned off");
  assert.deepEqual(autoLowerProblems(p), []);
  assert.equal(autoLowerProblems({ ...p, autoLowerState: { error: "ebay: no" }, mercariPrice: { items: [{}] } }).length, 2);
});
