// One list of selling platforms: id (as stored in Firestore), names, brand color, emoji.
// Every screen reads names and colors from here. iOS has the same values in
// wonni/wonni/Views/DesignSystem.swift `PlatformBrand` — change both together.

export const PLATFORMS = {
  wonni: { id: "wonni", name: "Wonni", shortName: "Wonni", color: "#8b5cf6", icon: "🟣" },
  ebay: { id: "ebay", name: "eBay", shortName: "eBay", color: "#0064d2", icon: "🔵" },
  etsy: { id: "etsy", name: "Etsy", shortName: "Etsy", color: "#f97316", icon: "🟠" },
  mercari: { id: "mercari", name: "Mercari", shortName: "Mercari", color: "#e11d48", icon: "🔴" },
  // TikTok's brand is black; var(--text) keeps it readable in dark mode.
  tiktok: { id: "tiktok", name: "TikTok Shop", shortName: "TikTok", color: "var(--text)", icon: "⚫" },
  facebook: { id: "facebook", name: "Facebook Marketplace", shortName: "FB", color: "#1877f2", icon: "🔵" },
  manual: { id: "manual", name: "In Person", shortName: "In Person", color: "#64748b", icon: "⚪" },
};

const fallback = (id) => ({ id, name: id, shortName: id, color: "var(--muted)", icon: "⚪" });

export const platformInfo = (id) => PLATFORMS[id] || fallback(id);
export const platformName = (id) => platformInfo(id).name;
export const platformShortName = (id) => platformInfo(id).shortName;
export const platformColor = (id) => platformInfo(id).color;

// Where a product can be posted from the Post / Bulk post dialogs, in display order.
// requiresConnected: the user must link the account in Settings first.
export const POSTABLE_PLATFORMS = [
  { ...PLATFORMS.wonni, locked: true, requiresConnected: false },
  { ...PLATFORMS.ebay, requiresConnected: true },
  { ...PLATFORMS.etsy, requiresConnected: true },
  { ...PLATFORMS.mercari, requiresConnected: false },
  { ...PLATFORMS.tiktok, requiresConnected: true },
];
