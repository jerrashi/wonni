// The app's five item conditions — same list as functions/conditions.js and iOS
// ItemCondition.choices (user rule 2026-12-10): "new without tags" is Like new,
// "poor" is Fair, For parts stays its own value (eBay: does not work).

export const CONDITIONS = [
  ["new", "New"],
  ["likenew", "Like new"],
  ["good", "Good"],
  ["fair", "Fair"],
  ["forparts", "For parts"],
];

const ALIASES = {
  new: "new", newwithtags: "new", brandnew: "new", sealed: "new",
  likenew: "likenew", newwithouttags: "likenew", newother: "likenew", mint: "likenew",
  good: "good", used: "good", preowned: "good",
  fair: "fair", poor: "fair", acceptable: "fair",
  forparts: "forparts", forpartsornotworking: "forparts", notworking: "forparts",
};

/** Any stored / legacy value → one of CONDITIONS' values, or null. */
export function normalizeCondition(raw) {
  if (typeof raw !== "string") return null;
  return ALIASES[raw.toLowerCase().replace(/[^a-z]/g, "")] || null;
}

export function conditionLabel(raw) {
  const v = normalizeCondition(raw);
  return CONDITIONS.find(([k]) => k === v)?.[1] ?? null;
}
