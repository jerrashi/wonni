import { test } from "node:test";
import assert from "node:assert/strict";
import { gridBoxes, gridsBoxes, duplicateFrame, moveFrame, resizeFrame, frameHit, FULL_FRAME, MIN_FRAME_SIDE } from "./gridSplit.js";

test("gridBoxes splits the frame into rows × cols even cells", () => {
  const boxes = gridBoxes(2, 4, [100, 200, 500, 600]);
  assert.equal(boxes.length, 8);
  assert.deepEqual(boxes[0].box, [100, 200, 300, 300]);
  assert.deepEqual(boxes[7].box, [300, 500, 500, 600]);
  assert.equal(boxes[7].label, "Item #8");
});

test("gridBoxes defaults to the whole image and tolerates string inputs", () => {
  const boxes = gridBoxes("3", "", FULL_FRAME);
  assert.equal(boxes.length, 3);
  assert.deepEqual(boxes[2].box, [667, 0, 1000, 1000]);
});

test("moveFrame keeps the size and stays inside the image", () => {
  assert.deepEqual(moveFrame([100, 100, 300, 400], 50, -20), [80, 150, 280, 450]);
  assert.deepEqual(moveFrame([100, 100, 300, 400], 5000, 5000), [800, 700, 1000, 1000]);
  assert.deepEqual(moveFrame([100, 100, 300, 400], -5000, -5000), [0, 0, 200, 300]);
});

test("resizeFrame moves only the dragged corner and keeps a minimum size", () => {
  assert.deepEqual(resizeFrame([0, 0, 1000, 1000], "br", -500, -600), [0, 0, 400, 500]);
  assert.deepEqual(resizeFrame([200, 200, 600, 600], "tl", 100, 50), [250, 300, 600, 600]);
  const tiny = resizeFrame([200, 200, 600, 600], "br", -9999, -9999);
  assert.deepEqual(tiny, [200, 200, 200 + MIN_FRAME_SIDE, 200 + MIN_FRAME_SIDE]);
  assert.deepEqual(resizeFrame([200, 200, 600, 600], "tr", 9999, -9999), [0, 200, 600, 1000]);
});

test("frameHit: corners first, then inside, else nothing", () => {
  const frame = [250, 250, 750, 750]; // canvas 800×400 → x 200–600, y 100–300
  assert.equal(frameHit(frame, 205, 104, 800, 400), "tl");
  assert.equal(frameHit(frame, 598, 296, 800, 400), "br");
  assert.equal(frameHit(frame, 400, 200, 800, 400), "move");
  assert.equal(frameHit(frame, 50, 50, 800, 400), null);
});

test("gridsBoxes numbers cells across every grid", () => {
  const boxes = gridsBoxes([
    { frame: [0, 0, 1000, 500], rows: 2, cols: 4 },
    { frame: [0, 500, 1000, 1000], rows: 2, cols: 4 },
  ]);
  assert.equal(boxes.length, 16);
  assert.equal(boxes[15].label, "Item #16");
  assert.deepEqual(boxes[8].box, [0, 500, 500, 625]);
  assert.equal(new Set(boxes.map((b) => b.id)).size, 16);
});

test("duplicateFrame goes beside, then below, then nudges", () => {
  assert.deepEqual(duplicateFrame([100, 50, 400, 450]), [100, 470, 400, 870]);
  assert.deepEqual(duplicateFrame([0, 0, 400, 800]), [420, 0, 820, 800]);
  const whole = duplicateFrame([0, 0, 1000, 1000]);
  assert.deepEqual(whole, [0, 0, 1000, 1000]);
});
