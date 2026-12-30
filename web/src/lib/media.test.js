import test from "node:test";
import assert from "node:assert/strict";
import { mergeJobImages } from "./media.js";

const img = (id) => ({ id, url: `https://x/${id}` });
const ids = (list) => list.map((x) => x.id);

test("an upload goes after the photos already staged", () => {
  assert.deepEqual(ids(mergeJobImages([img("a"), img("b")], { type: "upload" }, [img("n")])), ["a", "b", "n"]);
});

test("a split replaces its photo in place", () => {
  const job = { type: "split", imageUrl: "https://x/b", targetImageId: "b" };
  assert.deepEqual(ids(mergeJobImages([img("a"), img("b"), img("c")], job, [img("b1"), img("b2")])), ["a", "b1", "b2", "c"]);
});

test("a split whose photo was deleted meanwhile adds its pieces at the end", () => {
  const job = { type: "split", imageUrl: "https://x/gone", targetImageId: "gone" };
  assert.deepEqual(ids(mergeJobImages([img("a")], job, [img("p")])), ["a", "p"]);
});
