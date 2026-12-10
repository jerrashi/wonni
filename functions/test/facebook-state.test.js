"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const { facebookStateCore } = require("../facebook_state")._internal;
const { RequestSchemas } = require("../contracts");

const seed = (listingOwner = "u1") => new FakeFirestore({
  products: { p1: { userId: "u1", crossPostStatus: { ebay: "active" } } },
  listings: { p1: { userId: listingOwner, crossPostStatus: { ebay: "posted" } } },
});
const run = (db, req) => facebookStateCore({ db, uid: "u1", productId: "p1", ...req });

test("posted then unlink, on both docs in their own words", async () => {
  const db = seed();
  await run(db, { action: "posted", facebookId: "123" });
  assert.deepEqual(db.peek("products", "p1").crossPostStatus, { ebay: "active", facebook: "active" });
  assert.deepEqual(db.peek("listings", "p1").crossPostStatus, { ebay: "posted", facebook: "posted" });
  assert.equal(db.peek("listings", "p1").crossPostListingIds.facebook, "123");
  await run(db, { action: "unlink" });
  assert.deepEqual(db.peek("listings", "p1").crossPostStatus, { ebay: "posted" });
  assert.deepEqual(db.peek("products", "p1").crossPostListingIds, {});
});

test("someone else's listing at the id is never written", async () => {
  const db = seed("u2");
  await run(db, { action: "posted" });
  assert.equal(db.peek("listings", "p1").crossPostStatus.facebook, undefined);
});

test("the contract takes only a numeric Facebook id", () => {
  assert.equal(RequestSchemas.facebookListingState.safeParse({ productId: "p1", action: "posted", facebookId: "98765" }).success, true);
  assert.equal(RequestSchemas.facebookListingState.safeParse({ productId: "p1", action: "posted", facebookId: "abc" }).success, false);
});
