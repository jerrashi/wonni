// Split › Grid state shared by ProductDetail's SplitEditor and CreateDraftModal: one or
// more grids, each { frame, rows, cols } moved / resized as a whole; the rows × cols
// inputs, Duplicate grid and Delete act on the selected one. Geometry: lib/gridSplit.js.
import { useState } from "react";
import { gridsBoxes, duplicateFrame, moveFrame, resizeFrame, frameHit, FULL_FRAME } from "../lib/gridSplit";

export function useGridSplit(setBoxes, initial = { rows: 3, cols: 3 }) {
  const [grids, setGridsState] = useState([{ frame: FULL_FRAME, ...initial }]);
  const [selectedGrid, setSelectedGrid] = useState(0);
  const current = grids[selectedGrid] ?? grids[0];

  function setGrids(next, selected = selectedGrid) {
    setGridsState(next);
    setSelectedGrid(Math.min(selected, next.length - 1));
    setBoxes(gridsBoxes(next));
  }

  return {
    grids,
    selectedGrid,
    current,
    /** Re-lay the boxes from the grids (switching into Grid mode). */
    apply: () => setBoxes(gridsBoxes(grids)),
    /** Change the selected grid's rows / cols. */
    update(change) {
      setGrids(grids.map((g, i) => (i === selectedGrid ? { ...g, ...change } : g)));
    },
    duplicate() {
      const copy = { ...current, frame: duplicateFrame(current.frame) };
      setGrids([...grids, copy], grids.length);
    },
    remove() {
      if (grids.length < 2) return;
      setGrids(grids.filter((_, i) => i !== selectedGrid), grids.length - 2);
    },
    reset() {
      setGrids([{ frame: FULL_FRAME, rows: current.rows, cols: current.cols }], 0);
    },
    isWholePhoto: grids.length === 1 && grids[0].frame.join() === FULL_FRAME.join(),
    /** What a press grabs, topmost grid first: { index, handle } or null. Selects it. */
    hit(x, y, w, h, tolerance) {
      for (let i = grids.length - 1; i >= 0; i--) {
        const handle = frameHit(grids[i].frame, x, y, w, h, tolerance);
        if (handle) {
          setSelectedGrid(i);
          return { index: i, handle, startFrame: grids[i].frame };
        }
      }
      return null;
    },
    /** A drag in 0–1000 units from a `hit` result. */
    drag({ index, handle, startFrame }, du, dv) {
      const frame = handle === "move" ? moveFrame(startFrame, du, dv) : resizeFrame(startFrame, handle, du, dv);
      setGrids(grids.map((g, i) => (i === index ? { ...g, frame } : g)), index);
    },
  };
}

/** Draws every grid's frame and corner dots; the selected one is thicker. */
export function drawGridFrames(ctx, grids, selectedGrid, w, h) {
  grids.forEach((g, i) => {
    const [fy0, fx0, fy1, fx1] = g.frame;
    const gx = (fx0 / 1000) * w, gy = (fy0 / 1000) * h;
    const gw = ((fx1 - fx0) / 1000) * w, gh = ((fy1 - fy0) / 1000) * h;
    const selected = i === selectedGrid && grids.length > 1;
    ctx.strokeStyle = selected ? "#0a84ff" : "#4f46e5";
    ctx.lineWidth = selected ? 5 : 3;
    ctx.strokeRect(gx, gy, gw, gh);
    [[gx, gy], [gx + gw, gy], [gx, gy + gh], [gx + gw, gy + gh]].forEach(([hx, hy]) => {
      ctx.fillStyle = "#ffffff";
      ctx.strokeStyle = "#4f46e5";
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(hx, hy, 7, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
    });
  });
}
