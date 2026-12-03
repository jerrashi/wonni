"use strict";
// withdrawEbayListing (ebayDeleteListing + the "End listing" sold-out setting) must not
// report success while eBay still has the item for sale. 2026-12-03: a web bulk delete
// left listings live because an unknown stored offer id counted as "already gone".
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { _internal } = require("../ebay_listing");
const { withdrawEbayListing } = _internal;

const notFound = () => Object.assign(new Error("eBay API error (404)"), { status: 404, ebayErrors: [{ errorId: 25713 }] });

/** Fake eBay: `offers` = sku → [{offerId, status, listing}]; withdraw marks UNPUBLISHED. */
function fakeEbay(offers, { staleIds = [], groupWithdraws = true } = {}) {
  const calls = [];
  const all = () => Object.values(offers).flat();
  const call = async (_uid, method, path, body) => {
    calls.push(`${method} ${path}`);
    let m = path.match(/^\/sell\/inventory\/v1\/offer\/([^/]+)\/withdraw$/);
    if (m) {
      if (staleIds.includes(m[1])) throw notFound();
      const o = all().find((x) => x.offerId === m[1]);
      if (!o) throw notFound();
      o.status = "UNPUBLISHED";
      return {};
    }
    if (path.endsWith("withdraw_by_inventory_item_group")) {
      if (!groupWithdraws) throw notFound();
      all().forEach((o) => { if (o.group === body.inventoryItemGroupKey) o.status = "UNPUBLISHED"; });
      return {};
    }
    m = path.match(/^\/sell\/inventory\/v1\/offer\?sku=([^&]+)/);
    if (m) {
      const list = offers[decodeURIComponent(m[1])];
      if (!list) throw notFound();
      return { offers: list };
    }
    throw new Error(`unexpected ${method} ${path}`);
  };
  return { call, calls };
}

test("single listing: withdraws the stored offer and confirms nothing is published", async () => {
  const eb = fakeEbay({ p1: [{ offerId: "o1", status: "PUBLISHED", listing: { listingId: "111" } }] });
  await withdrawEbayListing("u", { ebayOfferId: "o1" }, "p1", eb.call);
  assert.equal(eb.calls[0], "POST /sell/inventory/v1/offer/o1/withdraw");
});

test("regression: a stale stored offer id no longer counts as ended — the live offer is found by SKU and withdrawn", async () => {
  const eb = fakeEbay({ p1: [{ offerId: "o2", status: "PUBLISHED", listing: { listingId: "222" } }] }, { staleIds: ["o1"] });
  await withdrawEbayListing("u", { ebayOfferId: "o1" }, "p1", eb.call);
  assert.ok(eb.calls.includes("POST /sell/inventory/v1/offer/o2/withdraw"));
});

test("multi-variant: a group key eBay doesn't know with offers still published is an error, not success", async () => {
  const eb = fakeEbay({
    p1vS: [{ offerId: "a", status: "PUBLISHED", group: "real", listing: { listingId: "333" } }],
    p1vM: [{ offerId: "b", status: "PUBLISHED", group: "real", listing: { listingId: "333" } }],
  }, { groupWithdraws: false });
  const product = {
    ebayHasVariations: true, ebayInventoryItemGroupKey: "stale",
    variants: [{ id: "vS", ebayVariantSku: "p1vS" }, { id: "vM", ebayVariantSku: "p1vM" }],
  };
  await assert.rejects(withdrawEbayListing("u", product, "p1", eb.call), /still shows this item for sale \(listing 333\)/);
});

test("multi-variant: group withdraw that works passes the check", async () => {
  const eb = fakeEbay({
    p1vS: [{ offerId: "a", status: "PUBLISHED", group: "g", listing: { listingId: "333" } }],
    p1vM: [{ offerId: "b", status: "PUBLISHED", group: "g", listing: { listingId: "333" } }],
  });
  const product = { ebayInventoryItemGroupKey: "g", variants: [{ id: "vS", ebayVariantSku: "p1vS" }, { id: "vM", ebayVariantSku: "p1vM" }] };
  await withdrawEbayListing("u", product, "p1", eb.call);
});

test("already withdrawn / SKU unknown to eBay is still success", async () => {
  const eb = fakeEbay({}, { staleIds: ["o1"] });
  await withdrawEbayListing("u", { ebayOfferId: "o1" }, "p1", eb.call);
});
