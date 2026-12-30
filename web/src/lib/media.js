// Shared image-array helpers used by both ProductDetail's page-local media
// editing and the app-wide background media job queue (mediaJobQueue.jsx) —
// kept here (rather than in ProductDetail.jsx) so the queue module can import
// them without a circular import.

export function normalizeImageAssets(product) {
  if (!product) return [];
  if (Array.isArray(product.imageAssets) && product.imageAssets.length) {
    return product.imageAssets
      .filter(Boolean)
      .map((image, index) => {
        const url = typeof image === "string" ? image : image?.url ?? "";
        return {
          id: (typeof image === "object" && image?.id) ? image.id : `${url || "img"}-${index}`,
          url: url || "",
          sourceUrl: (typeof image === "object" && image?.sourceUrl) ? image.sourceUrl : url || "",
          width: typeof image === "object" ? image?.width ?? null : null,
          height: typeof image === "object" ? image?.height ?? null : null,
          kind: typeof image === "object" ? image?.kind ?? "catalog" : "catalog",
          variantTags: (typeof image === "object" && Array.isArray(image?.variantTags)) ? image.variantTags : [],
        };
      })
      .filter((img) => img.url);
  }
  return (product.images ?? [])
    .filter((url) => typeof url === "string" && url)
    .map((url, index) => ({
      id: `${url}-${index}`, url, sourceUrl: url, width: null, height: null, kind: "catalog",
      variantTags: [],
    }));
}

// Puts a finished photo job's results into a photo list: a split replaces its photo in
// place, an upload goes at the end.
export function mergeJobImages(current, job, newImages) {
  if (job.type !== "split") return [...current, ...newImages];
  const idx = current.findIndex((img) => img.url === job.imageUrl || img.id === job.targetImageId);
  const at = idx !== -1 ? idx : current.length;
  return [...current.slice(0, at), ...newImages, ...current.slice(at + 1)];
}

// Normalizes an in-memory images array into the shape persisted to Firestore
// (images/imageAssets/listingImages all derive from this).
export function buildImagePayload(images) {
  return images.map((image, index) => ({
    id: image.id ?? `${image.url}-${index}`,
    url: image.url,
    sourceUrl: image.sourceUrl ?? image.url,
    width: image.width ?? null,
    height: image.height ?? null,
    kind: image.kind ?? "catalog",
    variantTags: Array.isArray(image.variantTags) ? image.variantTags : [],
  }));
}

// The URL to load a photo from when a canvas needs its pixels (crop, split, edit).
// Our bucket only started sending CORS headers on 2026-11-26 (storage.cors.json);
// Google's edge and the browser keep copies fetched without them for up to an hour,
// and a canvas load that hits one of those copies is refused. A query param gives the
// canvas its own cache entry. Other hosts are left as they are.
export function corsImageUrl(url) {
  if (typeof url !== "string" || !/^https:\/\/(storage|firebasestorage)\.googleapis\.com\//.test(url)) return url;
  return `${url}${url.includes("?") ? "&" : "?"}cors=1`;
}
