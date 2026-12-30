// "Auto-lower price" as the product page and tiles show it. The server does the lowering
// (functions/auto_lower.js); the app has the same rules and wording in Data/AutoLower.swift.
export const INTERVALS = [3, 5, 7, 14, 30];
const DAY = 24 * 3600 * 1000;

const money = (n) => `$${Number.isInteger(n) ? n : n.toFixed(2)}`;
const day = (ms) => new Date(ms).toLocaleDateString("en-US", { month: "short", day: "numeric" });

/** Why this setting can't be saved, or null. `setting` null = off. */
export function autoLowerError(setting, price) {
  if (!setting) return null;
  if (!(setting.amount > 0)) return "Enter how much to lower the price by.";
  if (!(setting.minPrice > 0)) return "Enter a minimum price.";
  if (price > 0 && setting.minPrice > price) return "The minimum must be below the price.";
  return null;
}

/**
 * One line about what will happen: {text, warn}. `product` is the product as it will read
 * after Save; `saved` the stored one, whose planned date still holds when nothing that
 * moves it was edited.
 */
export function autoLowerSummary(product, { saved = product, now = Date.now() } = {}) {
  const setting = product?.autoLower;
  if (!setting) return null;
  const price = Number(product.listingPrice);
  const error = autoLowerError(setting, price);
  if (error) return { text: error, warn: true };
  if (!(price > 0)) return { text: "Set a price first.", warn: true };

  const { amount, everyDays, minPrice } = setting;
  let text;
  if (price <= minPrice) text = "At your minimum price.";
  else {
    const drops = Math.ceil((price - minPrice) / amount - 1e-9);
    const next = money(Math.max(minPrice, Math.round((price - amount) * 100) / 100));
    if (product.isDraft) {
      text = `Drops to ${next} ${everyDays} days after you post it, down to ${money(minPrice)} after ${drops * everyDays} days.`;
    } else {
      const same = saved?.listingPrice === product.listingPrice && saved?.autoLower?.everyDays === everyDays;
      const at = (same && saved?.autoLowerState?.nextAt) || now + everyDays * DAY;
      text = `Next drop ${day(at)} to ${next}.`;
      if (drops > 1) text += ` Reaches ${money(minPrice)} on ${day(at + (drops - 1) * everyDays * DAY)}.`;
    }
  }
  const paid = Number(product.sourcePrice);
  const underCost = paid > 0 && minPrice < paid;
  if (underCost) text += ` The minimum is below the ${money(paid)} you paid.`;
  return { text, warn: underCost };
}

/** What the last drop couldn't finish, for the product page. [] = nothing. */
export function autoLowerProblems(product) {
  if (!product?.autoLower) return [];
  const out = product.autoLowerState?.error ? [`Last drop not updated everywhere, trying again within a day. ${product.autoLowerState.error}`] : [];
  if (product.mercariPrice?.items?.length) out.push("Mercari updates when you open the Wonni app on your phone.");
  return out;
}

/** " · $38 on Jan 2" after a tile's price, or "". */
export function nextDropText(product) {
  const { nextAt, nextPrice } = product?.autoLowerState ?? {};
  return product?.autoLower && nextAt && nextPrice > 0 ? ` · ${money(nextPrice)} on ${day(nextAt)}` : "";
}
