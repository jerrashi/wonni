import test from "node:test";
import assert from "node:assert/strict";
import { summarizeOutcome } from "./productOps.js";

const r = (platforms = {}, warnings = []) => ({ productId: "p", platforms, warnings });

test("nothing live: just Saved", () => {
  assert.deepEqual(summarizeOutcome(r()), { text: "Saved", tone: "plain", detail: "" });
});

test("names every marketplace that was updated", () => {
  const s = summarizeOutcome(r({ ebay: { state: "updated" }, etsy: { state: "updated" } }));
  assert.equal(s.text, "Saved · eBay, Etsy updated");
});

test("Mercari is called out as the user's to do", () => {
  const s = summarizeOutcome(r({ ebay: { state: "updated" }, mercari: { state: "needsClient", message: "Update it on Mercari." } }));
  assert.equal(s.text, "Saved · eBay updated · update Mercari yourself");
  assert.equal(s.tone, "plain");
});

test("a failure is red and carries eBay's reason", () => {
  const s = summarizeOutcome(r({ ebay: { state: "failed", message: "Title too long" }, etsy: { state: "updated" } }));
  assert.equal(s.text, "Saved · eBay not updated");
  assert.equal(s.tone, "danger");
  assert.match(s.detail, /eBay: Title too long/);
});

test("a missing-photo warning wins", () => {
  const s = summarizeOutcome(r({ ebay: { state: "skipped", message: "Not updated: photos are missing." } }, ["1 photo isn't uploaded. Add it again, then save."]));
  assert.equal(s.text, "Saved · 1 photo isn't uploaded. Add it again, then save.");
  assert.equal(s.tone, "danger");
});
