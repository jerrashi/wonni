// Mercari item ids ("m" + digits) out of whatever was pasted: a listing URL, the app's
// share text ("Check out … https://www.mercari.com/us/item/m123…"), or a bare id.
// Same rule as iOS PostToPlan.parseMercariItemId. Short links (merc.li) can't be
// followed from the browser, so they return null and the caller asks for the full URL.
export function parseMercariId(input) {
  const text = String(input ?? "").trim();
  if (!text) return null;
  const inUrl = text.match(/\/item\/(m[A-Za-z0-9]+)/);
  if (inUrl) return inUrl[1];
  const bare = text.match(/(?:^|[^A-Za-z0-9])(m\d{6,})(?![A-Za-z0-9])/);
  return bare ? bare[1] : null;
}

export const mercariItemUrl = (id) => `https://www.mercari.com/us/item/${id}/`;

/**
 * Product-level Mercari link, the fields every client reads (iOS
 * ProductRepository.mirrorMercariPosted / clearMercariPosted). Dotted paths for updateDoc.
 * `id` null = unlink. `deleteField` is firestore's deleteField().
 */
export function mercariLinkPatch(id, deleteField) {
  if (!id) {
    return {
      "crossPostStatus.mercari": deleteField(),
      "crossPostListingIds.mercari": deleteField(),
      "crossPostUrls.mercari": deleteField(),
    };
  }
  return {
    "crossPostStatus.mercari": "active",
    "crossPostListingIds.mercari": id,
    "crossPostUrls.mercari": mercariItemUrl(id),
  };
}
