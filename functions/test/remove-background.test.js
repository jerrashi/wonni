"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { FakeFirestore } = require("./helpers/fake-firestore");
const rb = require("../remove_background")._internal;
const { RequestSchemas } = require("../contracts");

const B = "https://storage.googleapis.com/wonni-app.firebasestorage.app/";
const A = `${B}users/u1/p1/0.jpg`;
const C = `${B}users/u1/p1/1.jpg`;

function deps({ failOn = [], updates = [] } = {}) {
  const saved = [];
  return {
    saved,
    deps: {
      stamp: () => "s1",
      removeBackground: async () => ({ buffer: Buffer.from("white"), mimeType: "image/png" }),
      readObject: async (path) => (failOn.includes(path) ? null : { buffer: Buffer.from("orig"), mimeType: "image/jpeg" }),
      saveObject: async (path) => saved.push(path),
      update: {
        now: () => new Date("2026-12-10T00:00:00Z"),
        photoExists: async () => true,
        updaters: { ebay: async (id) => updates.push(`ebay:${id}`), etsy: async () => {}, tiktok: async () => {} },
      },
    },
  };
}

test("one photo: bytes in → bytes out, nothing saved", async () => {
  const { saved, deps: d } = deps();
  const r = await rb.removePhotoBackgroundCore({ uid: "u1", data: { imageBase64: Buffer.from("x").toString("base64") }, deps: d });
  assert.equal(Buffer.from(r.imageBase64, "base64").toString(), "white");
  assert.equal(r.mimeType, "image/png");
  assert.deepEqual(saved, []);
});

test("one photo: a URL is saved as a NEW object next to the original", async () => {
  const { saved, deps: d } = deps();
  const r = await rb.removePhotoBackgroundCore({ uid: "u1", data: { photoUrl: A }, deps: d });
  assert.deepEqual(saved, ["users/u1/p1/0-nobg-s1.png"]);
  assert.equal(r.url, `${B}users/u1/p1/0-nobg-s1.png`);
});

test("one photo: someone else's photo or an outside URL is refused", async () => {
  const { deps: d } = deps();
  await assert.rejects(rb.removePhotoBackgroundCore({ uid: "u2", data: { photoUrl: A }, deps: d }), /isn't yours/);
  await assert.rejects(rb.removePhotoBackgroundCore({ uid: "u1", data: { photoUrl: "https://evil.example/a.jpg" }, deps: d }), /saved in Wonni/);
});

test("contract: exactly one of bytes / URL", () => {
  const s = RequestSchemas.removePhotoBackground;
  assert.equal(s.safeParse({ photoUrl: A }).success, true);
  assert.equal(s.safeParse({}).success, false);
  assert.equal(s.safeParse({ photoUrl: A, imageBase64: "eA==" }).success, false);
});

const seed = () => new FakeFirestore({
  products: { p1: {
    userId: "u1", title: "Mug", listingPrice: 10, crossPostStatus: { ebay: "active" },
    images: [A, C], imageAssets: [{ url: A, variantTags: [] }, { url: C, variantTags: ["Red"] }],
  } },
  listings: { p1: { photoPaths: ["users/u1/p1/0.jpg", C] } },
});

test("bulk cover: swaps only the first photo everywhere, keeps tags, pushes to eBay", async () => {
  const db = seed();
  const updates = [];
  const { deps: d } = deps({ updates });
  const r = await rb.removeProductBackgroundsCore({ db, uid: "u1", productId: "p1", which: "cover", deps: d });
  const p = (await db.collection("products").doc("p1").get()).data();
  const NEW = `${B}users/u1/p1/0-nobg-s1.png`;
  assert.deepEqual(p.images, [NEW, C]);
  assert.deepEqual(p.imageAssets, [{ url: NEW, variantTags: [] }, { url: C, variantTags: ["Red"] }]);
  assert.deepEqual((await db.collection("listings").doc("p1").get()).data().photoPaths, [NEW, C]);
  assert.deepEqual(r.replaced, [{ from: A, to: NEW }]);
  assert.equal(r.platforms.ebay.state, "updated");
  assert.deepEqual(updates, ["ebay:p1"]);
});

test("bulk all: a photo that fails is a warning, the rest still save", async () => {
  const db = seed();
  const { deps: d } = deps({ failOn: ["users/u1/p1/1.jpg"] });
  const r = await rb.removeProductBackgroundsCore({ db, uid: "u1", productId: "p1", which: "all", deps: d });
  assert.equal(r.replaced.length, 1);
  assert.match(r.warnings[0], /^Photo 2: /);
});

test("bulk: not your product", async () => {
  const { deps: d } = deps();
  await assert.rejects(rb.removeProductBackgroundsCore({ db: seed(), uid: "u2", productId: "p1", which: "all", deps: d }), /Not your product/);
});
