import { test } from "node:test";
import assert from "node:assert/strict";
import { parseMercariId, mercariLinkPatch } from "./mercari.js";

test("parseMercariId: URL, share text, bare id", () => {
  assert.equal(parseMercariId("https://www.mercari.com/us/item/m12345678901/"), "m12345678901");
  assert.equal(parseMercariId("https://www.mercari.com/sell/item/m98765432101?ref=x"), "m98765432101");
  assert.equal(parseMercariId("Check out this item on Mercari! https://www.mercari.com/us/item/m11122233344/ "), "m11122233344");
  assert.equal(parseMercariId("  m55566677788 \n"), "m55566677788");
  assert.equal(parseMercariId("item m55566677788 please"), "m55566677788");
});

test("parseMercariId: nothing usable", () => {
  assert.equal(parseMercariId(""), null);
  assert.equal(parseMercariId("https://merc.li/abc123"), null);
  assert.equal(parseMercariId("hello mom"), null);
});

test("mercariLinkPatch: link writes the shared fields, unlink deletes them", () => {
  const del = () => "DEL";
  assert.deepEqual(mercariLinkPatch("m1234567", del), {
    "crossPostStatus.mercari": "active",
    "crossPostListingIds.mercari": "m1234567",
    "crossPostUrls.mercari": "https://www.mercari.com/us/item/m1234567/",
  });
  assert.equal(mercariLinkPatch(null, del)["crossPostListingIds.mercari"], "DEL");
});
