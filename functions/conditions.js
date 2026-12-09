/**
 * The app's item conditions — ONE list for every client and platform (user
 * decision 2026-12-10, mock: Wonni Mocks › Row fields + remove background).
 *
 *   new | likenew | good | fair | forparts
 *
 * Merged on purpose: "new without tags" is Like new (Mercari already posted it
 * that way), and "poor" is Fair (eBay "Acceptable"). "For parts" stays its own
 * value because eBay's FOR_PARTS_OR_NOT_WORKING tells buyers the item does not
 * work — before this, every "poor" item posted to eBay as for-parts.
 *
 * Stored docs may still hold "poor", "newWithoutTags", "forParts" etc.; every
 * read goes through `normalizeCondition`, so no backfill is needed.
 */

const CONDITIONS = ["new", "likenew", "good", "fair", "forparts"];

const CONDITION_LABELS = {
  new: "New", likenew: "Like new", good: "Good", fair: "Fair", forparts: "For parts",
};

const ALIASES = {
  new: "new", newwithtags: "new", brandnew: "new", sealed: "new",
  likenew: "likenew", newwithouttags: "likenew", newother: "likenew", mint: "likenew",
  good: "good", used: "good", preowned: "good",
  fair: "fair", poor: "fair", acceptable: "fair",
  forparts: "forparts", forpartsornotworking: "forparts", notworking: "forparts",
};

/** Any stored / AI / legacy value → one of CONDITIONS, or null when unknown. */
function normalizeCondition(raw) {
  if (typeof raw !== "string") return null;
  return ALIASES[raw.toLowerCase().replace(/[^a-z]/g, "")] || null;
}

module.exports = { CONDITIONS, CONDITION_LABELS, normalizeCondition };
