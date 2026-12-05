import { doc, deleteDoc } from "firebase/firestore";
import { db } from "../firebase";
import { platformName } from "./platforms.js";

// Wonni is the master listing (see CLAUDE.md's eBay listing lifecycle
// section): deleting it here means "stop selling this item everywhere," not
// "delete just the Wonni record" — leaving eBay/Etsy live would just get
// Wonni silently re-created the next time any platform is posted (postToWonni
// always posts to Wonni first). Shared by the single-product delete
// (ProductDetail) and the bulk delete (Dashboard select-mode toolbar).
const DELETE_FNS = { ebay: "ebayDeleteListing", etsy: "etsyDeleteListing", tiktok: "tiktokDeleteListing" };

// Any sign of an eBay listing, not just status "active": a status overwritten by a
// failed edit or never written (old app posts) still has a live listing behind it.
// Same test as ebayDeleteListing's own `hasEbay`.
export function hasEbayListing(product) {
  const st = product?.crossPostStatus?.ebay;
  return product?.ebayStatus === "active" || st === "active" || st === "posted"
    || !!(product?.crossPostListingIds?.ebay || product?.ebayListingId || product?.ebayOfferId || product?.ebayInventoryItemGroupKey);
}

export function liveApiPlatforms(product) {
  return [
    hasEbayListing(product) ? "ebay" : null,
    (product?.etsyStatus === "active" || product?.crossPostStatus?.etsy === "active" || product?.crossPostStatus?.etsy === "posted") ? "etsy" : null,
    // tiktokCreateListing writes crossPostStatus.tiktok; `tiktokStatus` is a legacy
    // field nothing writes anymore, so checking only it left TikTok listings live.
    (product?.tiktokStatus === "active" || product?.crossPostStatus?.tiktok === "active") ? "tiktok" : null,
  ].filter(Boolean);
}

export function isLiveOnMercari(product) {
  return product?.crossPostStatus?.mercari === "active" || !!product?.crossPostListingIds?.mercari || !!product?.mercariListingId
    || (product?.variants ?? []).some((v) => v?.crossPostListingIds?.mercari || v?.mercariListingId);
}

export function platformNoteFor(product) {
  const platforms = liveApiPlatforms(product);
  const onMercari = isLiveOnMercari(product);
  if (!platforms.length && !onMercari) return "";
  const names = [...platforms.map((p) => platformName(p)), onMercari ? "Mercari" : null].filter(Boolean);
  return ` This will also remove it from ${names.join(", ")}.`;
}

// The confirm(s) before deleting one product: names the platforms it comes off, and asks
// again when it is on Mercari (removed by hand). Shared by ProductDetail and the
// Products tile menu so they can't drift apart.
export function confirmDeleteProduct(product) {
  if (!window.confirm(`Delete "${product?.title ?? "this product"}"?${platformNoteFor(product)} This can't be undone.`)) return false;
  return !isLiveOnMercari(product)
    || window.confirm("Mercari has no automatic delete yet — you'll need to remove that listing manually on Mercari. Continue deleting from Wonni?");
}

// Deletes eBay/Etsy/TikTok listings for one product (Mercari has no delete
// API — callers must warn + confirm separately before calling this), then
// the Firestore doc itself. Does not delete the doc if any platform delete
// fails, so a retry can pick up where it left off.
export async function deleteProductEverywhere(product, callFunction) {
  const productId = product.id;
  const platforms = liveApiPlatforms(product);
  const results = await Promise.allSettled(
    platforms.map((p) => callFunction(DELETE_FNS[p])({ productId }))
  );
  const failed = platforms.filter((_, i) => results[i].status === "rejected");
  if (failed.length) {
    return {
      ok: false,
      error: `Couldn't remove "${product?.title ?? productId}" from ${failed.map((p) => platformName(p)).join(", ")} — delete it there manually, then try again.`,
    };
  }
  await deleteDoc(doc(db, "products", productId));
  return { ok: true };
}
