// Split › Grid: the grid is ONE frame the seller moves and resizes; the cells are always
// rows × cols even pieces of it (user, 2026-11-30: "drag and drop the whole grid, as well as
// resize it … divide a smaller portion of an image into 8 photos"). Before this every cell
// was its own box and dragging moved one cell. Same model as iOS PhotoToolsView's
// `gridFrame`. Boxes use the split editors' [ymin, xmin, ymax, xmax] in 0–1000 units.

export const FULL_FRAME = [0, 0, 1000, 1000];
export const MIN_FRAME_SIDE = 40;

const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

/** rows × cols boxes filling `frame`, labelled "Item #1"… row by row. */
export function gridBoxes(rows, cols, frame = FULL_FRAME, idPrefix = "grid") {
  const r = Math.max(1, parseInt(rows, 10) || 1);
  const c = Math.max(1, parseInt(cols, 10) || 1);
  const [ymin, xmin, ymax, xmax] = frame;
  const cellH = (ymax - ymin) / r;
  const cellW = (xmax - xmin) / c;
  const out = [];
  for (let i = 0; i < r; i++) {
    for (let j = 0; j < c; j++) {
      out.push({
        id: `${idPrefix}-${i}-${j}`,
        label: `Item #${i * c + j + 1}`,
        box: [
          Math.round(ymin + i * cellH),
          Math.round(xmin + j * cellW),
          i === r - 1 ? ymax : Math.round(ymin + (i + 1) * cellH),
          j === c - 1 ? xmax : Math.round(xmin + (j + 1) * cellW),
        ],
      });
    }
  }
  return out;
}

/** `frame` moved by (dx, dy) units, kept inside the image at the same size. */
export function moveFrame(frame, dx, dy) {
  const [ymin, xmin, ymax, xmax] = frame;
  const h = ymax - ymin;
  const w = xmax - xmin;
  const y = clamp(ymin + dy, 0, 1000 - h);
  const x = clamp(xmin + dx, 0, 1000 - w);
  return [Math.round(y), Math.round(x), Math.round(y + h), Math.round(x + w)];
}

/** `frame` with one corner ("tl" | "tr" | "bl" | "br") dragged by (dx, dy); never
 *  smaller than MIN_FRAME_SIDE and never past the image edge or the opposite corner. */
export function resizeFrame(frame, handle, dx, dy) {
  let [ymin, xmin, ymax, xmax] = frame;
  if (handle.includes("t")) ymin = clamp(ymin + dy, 0, ymax - MIN_FRAME_SIDE);
  if (handle.includes("b")) ymax = clamp(ymax + dy, ymin + MIN_FRAME_SIDE, 1000);
  if (handle.includes("l")) xmin = clamp(xmin + dx, 0, xmax - MIN_FRAME_SIDE);
  if (handle.includes("r")) xmax = clamp(xmax + dx, xmin + MIN_FRAME_SIDE, 1000);
  return [Math.round(ymin), Math.round(xmin), Math.round(ymax), Math.round(xmax)];
}

/** What a press at canvas pixel (x, y) grabs: a corner, "move" (inside) or null. */
export function frameHit(frame, x, y, canvasW, canvasH, tolerancePx = 16) {
  const [ymin, xmin, ymax, xmax] = frame;
  const left = (xmin / 1000) * canvasW;
  const right = (xmax / 1000) * canvasW;
  const top = (ymin / 1000) * canvasH;
  const bottom = (ymax / 1000) * canvasH;
  const corners = { tl: [left, top], tr: [right, top], bl: [left, bottom], br: [right, bottom] };
  for (const [name, [cx, cy]] of Object.entries(corners)) {
    if (Math.abs(x - cx) <= tolerancePx && Math.abs(y - cy) <= tolerancePx) return name;
  }
  if (x >= left && x <= right && y >= top && y <= bottom) return "move";
  return null;
}

// ── Several grids (Duplicate grid, 2026-11-30, mock
// https://claude.ai/artifact/YK9C2cndEmMvc23XccoUrZ: two photocard sheets in one photo).
// A grid is { frame, rows, cols }; the steppers and Delete act on the selected one.

/** Every grid's cells in grid order, labelled "Item #1"… across all of them. */
export function gridsBoxes(grids) {
  const out = [];
  grids.forEach((g, gi) => {
    for (const cell of gridBoxes(g.rows, g.cols, g.frame, `grid${gi}`)) {
      out.push({ ...cell, label: `Item #${out.length + 1}` });
    }
  });
  return out;
}

/** Where a copy of `frame` goes: beside it on the right, else below, else left, else
 *  above (small gap); if none fits, nudged down-right inside the image. Same rule as
 *  iOS PhotoToolsGeometry.duplicated. */
export function duplicateFrame(frame) {
  const [ymin, xmin, ymax, xmax] = frame;
  const h = ymax - ymin;
  const w = xmax - xmin;
  const gap = 20;
  const candidates = [
    [ymin, xmax + gap],
    [ymax + gap, xmin],
    [ymin, xmin - gap - w],
    [ymin - gap - h, xmin],
  ];
  for (const [y, x] of candidates) {
    if (y >= 0 && x >= 0 && y + h <= 1000 && x + w <= 1000) return [y, x, y + h, x + w];
  }
  return moveFrame(frame, 50, 50);
}
