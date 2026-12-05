// Sold-out products leave the main Products list and sit in a collapsed "N Sold Out"
// section at the bottom, same as the app's Profile (ProfileView soldOutSection).
// The signal is the server's: sales.js sets products/{id}.saleStatus = "sold" when the
// whole product hits 0 (a sale, "Mark as out of stock", bulk quantity 0) and "active"
// again on restock. Drafts are never sold out.

export const isSoldOut = (p) => p?.saleStatus === "sold" && p?.isDraft !== true;

/** [inStock, soldOut], each keeping the incoming order. */
export function splitSoldOut(products) {
  const inStock = [];
  const soldOut = [];
  for (const p of products) (isSoldOut(p) ? soldOut : inStock).push(p);
  return [inStock, soldOut];
}

/** Restock quantity to offer: what it had before it sold out (app: RestockSheet.startingQuantity). */
export function startingRestockQuantity(p) {
  const n = Number(p?.quantityBeforeSoldOut ?? p?.quantity) || 1;
  return Math.min(999, Math.max(1, Math.round(n)));
}
