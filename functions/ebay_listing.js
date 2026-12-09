const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { isSharedPool } = require("./quantity_model");
const { ebayVariationNames } = require("./variation_names");
const { platformView, resolvedVariantPrice, orderValuesLike } = require("./variation_model");
const { photoGroups, imageVariesBy, variantPhotos, galleryPhotos } = require("./variation_photos");
const admin = require("firebase-admin");
const { ebayRequest, ebayApiHost, EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, EBAY_ENV, throwIfCredentialsRejected } = require("./ebay_auth");
const {
  toEbayInventoryProduct, canonicalDescription, listingImagesFor, buildEbayVariations,
  resolveListingPrice, variantPriceOr,
} = require("./platform_adapters");
const { fillBlankFieldsInline, geminiApiKey } = require("./listing_fields");
const { parseConditionPolicy, cardCondition } = require("./ebay_condition");
const { normalizeCondition } = require("./conditions");
const { fitTitle, ebayDuplicateOf, resolveEbayDuplicate } = require("./duplicate_titles");

const MARKETPLACE_ID = "EBAY_US";

// Price model: `product.listingPrice` is the single cross-platform list price
// (see platform_adapters.resolveListingPrice). A variant's own `price` is a
// deliberate per-variant override; blank ⇒ it follows `listingPrice`. Cost
// fields (`sourceCost` / `sourcePrice`) are never part of pricing.

// eBay requires a package weight on every inventory item to publish an offer
// (error 25020). Use the product's weight (lbs + oz, or a fractional lbs);
// when unset, fall back to the app's own documented default — a 6 oz light
// package, the same default ProductDetail shows in the shipping row.
// Dimensions are included only when all three are present.
// eBay models weight as whole pounds + ounces. A fractional POUND under 1 lb
// (a 1 oz trading card = 0.063) comes back as error 25020 "package weight is
// not valid" at publish (seen live 2026-10-20: every card failed, every item at
// 0.25 lb or more posted), so anything under a pound goes as whole OUNCEs,
// never less than 1.
function ebayPackageWeightAndSize(product) {
  const lbs = Number(product.weightLbs);
  const oz = Number(product.weightOz);
  let totalLbs = (Number.isFinite(lbs) ? lbs : 0) + (Number.isFinite(oz) ? oz : 0) / 16;
  if (!(totalLbs > 0)) totalLbs = 0.375; // 6 oz
  const pkg = totalLbs < 1
    ? { weight: { value: Math.max(1, Math.ceil(totalLbs * 16 - 1e-9)), unit: "OUNCE" } }
    : { weight: { value: Math.round(totalLbs * 1000) / 1000, unit: "POUND" } };
  const [l, w, h] = [product.lengthIn, product.widthIn, product.heightIn].map(Number);
  if ([l, w, h].every((n) => Number.isFinite(n) && n > 0)) {
    pkg.dimensions = { length: l, width: w, height: h, unit: "INCH" };
  }
  return pkg;
}

// eBay stable SKU for a variant. `productId::variantId` — survives variant
// reorder/delete (Firestore ids are ~20 chars, well under eBay's 64).
// eBay SKUs must be alphanumeric and <= 50 chars (err 25707). Firestore doc
// ids are a fixed 20 alphanumeric chars, so `productId` + a stripped variant
// id can't collide across products and stays well under the limit.
function variantSkuFor(productId, variant, index) {
  const vid = String(variant?.id ?? variant?.sku ?? `v${index}`).replace(/[^A-Za-z0-9]/g, "");
  return `${productId}${vid}`.slice(0, 50);
}

// Build a `/sell/inventory/v1/offer` body. `forUpdate` omits the immutable
// keys (sku/marketplaceId/format) that eBay's updateOffer (EbayOfferDetailsWithId)
// rejects — only createOffer (EbayOfferDetailsWithKeys) accepts them. This is
// also why an AUCTION vs FIXED_PRICE choice (ebayFormat below) can only ever
// take effect on CREATE — see ebaySetListingFormat's own comment for why
// there's no "convert a live offer" path.
function buildEbayOfferPayload(
  { sku, price, quantity, categoryId, description, listingPolicies, merchantLocationKey, ebayFormat },
  { forUpdate = false } = {}
) {
  const payload = {
    availableQuantity: quantity,
    categoryId,
    listingDescription: description,
    listingPolicies,
    merchantLocationKey,
    // Always the real sell price. NEVER minimumAdvertisedPrice — that's eBay's
    // MAP-policy field, not a price, and setting it instead of `price` is why
    // multi-variant publishes used to fail with error 25016.
    pricingSummary: { price: { value: Number(price).toFixed(2), currency: "USD" } },
  };
  if (!forUpdate) {
    payload.sku = sku;
    payload.marketplaceId = MARKETPLACE_ID;
    if (ebayFormat?.format === "AUCTION") {
      payload.format = "AUCTION";
      payload.listingDuration = ebayFormat.listingDuration;
      payload.pricingSummary = {
        auctionStartPrice: { value: Number(ebayFormat.auctionStartPrice).toFixed(2), currency: "USD" },
        ...(ebayFormat.auctionReservePrice ? { auctionReservePrice: { value: Number(ebayFormat.auctionReservePrice).toFixed(2), currency: "USD" } } : {}),
        // Buy-It-Now alongside an auction rides on the plain `price` field.
        ...(ebayFormat.buyItNowPrice ? { price: { value: Number(ebayFormat.buyItNowPrice).toFixed(2), currency: "USD" } } : {}),
      };
    } else {
      payload.format = "FIXED_PRICE";
      payload.listingDuration = "GTC";
    }
  }
  return payload;
}

// GET an offer by id, returning null (instead of throwing) when eBay says it's
// gone — the signal that the user deleted the listing on eBay directly, or
// eBay purged a long-unpublished offer, so we should create a fresh one.
async function getOfferOrNull(uid, offerId) {
  try {
    return await ebayRequest(uid, "GET", `/sell/inventory/v1/offer/${offerId}`);
  } catch (e) {
    const gone = e.status === 404
      || e.ebayErrors?.some((x) => [25713, 25710].includes(x.errorId));
    if (gone) return null;
    throw e;
  }
}

// Wonni's own total stock for diffing against eBay. Shared pool =
// one master number; otherwise sum the per-variant buckets.
function wonniTotalQuantity(product) {
  if (isSharedPool(product)) return product.quantity ?? 0;
  return product.variants?.reduce((sum, v) => sum + (v.quantity ?? 0), 0) ?? (product.quantity ?? 1);
}

// Live title/price/quantity for a multi-variant listing, read directly from
// the doc's own stored pointers (inventory_item_group + each variant's own
// offer) — mirrors the already-correct pattern in `ebayGetListing`.
// Deliberately does NOT go through `resolveEbayOffer`: its `bulk_migrate_listing`
// step 409s with "already migrated" (errorId 25002) for every listing Wonni
// itself posted via the Inventory API, since there's nothing to migrate —
// that's expected, not a failure. It then silently fell through to a
// SKU/title search that can latch onto an unrelated stale offer (confirmed
// via prod logs 2026-09-16: it kept resolving a pre-variant-SKU-scheme offer
// under the bare productId SKU instead of any of the listing's real, current
// per-variant offers). When the doc already knows its own group key + offer
// IDs, use them directly — `resolveEbayOffer` is for recovery only (a lost
// pointer, or a pre-Inventory-API legacy listing).
// Every item group of a posted product ({groupKey, group|null}), first group
// first. A product split across several eBay listings has one per listing.
async function fetchEbayGroups(uid, product, productId) {
  return Promise.all(groupKeysOf(product, productId).map(async (groupKey) => ({
    groupKey,
    group: await ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item_group/${encodeURIComponent(groupKey)}`)
      .catch((e) => { if (e.status !== 404) throw e; return null; }),
  })));
}

async function readMultiVariantEbayData(uid, product) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  // Split products have several groups; the first carries the title/photos
  // (later ones differ only by their " - Part N of M" suffix). Variant offers
  // below span ALL groups already, so quantity/price/ended see every listing.
  const [groups, perVariantOffers] = await Promise.all([
    product.ebayInventoryItemGroupKey ? fetchEbayGroups(uid, product, null) : [],
    Promise.all(variants.map((v) => (v.ebayOfferId ? getOfferOrNull(uid, v.ebayOfferId) : null))),
  ]);
  // Stock for variation listings lives on each variant's INVENTORY ITEM
  // (`availability.shipToLocationAvailability.quantity`); an offer's
  // `availableQuantity` is often absent, which made the old offer-only sum
  // read 0 for a listing that was actually in stock. Inventory item first,
  // offer as fallback.
  const perVariantItems = await Promise.all(variants.map((v) => (
    v.ebayVariantSku
      ? ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(v.ebayVariantSku)}`)
          .catch((e) => { if (e.status !== 404) throw e; return null; })
      : null
  )));
  const group = groups[0]?.group ?? null;
  const perVariantQty = variants.map((_, i) => {
    const q = perVariantItems[i]?.availability?.shipToLocationAvailability?.quantity
      ?? perVariantOffers[i]?.availableQuantity;
    return typeof q === "number" ? q : 0;
  });
  const firstOffer = perVariantOffers.find(Boolean) || null;
  // "Ended" = the user (or eBay) took the listing down directly on eBay,
  // outside Wonni — none of the offers we know about are still published.
  // Surfaced as upstream drift (Path 4 of the listing-lifecycle design in
  // CLAUDE.md), not an error: the sync-diff UI's existing "keep eBay
  // version" choice already means "match Wonni to what's live on eBay",
  // which for a gone listing is exactly "mark out of stock."
  const ended = !perVariantOffers.some((o) => o?.status === "PUBLISHED");
  return {
    title: stripGroupTitle(group?.title || ""),
    description: firstOffer?.listingDescription ?? group?.description ?? "",
    photoCount: group?.imageUrls?.length ?? 0,
    price: firstOffer?.pricingSummary?.price?.value != null ? parseFloat(firstOffer.pricingSummary.price.value) : null,
    // Shared pool: every variant offer carries the same master number, so
    // summing would multiply it by the variant count.
    quantity: isSharedPool(product)
      ? Math.max(0, ...perVariantQty)
      : perVariantQty.reduce((sum, q) => sum + q, 0),
    offerId: firstOffer?.offerId ?? null,
    listingId: firstOffer?.listing?.listingId ?? product.ebayListingId ?? null,
    ended,
  };
}

// True when the doc already knows its own multi-variant offer pointers —
// the signal to use `readMultiVariantEbayData` instead of `resolveEbayOffer`.
function hasKnownMultiVariantOffers(product) {
  return !!(product.ebayHasVariations && product.ebayInventoryItemGroupKey
    && Array.isArray(product.variants) && product.variants.some((v) => v.ebayOfferId));
}

// Create (or reuse) a fulfillment policy that matches `base` in every way
// except handling time. Named deterministically off the requested value so a
// later listing that wants the same handling time reuses it instead of
// spawning a duplicate every post.
async function cloneFulfillmentPolicyWithHandlingTime(uid, base, handlingTimeDays) {
  const name = `${base.name || "Wonni Shipping"} (${handlingTimeDays}d handling)`.slice(0, 64);
  try {
    const existing = await ebayRequest(
      uid, "GET",
      `/sell/account/v1/fulfillment_policy/get_by_policy_name?marketplace_id=${MARKETPLACE_ID}&name=${encodeURIComponent(name)}`
    );
    if (existing?.fulfillmentPolicyId) return existing;
  } catch (_) {
    // 404 = doesn't exist yet, fall through to create it.
  }
  try {
    const { fulfillmentPolicyId, ...rest } = base;
    const created = await ebayRequest(uid, "POST", "/sell/account/v1/fulfillment_policy", {
      ...rest,
      name,
      handlingTime: { value: handlingTimeDays, unit: "DAY" },
    });
    return created;
  } catch (e) {
    console.warn(`[getListingPolicies] Could not create ${handlingTimeDays}-day fulfillment policy, falling back to account default:`, e.message);
    return null;
  }
}

// First existing inventory location — eBay requires one to publish an offer.
async function getMerchantLocationKey(uid) {
  const result = await ebayRequest(uid, "GET", "/sell/inventory/v1/location?limit=1");
  const key = result?.locations?.[0]?.merchantLocationKey;
  if (!key) {
    throw new HttpsError(
      "failed-precondition",
      "No eBay inventory location found. Create one in Seller Hub (or via the Inventory API) with your ship-from address first."
    );
  }
  return key;
}

// eBay's Account API rejects a fulfillment policy's handlingTime above this.
// The web handling-time dropdown intentionally goes higher (matching Etsy's
// up-to-10-week options) since it's a shared cross-platform field — eBay
// just gets the closest value it can actually accept.
const EBAY_MAX_HANDLING_TIME_DAYS = 30;

// First business policy of each type — eBay offers require all three.
async function getListingPolicies(uid, handlingTimeDays) {
  if (typeof handlingTimeDays === "number" && handlingTimeDays > EBAY_MAX_HANDLING_TIME_DAYS) {
    handlingTimeDays = EBAY_MAX_HANDLING_TIME_DAYS;
  }
  const [fulfillment, payment, returns] = await Promise.all([
    ebayRequest(uid, "GET", `/sell/account/v1/fulfillment_policy?marketplace_id=${MARKETPLACE_ID}`),
    ebayRequest(uid, "GET", `/sell/account/v1/payment_policy?marketplace_id=${MARKETPLACE_ID}`),
    ebayRequest(uid, "GET", `/sell/account/v1/return_policy?marketplace_id=${MARKETPLACE_ID}`),
  ]);

  const fulfillmentPolicies = fulfillment?.fulfillmentPolicies || [];
  let matchingFulfillment = null;

  if (typeof handlingTimeDays === "number" && handlingTimeDays > 0) {
    matchingFulfillment = fulfillmentPolicies.find(
      (p) => p.handlingTime?.value === handlingTimeDays && p.handlingTime?.unit === "DAY"
    );
    // No account policy already has this handling time — picking
    // fulfillmentPolicies[0] here would silently ignore the value the user
    // chose (that's how a listing ended up back at the account default of
    // 1 business day). Clone the base policy with the requested handling
    // time instead of mutating a policy other listings may also use.
    if (!matchingFulfillment && fulfillmentPolicies[0]) {
      matchingFulfillment = await cloneFulfillmentPolicyWithHandlingTime(
        uid, fulfillmentPolicies[0], handlingTimeDays
      );
    }
  }

  const fulfillmentPolicyId = matchingFulfillment?.fulfillmentPolicyId
    || fulfillmentPolicies[0]?.fulfillmentPolicyId;
  const paymentPolicyId = payment?.paymentPolicies?.[0]?.paymentPolicyId;
  const returnPolicyId = returns?.returnPolicies?.[0]?.returnPolicyId;

  if (!fulfillmentPolicyId || !paymentPolicyId || !returnPolicyId) {
    throw new HttpsError(
      "failed-precondition",
      "Missing eBay business policies (shipping/payment/return). Opt in to business policies in Seller Hub and create one of each."
    );
  }
  return { fulfillmentPolicyId, paymentPolicyId, returnPolicyId };
}

// ── Listing format (function 1, docs/specs/2026-09-28-ebay-listing-management-api.md) ──
//
// A draft/publish-stage CHOICE, not a live toggle — eBay doesn't support
// converting a published offer between FIXED_PRICE and AUCTION in place
// (updateOffer 400s if format differs from creation), so this function
// validates + persists the choice onto the product doc; postSingleVariant
// reads it back at actual publish/create time (buildEbayOfferPayload).
//
// Pure validator, unit-testable without touching Firestore/eBay.
const EBAY_AUCTION_DURATIONS = ["DAYS_1", "DAYS_3", "DAYS_5", "DAYS_7", "DAYS_10"];
function validateListingFormatInput({ format, listingDuration, auctionStartPrice, hasVariations }) {
  if (format !== "AUCTION" && format !== "FIXED_PRICE") {
    return "format must be \"AUCTION\" or \"FIXED_PRICE\".";
  }
  if (format === "AUCTION") {
    if (hasVariations) {
      return "Multi-variant listings can't run as auctions (eBay auctions are single-quantity, single-SKU only).";
    }
    if (!EBAY_AUCTION_DURATIONS.includes(listingDuration)) {
      return `AUCTION requires listingDuration to be one of: ${EBAY_AUCTION_DURATIONS.join(", ")}.`;
    }
    if (typeof auctionStartPrice !== "number" || auctionStartPrice <= 0) {
      return "AUCTION requires a positive auctionStartPrice.";
    }
  }
  return null; // valid
}

exports.ebaySetListingFormat = onCall(
  { timeoutSeconds: 30 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId, format, listingDuration, auctionStartPrice, auctionReservePrice, buyItNowPrice } = request.data ?? {};
    if (!productId) throw new HttpsError("invalid-argument", "productId is required.");

    const docRef = admin.firestore().collection("products").doc(productId);
    const snap = await docRef.get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");
    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    const error = validateListingFormatInput({
      format, listingDuration, auctionStartPrice,
      hasVariations: !!product.ebayHasVariations,
    });
    if (error) throw new HttpsError("invalid-argument", error);

    // Already live on eBay under a different format — this function only
    // sets the draft-time choice, it never withdraws/republishes on its own
    // (see file header comment). Currently-live format is whatever was last
    // mirrored to ebayListingFormat by postSingleVariant/postMultiVariant.
    const isLive = product.crossPostStatus?.ebay === "active";
    if (isLive && product.ebayListingFormat && product.ebayListingFormat !== format) {
      throw new HttpsError(
        "failed-precondition",
        `This listing is already live as ${product.ebayListingFormat}. Withdraw it (ebayDeleteListing) before switching format, then re-post.`
      );
    }

    const update = {
      ebayListingFormat: format,
      ebayListingDuration: format === "AUCTION" ? listingDuration : admin.firestore.FieldValue.delete(),
      ebayAuctionStartPrice: format === "AUCTION" ? auctionStartPrice : admin.firestore.FieldValue.delete(),
      ebayAuctionReservePrice: format === "AUCTION" && auctionReservePrice ? auctionReservePrice : admin.firestore.FieldValue.delete(),
      ebayBuyItNowPrice: format === "AUCTION" && buyItNowPrice ? buyItNowPrice : admin.firestore.FieldValue.delete(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    await docRef.update(update);

    return {
      format,
      listingDuration: format === "AUCTION" ? listingDuration : "GTC",
      auctionStartPrice: format === "AUCTION" ? auctionStartPrice : null,
      auctionReservePrice: format === "AUCTION" ? (auctionReservePrice ?? null) : null,
      buyItNowPrice: format === "AUCTION" ? (buyItNowPrice ?? null) : null,
    };
  }
);

// ── Shipping rules (function 3, docs/specs/2026-09-28-ebay-listing-management-api.md) ──
//
// eBay's own unit is the fulfillment policy — this generalizes the existing
// clone-by-handling-time path (cloneFulfillmentPolicyWithHandlingTime, still
// used by ebayCreateListing's implicit auto-pick) into an explicit, named,
// user-driven rule.
//
// Naming convention (matches "X business days" already used above):
//   "{handlingTimeDays} business days - {itemType} - ${handlingCost} handling"
//   or, with no itemType: "{handlingTimeDays} business days - ${handlingCost} handling"
// Pure + unit-testable — no network, no eBay-specific formatting decisions
// buried where they can't be tested.
function buildShippingRuleName({ handlingTimeDays, handlingCost, itemType }) {
  const cost = Number(handlingCost).toFixed(2).replace(/\.00$/, "");
  const parts = [`${handlingTimeDays} business days`];
  if (itemType && String(itemType).trim()) parts.push(String(itemType).trim());
  parts.push(`$${cost} handling`);
  return parts.join(" - ").slice(0, 64); // eBay policy name length limit
}

// eBay's own caps (Account API ShippingOption/ShippingService docs): up to 4
// domestic shipping services and up to 5 international, each differentiated
// by sortOrder — this is what lets a seller show a buyer a menu of ship
// speeds (e.g. USPS First Class + Ground Advantage + Priority) on one policy.
const EBAY_MAX_DOMESTIC_SERVICES = 4;
const EBAY_MAX_INTERNATIONAL_SERVICES = 5;

// eBay's fulfillment policy has no separate "handling fee" field — sellers
// bake it directly into the buyer-visible shipping cost. `handlingCost` is
// therefore applied as the shippingCost on every service this rule sets
// (domestic and international alike), not layered on top of some other base
// rate — that's the most honest mapping available in eBay's model, and it
// matches the rule's single "$X handling" name (see buildShippingRuleName):
// one cost per rule, not a per-service price ladder.
//
// preferredDomesticServices / preferredInternationalServices, when given,
// become that rule's shipping services (service codes as plain strings, or
// {service, carrier} objects when a specific carrier code matters). When
// both are omitted, the rule reuses the account's existing default policy's
// shippingOptions structure (categoryTypes + shippingServices list) so eBay
// still gets a valid policy — same fallback-to-account-default pattern
// getListingPolicies already relies on — but overwrites the first service's
// cost with handlingCost so the rule's own inputs still take effect.
function buildServiceEntries(services, costValue) {
  return (services || []).map((svc, i) => {
    const isObj = svc && typeof svc === "object";
    const code = isObj ? svc.service : svc;
    const carrier = isObj ? svc.carrier : undefined;
    return {
      sortOrder: i + 1,
      shippingCarrierCode: carrier || undefined,
      shippingServiceCode: code,
      shippingCost: { value: costValue, currency: "USD" },
      freeShipping: false,
    };
  });
}

function buildShippingRulePayload(
  { handlingTimeDays, handlingCost, itemType, preferredDomesticServices, preferredInternationalServices },
  basePolicy
) {
  const handlingTime = {
    value: Math.min(Math.max(Math.round(Number(handlingTimeDays)), 0), EBAY_MAX_HANDLING_TIME_DAYS),
    unit: "DAY",
  };
  const costValue = Number(handlingCost).toFixed(2);

  const domesticEntries = buildServiceEntries(preferredDomesticServices, costValue).slice(0, EBAY_MAX_DOMESTIC_SERVICES);
  const intlEntries = buildServiceEntries(preferredInternationalServices, costValue).slice(0, EBAY_MAX_INTERNATIONAL_SERVICES);

  let shippingOptions;
  if (domesticEntries.length || intlEntries.length) {
    shippingOptions = [];
    if (domesticEntries.length) {
      shippingOptions.push({ optionType: "DOMESTIC", costType: "FLAT_RATE", shippingServices: domesticEntries });
    }
    if (intlEntries.length) {
      shippingOptions.push({ optionType: "INTERNATIONAL", costType: "FLAT_RATE", shippingServices: intlEntries });
    }
  } else if (basePolicy?.shippingOptions?.length) {
    // Clone the base policy's shape, override just the first service's cost.
    shippingOptions = basePolicy.shippingOptions.map((opt, i) => {
      if (i !== 0 || !opt.shippingServices?.length) return opt;
      const [first, ...rest] = opt.shippingServices;
      return {
        ...opt,
        shippingServices: [{ ...first, shippingCost: { value: costValue, currency: "USD" } }, ...rest],
      };
    });
  } else {
    // No preferred services and no base policy to clone from (e.g. account
    // has zero existing fulfillment policies) — nothing valid to build.
    return null;
  }

  return {
    name: buildShippingRuleName({ handlingTimeDays, handlingCost, itemType }),
    marketplaceId: basePolicy?.marketplaceId || MARKETPLACE_ID,
    categoryTypes: basePolicy?.categoryTypes || [{ name: "ALL_EXCLUDING_MOTORS_VEHICLES", default: true }],
    handlingTime,
    shippingOptions,
  };
}

exports.ebaySetShippingRule = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 30 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const {
      policyId, handlingTimeDays, handlingCost, itemType,
      preferredDomesticServices, preferredInternationalServices,
    } = request.data ?? {};
    if (typeof handlingTimeDays !== "number" || handlingTimeDays < 0) {
      throw new HttpsError("invalid-argument", "handlingTimeDays (number, >= 0) is required.");
    }
    if (typeof handlingCost !== "number" || handlingCost < 0) {
      throw new HttpsError("invalid-argument", "handlingCost (number, >= 0) is required.");
    }
    if (preferredDomesticServices != null && !Array.isArray(preferredDomesticServices)) {
      throw new HttpsError("invalid-argument", "preferredDomesticServices must be an array of service codes.");
    }
    if (preferredDomesticServices?.length > EBAY_MAX_DOMESTIC_SERVICES) {
      throw new HttpsError("invalid-argument", `preferredDomesticServices allows at most ${EBAY_MAX_DOMESTIC_SERVICES} services (eBay's own limit).`);
    }
    if (preferredInternationalServices != null && !Array.isArray(preferredInternationalServices)) {
      throw new HttpsError("invalid-argument", "preferredInternationalServices must be an array of service codes.");
    }
    if (preferredInternationalServices?.length > EBAY_MAX_INTERNATIONAL_SERVICES) {
      throw new HttpsError("invalid-argument", `preferredInternationalServices allows at most ${EBAY_MAX_INTERNATIONAL_SERVICES} services (eBay's own limit).`);
    }

    const hasPreferredServices = preferredDomesticServices?.length > 0 || preferredInternationalServices?.length > 0;

    // Base policy to clone shippingOptions shape from when no preferred
    // services are given — the account's own first fulfillment policy, same
    // source cloneFulfillmentPolicyWithHandlingTime already uses.
    let basePolicy = null;
    if (!hasPreferredServices) {
      const existing = await ebayRequest(uid, "GET", `/sell/account/v1/fulfillment_policy?marketplace_id=${MARKETPLACE_ID}`);
      basePolicy = existing?.fulfillmentPolicies?.[0] || null;
    }

    const payload = buildShippingRulePayload(
      { handlingTimeDays, handlingCost, itemType, preferredDomesticServices, preferredInternationalServices },
      basePolicy
    );
    if (!payload) {
      throw new HttpsError(
        "failed-precondition",
        "No preferred services given and no existing eBay fulfillment policy to base this rule on. Pass preferredDomesticServices/preferredInternationalServices, or create at least one shipping policy in Seller Hub first."
      );
    }

    let saved;
    if (policyId) {
      await ebayRequest(uid, "PUT", `/sell/account/v1/fulfillment_policy/${policyId}`, payload);
      saved = await ebayRequest(uid, "GET", `/sell/account/v1/fulfillment_policy/${policyId}`);
    } else {
      // Create-or-reuse-by-name, same dedup pattern as
      // cloneFulfillmentPolicyWithHandlingTime — calling this twice with the
      // same inputs shouldn't spawn duplicate policies.
      try {
        const byName = await ebayRequest(
          uid, "GET",
          `/sell/account/v1/fulfillment_policy/get_by_policy_name?marketplace_id=${MARKETPLACE_ID}&name=${encodeURIComponent(payload.name)}`
        );
        if (byName?.fulfillmentPolicyId) {
          await ebayRequest(uid, "PUT", `/sell/account/v1/fulfillment_policy/${byName.fulfillmentPolicyId}`, payload);
          saved = await ebayRequest(uid, "GET", `/sell/account/v1/fulfillment_policy/${byName.fulfillmentPolicyId}`);
        }
      } catch (_) {
        // 404 = no policy with this name yet — fall through to create.
      }
      if (!saved) {
        saved = await ebayRequest(uid, "POST", "/sell/account/v1/fulfillment_policy", payload);
      }
    }

    const domesticOption = saved.shippingOptions?.find((o) => o.optionType === "DOMESTIC");
    const intlOption = saved.shippingOptions?.find((o) => o.optionType === "INTERNATIONAL");
    return {
      policyId: saved.fulfillmentPolicyId,
      name: saved.name,
      handlingTimeDays: saved.handlingTime?.value ?? handlingTimeDays,
      handlingCost,
      domesticServices: domesticOption?.shippingServices ?? [],
      internationalServices: intlOption?.shippingServices ?? [],
      // Kept for existing callers reading the pre-international-support shape.
      shippingServices: domesticOption?.shippingServices ?? saved.shippingOptions?.[0]?.shippingServices ?? [],
    };
  }
);

exports.ebayListShippingRules = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 30 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const result = await ebayRequest(uid, "GET", `/sell/account/v1/fulfillment_policy?marketplace_id=${MARKETPLACE_ID}`);
    const rules = (result?.fulfillmentPolicies ?? []).map((p) => {
      const domesticOption = p.shippingOptions?.find((o) => o.optionType === "DOMESTIC");
      const intlOption = p.shippingOptions?.find((o) => o.optionType === "INTERNATIONAL");
      const firstService = domesticOption?.shippingServices?.[0] ?? p.shippingOptions?.[0]?.shippingServices?.[0];
      return {
        policyId: p.fulfillmentPolicyId,
        name: p.name,
        handlingTimeDays: p.handlingTime?.value ?? null,
        // handlingCost isn't a distinct eBay field (see buildShippingRulePayload) —
        // best-effort read back from the first shipping service's own cost, so
        // a rule this function created round-trips its own input; a policy NOT
        // created by this function may not have a clean single number here.
        handlingCost: firstService?.shippingCost?.value != null ? parseFloat(firstService.shippingCost.value) : null,
        domesticServices: domesticOption?.shippingServices ?? [],
        internationalServices: intlOption?.shippingServices ?? [],
        shippingServices: domesticOption?.shippingServices ?? p.shippingOptions?.[0]?.shippingServices ?? [],
      };
    });
    return { rules };
  }
);

// Resiliently resolve the eBay Offer ID for a product.
// Recovers automatically if the stored ID is a 12-digit listing ID (e.g. 147542181716), draft ID, or if offer moved.
async function resolveEbayOffer(uid, product, productId) {
  const storedId = String(product?.crossPostListingIds?.ebay || product?.ebayListingId || "").trim();

  // 1. If storedId is a 12-digit listing ID, attempt bulk_migrate_listing to convert/retrieve its Inventory API offer
  if (storedId && /^\d{12}$/.test(storedId)) {
    try {
      console.log(`[resolveEbayOffer] Attempting bulk_migrate_listing for listingId=${storedId}`);
      const migrateRes = await ebayRequest(uid, "POST", "/sell/inventory/v1/bulk_migrate_listing", {
        requests: [{ listingId: storedId }],
      });
      console.log(`[resolveEbayOffer] bulk_migrate_listing response:`, JSON.stringify(migrateRes));
      const resp = migrateRes?.responses?.[0];
      // Real response shape is `{ inventoryItems: [{ sku, offerId }, ...] }`,
      // one entry per SKU (N for a multi-variant group) — NOT `resp.offers`.
      // That wrong field name meant `migratedOfferId` was always undefined
      // and this whole branch silently no-opped even when eBay returned
      // perfectly good, current offer data (confirmed via prod logs
      // 2026-09-16: bulk_migrate_listing returned 200 with 4 live
      // inventoryItems, but the old code fell through to the much less
      // reliable SKU/group-key search below, which then latched onto a
      // stale/unrelated offerId — the source of the stale drift-check UI).
      const inventoryItems = Array.isArray(resp?.inventoryItems) ? resp.inventoryItems : [];
      const migratedOfferId = resp?.offerId || inventoryItems[0]?.offerId;
      if (migratedOfferId) {
        console.log(`[resolveEbayOffer] Successfully migrated listingId=${storedId} to offerId=${migratedOfferId}`);
        const offer = await ebayRequest(uid, "GET", `/sell/inventory/v1/offer/${migratedOfferId}`);
        const docRef = admin.firestore().collection("products").doc(productId);
        const updatePayload = {
          ebayOfferId: migratedOfferId,
          "crossPostListingIds.ebay": storedId,
          ebayListingId: storedId,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        };
        // Multi-variant group: bulk_migrate's inventoryItems is the
        // authoritative current SKU->offerId map for every variant. Backfill
        // it onto product.variants so a subsequent pull-sync/quantity-sum
        // (which reads product.variants[i].ebayOfferId directly, not this
        // function's single returned `offer`) reads live offers instead of
        // whatever stale ebayOfferId the doc happened to still be holding.
        if (inventoryItems.length > 1 && Array.isArray(product?.variants)) {
          const offerIdBySku = Object.fromEntries(inventoryItems.map((it) => [it.sku, it.offerId]));
          updatePayload.variants = product.variants.map((v) => (
            v.ebayVariantSku && offerIdBySku[v.ebayVariantSku]
              ? { ...v, ebayOfferId: offerIdBySku[v.ebayVariantSku] }
              : v
          ));
          if (resp?.inventoryItemGroupKey) updatePayload.ebayInventoryItemGroupKey = resp.inventoryItemGroupKey;
          delete updatePayload.ebayOfferId; // single-offer field; this is a group
        }
        await docRef.update(updatePayload);
        return { offer, offerId: migratedOfferId, sku: offer?.sku || resp?.inventoryItemGroupKey || productId, inventoryItemGroupKey: resp?.inventoryItemGroupKey };
      }
    } catch (migErr) {
      console.warn(`[resolveEbayOffer] bulk_migrate_listing for ${storedId} failed (${migErr.message}). Continuing with search...`);
    }
  }

  // 2. If storedId is present and not a 12-digit listing ID, try fetching it directly as an offerId
  if (storedId && !/^\d{12}$/.test(storedId)) {
    try {
      const offer = await ebayRequest(uid, "GET", `/sell/inventory/v1/offer/${storedId}`);
      if (offer && offer.offerId) {
        return { offer, offerId: offer.offerId, sku: offer.sku || productId };
      }
    } catch (err) {
      console.log(`[resolveEbayOffer] Direct fetch of offer ${storedId} failed (${err.message}). Searching by candidate SKUs...`);
    }
  }

  // 3. Build list of candidate SKUs to query (productId, draftId, listingId, product.sku, variant SKUs)
  const candidateSkus = new Set();
  if (productId) {
    candidateSkus.add(productId);
    candidateSkus.add(`wonni_${productId}`);
  }
  if (product?.draftId) {
    candidateSkus.add(product.draftId);
    candidateSkus.add(`wonni_${product.draftId}`);
  }
  if (product?.listingId) {
    candidateSkus.add(product.listingId);
    candidateSkus.add(`wonni_${product.listingId}`);
  }
  if (product?.sourceListingId) {
    candidateSkus.add(product.sourceListingId);
    candidateSkus.add(`wonni_${product.sourceListingId}`);
  }
  if (product?.sku) {
    candidateSkus.add(product.sku);
    candidateSkus.add(`wonni_${product.sku}`);
  }
  if (Array.isArray(product?.variants)) {
    product.variants.forEach((v) => {
      if (v.sku) candidateSkus.add(v.sku);
      if (v.ebayVariantSku) candidateSkus.add(v.ebayVariantSku);
    });
  }

  for (const querySku of candidateSkus) {
    // 3a. Check by single SKU
    try {
      const result = await ebayRequest(
        uid,
        "GET",
        `/sell/inventory/v1/offer?sku=${encodeURIComponent(querySku)}&marketplace_id=${MARKETPLACE_ID}`
      );
      const offers = result?.offers || [];
      if (offers.length > 0) {
        const targetOffer = (storedId && offers.find((o) => o.listingId === storedId || o.offerId === storedId))
          || offers.find((o) => o.status === "PUBLISHED")
          || offers[0];

        if (targetOffer?.offerId) {
          console.log(`[resolveEbayOffer] Recovered offerId=${targetOffer.offerId} (listingId=${targetOffer.listingId}) for SKU ${querySku}`);
          const docRef = admin.firestore().collection("products").doc(productId);
          const resolvedListingId = targetOffer.listingId || (storedId && /^\d{12}$/.test(storedId) ? storedId : null);
          await docRef.update({
            ebayOfferId: targetOffer.offerId,
            "crossPostListingIds.ebay": resolvedListingId,
            ebayListingId: resolvedListingId,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          return { offer: targetOffer, offerId: targetOffer.offerId, sku: targetOffer.sku || querySku };
        }
      }
    } catch (skuErr) {
      console.warn(`[resolveEbayOffer] Error querying offers for SKU ${querySku}:`, skuErr.message);
    }

    // 3b. Check by inventory_item_group_key (for multi-variation listings)
    try {
      const groupResult = await ebayRequest(
        uid,
        "GET",
        `/sell/inventory/v1/offer?inventory_item_group_key=${encodeURIComponent(querySku)}&marketplace_id=${MARKETPLACE_ID}`
      );
      const groupOffers = groupResult?.offers || [];
      if (groupOffers.length > 0) {
        const targetOffer = (storedId && groupOffers.find((o) => o.listingId === storedId || o.offerId === storedId))
          || groupOffers.find((o) => o.status === "PUBLISHED")
          || groupOffers[0];

        if (targetOffer?.offerId) {
          console.log(`[resolveEbayOffer] Recovered offerId=${targetOffer.offerId} (listingId=${targetOffer.listingId}) for inventory_item_group_key ${querySku}`);
          const docRef = admin.firestore().collection("products").doc(productId);
          const resolvedListingId = targetOffer.listingId || (storedId && /^\d{12}$/.test(storedId) ? storedId : null);
          await docRef.update({
            ebayOfferId: targetOffer.offerId,
            ebayInventoryItemGroupKey: querySku,
            "crossPostListingIds.ebay": resolvedListingId,
            ebayListingId: resolvedListingId,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          return { offer: targetOffer, offerId: targetOffer.offerId, sku: targetOffer.sku || querySku, inventoryItemGroupKey: querySku };
        }
      }
    } catch (groupErr) {
      console.warn(`[resolveEbayOffer] Error querying offers for groupKey ${querySku}:`, groupErr.message);
    }
  }

  // 4. Query user's offers from eBay (up to 100) and find by storedId (listingId or offerId) or title match
  try {
    const allOffersRes = await ebayRequest(
      uid,
      "GET",
      `/sell/inventory/v1/offer?format=FIXED_PRICE&limit=100`
    );
    const allOffers = allOffersRes?.offers || [];
    if (allOffers.length > 0) {
      const matchedOffer = (storedId && allOffers.find((o) => o.listingId === storedId || o.offerId === storedId))
        || (product?.title && allOffers.find((o) => o.title?.toLowerCase() === product.title.trim().toLowerCase()))
        || (product?.title && allOffers.find((o) => o.title && (product.title.toLowerCase().includes(o.title.toLowerCase().slice(0, 20)) || o.title.toLowerCase().includes(product.title.toLowerCase().slice(0, 20)))));

      if (matchedOffer?.offerId) {
        console.log(`[resolveEbayOffer] Recovered offerId=${matchedOffer.offerId} (listingId=${matchedOffer.listingId}, SKU=${matchedOffer.sku}) from user offer list`);
        const docRef = admin.firestore().collection("products").doc(productId);
        const resolvedListingId = matchedOffer.listingId || (storedId && /^\d{12}$/.test(storedId) ? storedId : null);
        await docRef.update({
          ebayOfferId: matchedOffer.offerId,
          "crossPostListingIds.ebay": resolvedListingId,
          ebayListingId: resolvedListingId,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        return { offer: matchedOffer, offerId: matchedOffer.offerId, sku: matchedOffer.sku || productId };
      }
    }
  } catch (allErr) {
    console.warn("[resolveEbayOffer] Error fetching user offers list:", allErr.message);
  }

  throw new HttpsError(
    "not-found",
    `No eBay offer found for product ${productId} (stored ID: ${storedId || "none"}).`
  );
}

// Fetch an application-level access token (Client Credentials grant).
// The Taxonomy API is a public lookup API that only needs an app token —
// it does NOT require a user-scoped OAuth token and has no dedicated user scope.
async function getEbayAppToken() {
  const creds = `${EBAY_CLIENT_ID.value()}:${EBAY_CLIENT_SECRET.value()}`;
  const host = ebayApiHost();
  const response = await fetch(`https://${host}/identity/v1/oauth2/token`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${Buffer.from(creds).toString("base64")}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: new URLSearchParams({
      grant_type: "client_credentials",
      scope: "https://api.ebay.com/oauth/api_scope",
    }).toString(),
  });
  const json = await response.json().catch(() => ({}));
  if (!response.ok || !json.access_token) {
    throwIfCredentialsRejected(response.status, json);
    throw new Error(`eBay app token error (${response.status}): ${json.error_description ?? JSON.stringify(json)}`);
  }
  return json.access_token;
}

// App token is valid ~2h; memoize so category + aspect lookups in one post
// don't each mint a new one.
let _appTokenCache = { token: null, exp: 0 };
async function getEbayAppTokenCached() {
  if (_appTokenCache.token && Date.now() < _appTokenCache.exp) return _appTokenCache.token;
  const token = await getEbayAppToken();
  _appTokenCache = { token, exp: Date.now() + 90 * 60 * 1000 };
  return token;
}

// Public lookups (Taxonomy, listing-structure policy) — app token, no user scope.
// eBay answers 503/429 when ~10 posts run at once (2026-11-27: 5 of 9 posts failed
// on taxonomy 503s), so retry with backoff before failing the post.
let _ebayPublicFetch = (...args) => fetch(...args);
let _ebayPublicSleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
async function ebayTaxonomyFetch(path) {
  const appToken = await getEbayAppTokenCached();
  for (let attempt = 0; ; attempt++) {
    const res = await _ebayPublicFetch(`https://${ebayApiHost()}${path}`, {
      headers: {
        Authorization: `Bearer ${appToken}`,
        Accept: "application/json",
        "Accept-Language": "en-US", // see ebayRestHeaders — undici's `*` default is rejected
      },
    });
    if (res.ok) return res.json();
    if ((res.status === 429 || res.status >= 500) && attempt < 3) {
      await _ebayPublicSleep(1000 * 2 ** attempt + Math.floor(Math.random() * 500));
      continue;
    }
    const detail = await res.json().catch(() => ({}));
    throw new Error(`eBay taxonomy ${path} failed (${res.status}): ${detail?.errors?.[0]?.message ?? JSON.stringify(detail)}`);
  }
}

// EBAY_US's default category tree is "0" (getCategoryAspects already assumes it);
// asking for it on every post was one more call to fail under load.
const CATEGORY_TREE_ID = "0";

// Category search text. The Gemini/import category leaf is a hint in front of the
// title, but only when both fit in eBay's 80 characters: cutting the title lost the
// product word ("…Distressed Zip-Up Ho", 2026-11-27) and put a hoodie in "Other
// Animation Merchandise", which refuses sizes.
function categoryQuery(title, geminiCategory) {
  const t = String(title || "").trim();
  const leaf = geminiCategory ? String(geminiCategory).split(">").pop().trim() : "";
  const withLeaf = leaf && !t.toLowerCase().includes(leaf.toLowerCase()) ? `${leaf} ${t}` : t;
  return (withLeaf.length <= 80 ? withLeaf : t).slice(0, 80);
}

// Auto-pick a leaf category. `needsVariations`: the product posts with sizes/colors,
// so take the first suggestion eBay allows variations in (one policy call for all).
// With `options`, prefer a category where eBay lets the product's Size/Color vary
// (a hoodie in "Other Music Memorabilia" allows variations, but not sizes).
async function suggestCategoryId(uid, title, geminiCategory, { needsVariations = false, options = [] } = {}) {
  const suggestions = await ebayTaxonomyFetch(
    `/commerce/taxonomy/v1/category_tree/${CATEGORY_TREE_ID}/get_category_suggestions?q=${encodeURIComponent(categoryQuery(title, geminiCategory))}`
  );
  const ids = (suggestions?.categorySuggestions || []).map((s) => s?.category?.categoryId).filter(Boolean);
  if (!ids.length) throw new HttpsError("not-found", "eBay could not suggest a category for this title.");
  if (!needsVariations || ids.length === 1) return ids[0];
  try {
    const top = ids.slice(0, 8);
    const data = await ebayTaxonomyFetch(
      `/sell/metadata/v1/marketplace/${MARKETPLACE_ID}/get_listing_structure_policies?filter=${encodeURIComponent(`categoryIds:{${top.join("|")}}`)}`
    );
    const ok = new Set((data?.listingStructurePolicies || []).filter((p) => p.variationsSupported).map((p) => String(p.categoryId)));
    const allowed = top.filter((id) => ok.has(String(id)));
    for (const id of allowed.slice(0, 4)) {
      const aspects = await getCategoryAspects(id);
      const byName = new Map(aspects.map((a) => [a.name.toLowerCase(), a]));
      const targets = Object.values(ebayVariationNames(options, aspects)).filter((n) => /^(size|color)$/i.test(n));
      if (targets.every((n) => byName.get(n.toLowerCase())?.variationEnabled)) return id;
    }
    return allowed[0] || ids[0];
  } catch (err) {
    console.warn(`[suggestCategoryId] variation policy lookup failed: ${err.message}`);
    return ids[0];
  }
}

// A draft made from a pasted list ("sell similar", bulk_text_drafts.js)
// carries the comp's real eBay category id — use it over a taxonomy guess.
// Anything else (no id, or junk) falls through to the suggestion lookup.
async function resolveCategoryId(uid, title, product) {
  const pinned = product?.ebayCategoryId;
  if (pinned != null && /^\d+$/.test(String(pinned))) return String(pinned);
  return suggestCategoryId(uid, title, product?.geminiCategory || product?.category, {
    needsVariations: hasRealOptions(product || {}),
    options: product?.options || [],
  });
}

// All item aspects for a category: [{ name, mode, values, required }].
// mode = FREE_TEXT | SELECTION_ONLY. Returns [] on failure (the reactive
// publish-retry is the safety net).
// Cached per instance (6 h): a batch of posts in one category asked eBay for the
// same list every time, and a failed (503) lookup posted with no aspects at all.
const _aspectCache = new Map();
async function getCategoryAspects(categoryId) {
  const hit = _aspectCache.get(String(categoryId));
  if (hit && Date.now() - hit.at < 6 * 3600 * 1000) return hit.aspects;
  try {
    const data = await ebayTaxonomyFetch(
      `/commerce/taxonomy/v1/category_tree/${CATEGORY_TREE_ID}/get_item_aspects_for_category?category_id=${encodeURIComponent(categoryId)}`
    );
    const aspects = (data.aspects || []).map((a) => ({
      name: a.localizedAspectName,
      mode: a.aspectConstraint ? a.aspectConstraint.aspectMode : "FREE_TEXT",
      values: (a.aspectValues || []).map((v) => v.localizedValue),
      required: !!(a.aspectConstraint && a.aspectConstraint.aspectRequired),
      // eBay enforces its value list for variation-enabled aspects at publish
      // time even when mode is FREE_TEXT (err 25129) — e.g. apparel "Size".
      variationEnabled: !!(a.aspectConstraint && a.aspectConstraint.aspectEnabledForVariations),
    }));
    _aspectCache.set(String(categoryId), { at: Date.now(), aspects });
    return aspects;
  } catch (err) {
    console.warn(`[getCategoryAspects] ${err.message}`);
    return [];
  }
}

// A category's condition policy (Sell Metadata API, user token): the condition
// ids it accepts plus any condition descriptors (trading cards — see
// ebay_condition.js). null on failure → caller keeps its mapped condition.
async function getConditionPolicy(uid, categoryId) {
  try {
    const filter = encodeURIComponent(`categoryIds:{${categoryId}}`);
    const data = await ebayRequest(uid, "GET", `/sell/metadata/v1/marketplace/${MARKETPLACE_ID}/get_item_condition_policies?filter=${filter}`);
    return parseConditionPolicy((data?.itemConditionPolicies || [])[0]);
  } catch (err) {
    console.warn(`[getConditionPolicy] ${err.message}`);
    return null;
  }
}

// ---- item aspects: proactive fill + reactive publish-error recovery --------

const KNOWN_BRANDS = [
  "BTS", "BT21", "BLACKPINK", "NewJeans", "TWICE", "Stray Kids", "SEVENTEEN",
  "TXT", "TOMORROW X TOGETHER", "ENHYPEN", "LE SSERAFIM", "IVE", "aespa",
  "NCT", "NCT 127", "NCT DREAM", "ATEEZ", "ITZY", "(G)I-DLE", "Red Velvet",
  "EXO", "SHINee", "IU", "ZEROBASEONE", "BOYNEXTDOOR", "RIIZE", "TWS",
  "Sanrio", "Hello Kitty", "Kuromi", "Cinnamoroll", "My Melody", "Pochacco",
  "Pokemon", "Nintendo", "Disney", "Line Friends", "Kakao Friends", "Pop Mart",
  "Nike", "Adidas", "Jordan", "Supreme", "Stussy", "Fear of God", "Essentials",
];

function resolveBrand(product = {}) {
  const explicit = (product.brand || "").trim();
  if (explicit && explicit !== "Generic") return explicit;
  if ((product.artistName || "").trim()) return product.artistName.trim();
  const title = product.title || "";
  for (const brand of KNOWN_BRANDS) {
    const re = new RegExp(`\\b${brand.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\b`, "i");
    if (re.test(title)) return brand;
  }
  if ((product.aiSuggestedBrand || "").trim()) return product.aiSuggestedBrand.trim();
  return "Unbranded";
}

// Color words → eBay's standard color names (charcoal is Gray, maroon is Red).
const COLOR_WORDS = {
  black: "Black", white: "White", red: "Red", blue: "Blue", navy: "Blue", green: "Green",
  yellow: "Yellow", pink: "Pink", purple: "Purple", orange: "Orange", grey: "Gray", gray: "Gray",
  charcoal: "Gray", brown: "Brown", beige: "Beige", cream: "Beige", khaki: "Beige", ivory: "Ivory",
  gold: "Gold", silver: "Silver", maroon: "Red", burgundy: "Red", mint: "Green", lavender: "Purple",
};
const MATERIAL_WORDS = [
  "cotton", "polyester", "nylon", "spandex", "elastane", "acrylic", "wool", "fleece", "leather",
  "rayon", "linen", "silk", "denim", "zinc alloy", "stainless steel", "steel", "aluminum", "plastic",
  "pvc", "silicone", "acrylic resin", "ceramic", "glass", "paper", "canvas",
];
const titleCase = (w) => w.replace(/\b\w/g, (c) => c.toUpperCase());
const wordRe = (w) => new RegExp(`\\b${w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\b`, "i");
// First word from `words` found in the title, else in the description.
function firstWordIn(texts, words) {
  for (const text of texts) {
    let best = null;
    for (const w of words) {
      const m = wordRe(w).exec(text || "");
      if (m && (best === null || m.index < best.index)) best = { w, index: m.index };
    }
    if (best) return best.w;
  }
  return null;
}
const fromList = (meta, value) => (meta.values || []).find((v) => v.toLowerCase() === String(value).toLowerCase()) || value;

// `description` (2026-11-27): Color and materials are usually in the description,
// not the title — "Charcoal Fleece Jacket" and "Photo T-Shirt" failed with
// "Color is missing".
function findMatchingAspectValue(aspectMeta, title = "", optionValues = {}, description = "") {
  for (const [optName, optVal] of Object.entries(optionValues)) {
    if (typeof optVal === "string" && optVal.trim()) {
      if (optName.toLowerCase() === aspectMeta.name.toLowerCase()) return optVal.trim();
      const match = (aspectMeta.values || []).find((v) => v.toLowerCase() === optVal.toLowerCase());
      if (match) return match;
    }
  }
  const a = aspectMeta.name.toLowerCase();
  if (a === "size type") return "Regular";
  if (a === "department") {
    if (/\b(women|women's|womens|ladies)\b/i.test(title)) return "Women";
    if (/\b(men|men's|mens)\b/i.test(title)) return "Men";
    if (/\b(kids|youth|child)\b/i.test(title)) return "Kids";
    return "Unisex Adults";
  }
  if (a === "size") {
    const m = title.match(/\b(XS|S|M|L|XL|2XL|3XL|Small|Medium|Large|X-Large|XX-Large)\b/i);
    if (m) {
      const s = m[1].toUpperCase();
      return { SMALL: "S", MEDIUM: "M", LARGE: "L", "X-LARGE": "XL", "XX-LARGE": "2XL" }[s] || s;
    }
  }
  if (a === "color" || a === "colour") {
    const w = firstWordIn([title, description], Object.keys(COLOR_WORDS));
    return w ? fromList(aspectMeta, COLOR_WORDS[w.toLowerCase()]) : null;
  }
  if (/material/.test(a)) {
    const w = firstWordIn([title, description], MATERIAL_WORDS);
    return w ? fromList(aspectMeta, titleCase(w === "pvc" ? "PVC" : w)) : null;
  }
  // Title only: a description mentions too much ("Style: Country", 2026-11-27).
  for (const val of aspectMeta.values || []) {
    if (val.length >= 3 && wordRe(val).test(title)) return val;
  }
  return null;
}

// Aspects where a made-up value is a wrong listing: never filled with the brand or
// eBay's first allowed value. A Size of "BTS" (the brand) failed every apparel post
// 2026-11-26 (25129); guessing "XS" would post the wrong size. Left missing, eBay
// asks for it by name, which is the error the seller can act on. Materials too
// ("Outer Shell Material: BTS", 2026-11-27).
const NO_GUESS_ASPECTS = new Set(["size", "color", "colour"]);
const isNoGuess = (name) => NO_GUESS_ASPECTS.has(String(name).toLowerCase()) || /material/i.test(String(name));

function fillValueForAspect(name, categoryAspects, brand, title = "", optionValues = {}, description = "") {
  const meta = categoryAspects.find((a) => a.name === name);
  if (meta) {
    const matched = findMatchingAspectValue(meta, title, optionValues, description);
    if (matched) return [matched];
    if (isNoGuess(name)) return null;
    if (meta.mode === "SELECTION_ONLY" && meta.values.length > 0) return [meta.values[0]];
  }
  if (isNoGuess(name)) return null;
  return [brand && brand !== "Generic" && brand !== "Unbranded" ? brand : "Unbranded"];
}

// Map a user's variation value (e.g. "XXL", "Small") to the category's
// controlled value ("2XL", "S"). eBay rejects off-list values on
// SELECTION_ONLY aspects with err 25129. Returns the input unchanged when the
// category has no controlled list or nothing matches.
const SIZE_ALIASES = {
  xxs: "XXS", xs: "XS", s: "S", m: "M", l: "L", xl: "XL",
  xxl: "2XL", xxxl: "3XL", xxxxl: "4XL", xxxxxl: "5XL",
  "2xl": "2XL", "3xl": "3XL", "4xl": "4XL", "5xl": "5XL",
  small: "S", medium: "M", large: "L", "extra large": "XL", "x-large": "XL",
  "xx-large": "2XL", "xxx-large": "3XL", "one size": "One Size",
};
function normalizeVariationValue(rawValue, allowedValues) {
  const v = String(rawValue ?? "").trim();
  if (!allowedValues || !allowedValues.length || !v) return v || rawValue;
  const ci = (s) => String(s).toLowerCase();
  const exact = allowedValues.find((a) => ci(a) === ci(v));
  if (exact) return exact;
  const aliased = SIZE_ALIASES[ci(v)];
  if (aliased) {
    const hit = allowedValues.find((a) => ci(a) === ci(aliased));
    if (hit) return hit;
  }
  // Loose fallback: an allowed value that contains the user's input as a
  // substring (min 3 chars so "S"/"XL" can't swallow "One Size").
  if (v.length >= 3) {
    const partial = allowedValues.find((a) => ci(a).includes(ci(v)));
    if (partial) return partial;
  }
  return v;
}

// product.aspects satisfying every required aspect (+ Size Type / Department
// when the category has them) so the publish validates.
// { "Type": "Photo Card" } | { "Type": ["Photo Card"] } → { "Type": ["Photo Card"] }
// eBay rejects any item-specific value over 65 characters (err 25002), and one
// bad value fails the whole publish. Specifics copied from another seller's
// listing ("sell similar") do carry such values: a sentence in "Features", or
// several names joined in "Game Name". Keep the first comma/semicolon part
// that fits; a value with no part that fits is dropped (a specific we cannot
// state legally is better missing — required ones are refilled afterwards).
const MAX_ASPECT_VALUE_LENGTH = 65;
function fitAspectValue(value) {
  const text = String(value ?? "").replace(/\s+/g, " ").trim();
  if (!text) return null;
  if (text.length <= MAX_ASPECT_VALUE_LENGTH) return text;
  const part = text.split(/\s*[,;|]\s*/).find((p) => p && p.length <= MAX_ASPECT_VALUE_LENGTH);
  return part || null;
}

function toAspectArrays(obj = {}) {
  const out = {};
  for (const [name, raw] of Object.entries(obj || {})) {
    if (raw == null || raw === "") continue;
    const values = [...new Set((Array.isArray(raw) ? raw : [raw]).map(fitAspectValue).filter(Boolean))];
    if (values.length) out[name] = values;
  }
  return out;
}

function buildProductAspects(categoryAspects, brand, title = "", optionValues = {}, customAspects = {}, description = "") {
  const aspects = { ...customAspects };
  aspects.Brand = [brand && brand !== "Generic" ? brand : "Unbranded"];
  for (const aspect of categoryAspects) {
    if (aspects[aspect.name]) continue;
    if (!aspect.required && aspect.name !== "Size Type" && aspect.name !== "Department") continue;
    const value = fillValueForAspect(aspect.name, categoryAspects, brand, title, optionValues, description);
    if (value) aspects[aspect.name] = value;
  }
  return aspects;
}

// Aspect name(s) eBay flagged as *missing/required* in a failed publish.
// Only "is missing" / "is a required field" errors — NOT "is not a valid
// value" (25129), whose parameters carry a rejected VALUE, not an aspect
// name (that's handled proactively by normalizeVariationValue). Excludes
// grading fields — those route to a condition retry, not a fabricated value.
function extractMissingAspects(ebayErrors = []) {
  const names = new Set();
  for (const err of ebayErrors) {
    const msg = err.message || "";
    if (!/is missing|is a required field|required aspect/i.test(msg)) continue;
    const m1 = msg.match(/item specific (.+?) is missing/i);
    if (m1?.[1]) names.add(m1[1].trim());
    const m2 = msg.match(/\b([A-Z][\w /-]*?)\s*(?:\(\d+\))?\s*is a required field/i);
    if (m2?.[1] && !/^(professional grader|grade)$/i.test(m2[1].trim())) names.add(m2[1].trim());
  }
  return [...names];
}

// eBay Inventory API condition enum <-> numeric condition ID.
const CONDITION_ENUM_TO_ID = {
  NEW: "1000", NEW_OTHER: "1500", NEW_WITH_DEFECTS: "1750", LIKE_NEW: "2750",
  USED_EXCELLENT: "3000", USED_VERY_GOOD: "4000", USED_GOOD: "5000",
  USED_ACCEPTABLE: "6000", FOR_PARTS_OR_NOT_WORKING: "7000",
};
const CONDITION_ID_TO_ENUM = Object.fromEntries(Object.entries(CONDITION_ENUM_TO_ID).map(([k, v]) => [v, k]));

function conditionPreferenceIds(enumName) {
  switch (enumName) {
    case "NEW": return ["1000", "1500", "3000"];
    case "NEW_OTHER": return ["1500", "1000", "3000"];
    case "LIKE_NEW": return ["2750", "1500", "3000", "4000"];
    case "USED_EXCELLENT": return ["3000", "4000", "5000", "6000"];
    case "USED_VERY_GOOD": return ["4000", "3000", "5000", "6000"];
    case "USED_GOOD": return ["5000", "4000", "3000", "6000"];
    case "USED_ACCEPTABLE": return ["6000", "5000", "3000", "7000"];
    case "FOR_PARTS_OR_NOT_WORKING": return ["7000", "6000", "3000"];
    default: return ["3000", "4000", "5000", "1000"];
  }
}

// app/iOS condition value → eBay Inventory API condition enum.
// ── eBay listing text policy ────────────────────────────────────────────────

const NEW_CONDITIONS = new Set(["NEW", "NEW_OTHER", "NEW_WITH_DEFECTS"]);

/**
 * eBay refuses "like new" in the title or description of anything not listed as
 * new (error 25019: it would surface in searches for new items). Sellers and the
 * AI both write it ("Like New" in a title, "in like-new condition" in a
 * description — live failure 2026-10-16 on a used phone case). For the eBay copy
 * only, the phrase becomes "excellent" ("a like new copy" → "an excellent
 * copy"); the product doc keeps the seller's wording.
 */
function sanitizeEbayText(text, conditionEnum) {
  if (!text || NEW_CONDITIONS.has(conditionEnum)) return text || "";
  return String(text)
    .replace(/\b(a)(\s+)like[\s-]+new\b/gi, (m, a, sp) => `${a}n${sp}excellent`)
    .replace(/\blike[\s-]+new\b/gi, (m) => (m === m.toUpperCase() ? "EXCELLENT" : m[0] === "L" ? "Excellent" : "excellent"));
}

/** The title (≤ 80 chars) and description eBay gets for a product. */
function ebayListingText(product) {
  const conditionEnum = productConditionToEbayEnum(product);
  return {
    title: fitTitle(sanitizeEbayText(product.title ?? "", conditionEnum), 80),
    description: sanitizeEbayText(canonicalDescription(product), conditionEnum),
  };
}

/** eBay's policy refusal (25019) as a readable error: its own explanation, with
 *  the HTML stripped, instead of the bare INTERNAL the clients show otherwise. */
function ebayPolicyError(e) {
  const err = e?.ebayErrors?.find((x) => x.errorId === 25019);
  if (!err) return null;
  const reason = (err.parameters?.[0]?.value ?? err.message ?? "")
    .replace(/<br\s*\/?>/gi, " ").replace(/<[^>]+>/g, " ")
    .replace(/&rsquo;|&#39;|&apos;/g, "'").replace(/&ldquo;|&rdquo;|&quot;/g, '"').replace(/&amp;/g, "&").replace(/&nbsp;/g, " ")
    .replace(/\s+/g, " ").replace(/\s+([.,;:!?])/g, "$1").trim();
  return new HttpsError("failed-precondition", `eBay refused this listing: ${reason}`);
}

function productConditionToEbayEnum(product) {
  // conditions.js: "poor" is Fair (Acceptable), "new without tags" is Like new
  // (LIKE_NEW falls back to NEW_OTHER where a category refuses it).
  const condition = normalizeCondition(String(product.condition ?? product.mercariCondition ?? "new"));
  return {
    new: "NEW",
    likenew: "LIKE_NEW",
    good: "USED_GOOD",
    fair: "USED_ACCEPTABLE",
    forparts: "FOR_PARTS_OR_NOT_WORKING",
  }[condition] || "USED_GOOD";
}

// The condition to send for a product in a category: the graded / ungraded
// card condition with its descriptors when the category has them
// (ebay_condition.js), otherwise the ordinary one-word mapping below.
function resolveItemCondition(product, policy) {
  const card = cardCondition(product, policy);
  if (card && CONDITION_ID_TO_ENUM[card.conditionId]) {
    return { conditionEnum: CONDITION_ID_TO_ENUM[card.conditionId], conditionDescriptors: card.conditionDescriptors };
  }
  return { conditionEnum: resolveCondition(productConditionToEbayEnum(product), policy?.allowedIds ?? null), conditionDescriptors: undefined };
}

// The condition keys of an inventory-item payload. `override` is the publish
// recovery's fallback condition (generic Used): descriptors belong to the
// condition they were built for, so they are dropped with it.
function conditionFields(conditionEnum, conditionDescriptors, override) {
  if (override) return { condition: override };
  return { condition: conditionEnum, ...(conditionDescriptors?.length ? { conditionDescriptors } : {}) };
}

// Pick a condition enum the category will accept.
function resolveCondition(intendedEnum, allowedIds) {
  if (!allowedIds || allowedIds.length === 0) return intendedEnum;
  const intendedId = CONDITION_ENUM_TO_ID[intendedEnum];
  if (intendedId && allowedIds.includes(intendedId)) return intendedEnum;
  for (const id of conditionPreferenceIds(intendedEnum)) {
    if (allowedIds.includes(id) && CONDITION_ID_TO_ENUM[id]) return CONDITION_ID_TO_ENUM[id];
  }
  return CONDITION_ID_TO_ENUM[allowedIds[0]] || intendedEnum;
}

// Resolve a reusable single-variant offerId for a product, or null to create
// fresh. Order: stored `ebayOfferId` (verified live) → legacy id via
// resolveEbayOffer (lazy migration) → null.
async function resolveSingleOfferId(uid, product, productId) {
  if (product.ebayOfferId) {
    const offer = await getOfferOrNull(uid, product.ebayOfferId);
    if (offer?.offerId) return offer.offerId;
    // eBay says it's gone — drop the stale pointer, fall through to create.
    await admin.firestore().collection("products").doc(productId).update({
      ebayOfferId: admin.firestore.FieldValue.delete(),
    });
  }
  // Pre-`ebayOfferId` doc, or a legacy 12-digit listingId in
  // crossPostListingIds.ebay — let resolveEbayOffer find + backfill it.
  if (product.crossPostListingIds?.ebay || product.ebayListingId) {
    try {
      const resolved = await resolveEbayOffer(uid, product, productId);
      if (resolved?.offerId) return resolved.offerId;
    } catch (_) { /* nothing to reuse */ }
  }
  return null;
}

// createOffer, with recovery when eBay says an offer already exists (25002)
// for this SKU — adopt it and push the current values.
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function createOrAdoptOffer(uid, sku, offerBody, waits = 0) {
  try {
    const created = await ebayRequest(uid, "POST", "/sell/inventory/v1/offer", offerBody);
    return created.offerId;
  } catch (e) {
    // 25604: the inventory item for this SKU was PUT a moment ago and eBay
    // hasn't caught up (see publishWithRecovery). Wait and retry, twice at most.
    if (waits < 2 && e.ebayErrors?.some((err) => err.errorId === 25604)) {
      await sleep(3000 * (waits + 1));
      return createOrAdoptOffer(uid, sku, offerBody, waits + 1);
    }
    const dup = e.ebayErrors?.find((err) => err.errorId === 25002);
    if (!dup) throw e;
    let offerId = dup.parameters?.find((p) => p.name === "offerId")?.value;
    if (!offerId) {
      const existing = await ebayRequest(
        uid, "GET", `/sell/inventory/v1/offer?sku=${encodeURIComponent(sku)}&marketplace_id=${MARKETPLACE_ID}`
      );
      offerId = existing?.offers?.[0]?.offerId;
    }
    if (!offerId) throw e;
    const { sku: _s, marketplaceId: _m, format: _f, ...updateBody } = offerBody;
    await ebayRequest(uid, "PUT", `/sell/inventory/v1/offer/${offerId}`, updateBody);
    return offerId;
  }
}

// Publish, recovering from the two category-validation failures eBay only
// surfaces at publish time: missing required item aspects (fill the named
// aspect, retry) and a condition the category rejects (downgrade once to
// generic Used, retry). `refresh({ addedAspects, condition })` re-PUTs the
// inventory item(s)/group so the changes take effect before the next attempt.
async function publishWithRecovery({ doPublish, refresh, categoryAspects, brand, title, description = "" }) {
  const addedAspects = {};
  let conditionOverride = null;
  let triedCondition = false;
  let triedTransient = false;
  let transientWaits = 0;
  for (let attempt = 0; attempt < 6; attempt++) {
    try {
      return await doPublish();
    } catch (e) {
      const errs = e.ebayErrors || [];
      // eBay's own generic "system error" (25001) is transient on their end —
      // seen 2026-09-15 mid-publish with no request-side cause. One immediate
      // retry before giving up, since eBay gives no retry-after guidance.
      if (!triedTransient && errs.some((x) => x.errorId === 25001)) {
        triedTransient = true;
        console.warn("[ebay publish] eBay system error (25001) — retrying once");
        continue;
      }
      if (!triedCondition && errs.some((x) => [25021, 25059].includes(x.errorId))) {
        triedCondition = true;
        conditionOverride = "USED_EXCELLENT";
        console.warn("[ebay publish] category rejected condition — retrying as USED_EXCELLENT");
        await refresh({ addedAspects, condition: conditionOverride });
        continue;
      }
      // 25604 "Availability not found … try again": eBay hasn't caught up with
      // inventory items PUT a moment ago. Seen only when ~10 posts ran at once
      // (2026-11-26). Wait and retry, twice at most.
      if (transientWaits < 2 && errs.some((x) => x.errorId === 25604)) {
        transientWaits += 1;
        console.warn("[ebay publish] availability not found (25604) — waiting, then retrying");
        await sleep(3000 * transientWaits);
        continue;
      }
      const missing = extractMissingAspects(errs).filter((n) => !addedAspects[n]);
      const fillable = missing.map((n) => [n, fillValueForAspect(n, categoryAspects, brand, title, {}, description)]).filter(([, v]) => v);
      if (!fillable.length || attempt === 5) throw ebayPolicyError(e) || e;
      for (const [n, v] of fillable) addedAspects[n] = v;
      console.warn(`[ebay publish] filling missing aspects: ${fillable.map(([n]) => n).join(", ")}`);
      await refresh({ addedAspects, condition: conditionOverride });
    }
  }
}

// Single-variation listing: one inventory item → one offer → publish.
async function postSingleVariant(ctx) {
  const { uid, product, productId, docRef, basePrice, categoryId, listingPolicies, merchantLocationKey, title, description, categoryAspects, brand, conditionEnum, conditionDescriptors } = ctx;
  const sku = productId;
  const itemQty = typeof product.quantity === "number" && product.quantity > 0 ? product.quantity : 1;
  const productAspects = buildProductAspects(categoryAspects, brand, title, {}, { ...toAspectArrays(product.geminiItemSpecifics), ...toAspectArrays(product.ebayAspects) }, description);

  const putItem = ({ addedAspects = {}, condition } = {}) =>
    ebayRequest(uid, "PUT", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`, {
      product: { ...toEbayInventoryProduct(product, { imageLimit: 12, title }), aspects: { ...productAspects, ...addedAspects } },
      ...conditionFields(conditionEnum, conditionDescriptors, condition),
      packageWeightAndSize: ebayPackageWeightAndSize(product),
      availability: { shipToLocationAvailability: { quantity: itemQty } },
    });
  await putItem();

  // Format (FIXED_PRICE/AUCTION) is chosen at draft time via
  // ebaySetListingFormat, which validates + persists it onto the product
  // doc — read it back here rather than re-validating; only meaningful on
  // CREATE (buildEbayOfferPayload drops it for an update, matching eBay's
  // own immutable-once-published constraint).
  const ebayFormat = product.ebayListingFormat === "AUCTION"
    ? {
        format: "AUCTION",
        listingDuration: product.ebayListingDuration,
        auctionStartPrice: product.ebayAuctionStartPrice,
        auctionReservePrice: product.ebayAuctionReservePrice,
        buyItNowPrice: product.ebayBuyItNowPrice,
      }
    : { format: "FIXED_PRICE" };

  const offerArgs = { sku, price: basePrice, quantity: itemQty, categoryId, description, listingPolicies, merchantLocationKey, ebayFormat };
  let offerId = await resolveSingleOfferId(uid, product, productId);
  if (offerId) {
    await ebayRequest(uid, "PUT", `/sell/inventory/v1/offer/${offerId}`, buildEbayOfferPayload(offerArgs, { forUpdate: true }));
  } else {
    offerId = await createOrAdoptOffer(uid, sku, buildEbayOfferPayload(offerArgs));
  }

  const published = await publishWithRecovery({
    doPublish: () => ebayRequest(uid, "POST", `/sell/inventory/v1/offer/${offerId}/publish`),
    refresh: putItem,
    categoryAspects, brand, title, description,
  });
  const listingId = published?.listingId ?? null;

  await docRef.update({
    "crossPostStatus.ebay": "active",
    "crossPostErrors.ebay": admin.firestore.FieldValue.delete(),
    "crossPostListingIds.ebay": listingId,
    ebayOfferId: offerId,
    ebayListingId: listingId,
    ebayListingUrl: listingId ? `https://www.ebay.com/itm/${listingId}` : null,
    ebayHasVariations: false,
    // Mirrors what's actually live — defaults FIXED_PRICE for products that
    // never called ebaySetListingFormat (backward-compat: every listing that
    // predates this field).
    ebayListingFormat: ebayFormat.format,
    ebayLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return { listingId, offerId, alreadyListed: false, hasVariations: false };
}

// Multi-variation listing: one inventory item per active variant → an
// inventory item group → one offer per variant → publishOfferByInventoryItemGroup.
// Result is ONE eBay listing with N selectable variations.
const { planVariantGroups, groupTitle, stripGroupTitle, groupKeysOf } = require("./ebay_variant_groups");
const { bulkPutInventoryItems, bulkCreateOffers } = require("./ebay_bulk");

const VARIANT_CONCURRENCY = 8;

/** Run `fn` over `items` with at most `limit` in flight; results keep order. */
async function mapLimit(items, limit, fn) {
  const out = new Array(items.length);
  let next = 0;
  const worker = async () => {
    while (next < items.length) {
      const i = next++;
      out[i] = await fn(items[i], i);
    }
  };
  await Promise.all(Array.from({ length: Math.min(limit, items.length) }, worker));
  return out;
}

// Posts ONE eBay item group (one live listing) for the given subset of the
// product's active variants. eBay caps a listing at 250 variations / 30 values
// per name, so `postMultiVariant` plans the split and calls this per group.
// Writes nothing to the product doc — the caller owns that.
async function postVariantGroup(ctx, { groupKey, activeVariants }) {
  const { uid, product, productId, basePrice, categoryId, listingPolicies, merchantLocationKey, title, description, categoryAspects, brand, conditionEnum, conditionDescriptors } = ctx;
  // The platform view's options (a menu is one flattened dimension); the doc's
  // own when called without one.
  const options = Array.isArray(ctx.options) ? ctx.options : Array.isArray(product.options) ? product.options : [];

  // Per-variant offers we already have — from the doc's stored pointers, and
  // (if the SKU is eBay-clean) a `getOffers?sku=` lookup. We do NOT use
  // `?inventory_item_group_key=` — it 400s (25707) when any member SKU has a
  // non-alphanumeric char.
  const offersBySku = {};
  for (const { v } of activeVariants) {
    if (v.ebayVariantSku && v.ebayOfferId) offersBySku[v.ebayVariantSku] = v.ebayOfferId;
  }

  // Per-variation-dimension: map user values to the category's controlled
  // values ("XXL" → "2XL") so publish doesn't reject them (err 25129). Both
  // variesBy.specifications and each variant's own value must use the mapped
  // form and stay aligned.
  const aspectByName = Object.fromEntries(categoryAspects.map((a) => [a.name.toLowerCase(), a]));
  // The name each option goes to eBay under ("Style" of S/M/L/XL → "Size"); the
  // product doc keeps its own names. See variation_names.js.
  const ebayNames = ebayVariationNames(options, categoryAspects);
  const nameFor = (optName) => ebayNames[optName] ?? optName;
  // A variation aspect whose value list eBay enforces (SELECTION_ONLY, or
  // FREE_TEXT + variation-enabled — apparel "Size" is the latter).
  const controlledAspect = (optName) => {
    const meta = aspectByName[String(nameFor(optName)).toLowerCase()];
    if (!meta || !meta.values?.length) return null;
    return meta.mode === "SELECTION_ONLY" || meta.variationEnabled ? meta : null;
  };
  const mapOptionValue = (optName, val) => {
    const meta = controlledAspect(optName);
    return meta ? normalizeVariationValue(val, meta.values) : String(val);
  };

  // Pre-flight: check every variation value resolves to one of eBay's values
  // for THIS category. For a truly closed list (SELECTION_ONLY) fail here
  // with the accepted list, before creating anything on eBay. For FREE_TEXT
  // aspects that merely publish-enforce their list (Size) just warn and let
  // eBay have the final say — some FREE_TEXT aspects genuinely take custom
  // values (Color).
  {
    const ci = (s) => String(s).toLowerCase();
    const badValues = [];
    for (const opt of options) {
      const meta = controlledAspect(opt.name);
      if (!meta) continue;
      const seen = new Set();
      for (const { v } of activeVariants) {
        const raw = v.optionValues?.[opt.name];
        for (const one of Array.isArray(raw) ? raw : [raw]) {
          if (one == null || one === "" || seen.has(ci(one))) continue;
          seen.add(ci(one));
          const mapped = normalizeVariationValue(one, meta.values);
          if (!meta.values.some((a) => ci(a) === ci(mapped))) {
            if (meta.mode === "SELECTION_ONLY") {
              badValues.push({ dimension: opt.name, value: one, accepted: meta.values });
            } else {
              console.warn(`[ebay] ${opt.name} "${one}" not in eBay's list — sending as-is`);
            }
          }
        }
      }
    }
    if (badValues.length) {
      const b = badValues[0];
      throw new HttpsError(
        "failed-precondition",
        `"${b.value}" isn't a valid ${b.dimension} for this eBay category. Accepted values: ${b.accepted.slice(0, 25).join(", ")}${b.accepted.length > 25 ? ", …" : ""}.`
      );
    }
  }

  // Shared pool (`quantityVariesByVariant === false`): every variant offer
  // gets the SAME master quantity — it's one stock number tracked at the
  // product level, not summed/split across variants (see CLAUDE.md's eBay
  // listing lifecycle section, and `resolveStock` in sales.js which decrements
  // this same master field regardless of which variant actually sold).
  const sharedPoolQty = isSharedPool(product)
    ? (typeof product.quantity === "number" && product.quantity >= 0 ? Math.floor(product.quantity) : 0)
    : null;

  const perVariant = activeVariants.map(({ v, i }) => {
    const sku = v.ebayVariantSku || variantSkuFor(productId, v, i);
    const qty = sharedPoolQty != null
      ? sharedPoolQty
      : (typeof v.quantity === "number" && v.quantity >= 0 ? Math.floor(v.quantity) : 0);
    // { "Size": ["2XL"], "Color": ["Red"] } — mapped + arrays.
    const aspects = Object.entries(v.optionValues ?? {}).reduce((acc, [k, val]) => {
      const values = (Array.isArray(val) ? val : [val]).map((x) => mapOptionValue(k, x));
      acc[nameFor(k)] = values;
      return acc;
    }, {});
    return { variantIndex: i, sku, qty, price: variantPriceOr(v, basePrice), aspects };
  });

  // Variation photos: the group shows the gallery (listing photos, one per
  // variation, then the rest — 24 max) and switches by `aspectsImageVariesBy`;
  // each variant's item carries its own photos (12 max). Nothing tagged = the
  // listing's photos everywhere, as before.
  const docVariants = Array.isArray(product.variants) ? product.variants : [];
  const pGroups = photoGroups(product);
  const varyBy = imageVariesBy(product, pGroups);
  for (const pv of perVariant) {
    pv.images = varyBy ? variantPhotos(product, docVariants[pv.variantIndex], pGroups).slice(0, 12) : [];
  }

  // variesBy values = exactly the (mapped) values the variants actually use,
  // deduped — so the group's dimension list and the per-variant values align.
  const variesByValues = {};
  for (const pv of perVariant) {
    for (const [k, vals] of Object.entries(pv.aspects)) {
      (variesByValues[k] ||= new Set());
      vals.forEach((x) => variesByValues[k].add(x));
    }
  }

  const sharedProduct = toEbayInventoryProduct(product, { imageLimit: 12, title });
  if (varyBy) sharedProduct.imageUrls = galleryPhotos(product, 24, pGroups);
  const packageWeightAndSize = ebayPackageWeightAndSize(product);
  // Non-varying required aspects (Brand/Type/…) live on the group; each
  // variant item carries those + its own option values (Size/Color). Drop
  // any aspect that IS a variation dimension — it belongs in variesBy, not
  // as a fixed value.
  const productAspects = buildProductAspects(categoryAspects, brand, title, {}, { ...toAspectArrays(product.geminiItemSpecifics), ...toAspectArrays(product.ebayAspects) }, description);
  // The doc's own option names too: a flattened menu ("Item - Size") must not
  // also carry a fixed "Size" aspect for the whole listing.
  const docOptions = Array.isArray(product.options) ? product.options : [];
  for (const opt of [...options, ...docOptions]) { delete productAspects[opt.name]; delete productAspects[nameFor(opt.name)]; }

  // 25 items per eBay call (bulk), single-PUT fallback per failed row.
  const putAllItems = ({ addedAspects = {}, condition } = {}) => bulkPutInventoryItems(
    (method, path, body) => ebayRequest(uid, method, path, body),
    perVariant.map((pv) => ({
      sku: pv.sku,
      body: {
        product: {
          ...sharedProduct,
          imageUrls: pv.images.length ? pv.images : sharedProduct.imageUrls,
          aspects: { ...productAspects, ...addedAspects, ...pv.aspects },
        },
        ...conditionFields(conditionEnum, conditionDescriptors, condition),
        packageWeightAndSize,
        availability: { shipToLocationAvailability: { quantity: pv.qty } },
      },
    })),
  );
  const putGroup = ({ addedAspects = {} } = {}) => ebayRequest(uid, "PUT", `/sell/inventory/v1/inventory_item_group/${encodeURIComponent(groupKey)}`, {
    title,
    description,
    imageUrls: sharedProduct.imageUrls,
    aspects: { ...productAspects, ...addedAspects },
    variesBy: {
      ...(varyBy ? { aspectsImageVariesBy: [nameFor(varyBy)] } : {}),
      // eBay shows each dropdown in this order, so it follows the option's own
      // value list (the order the seller arranged), not the variants' creation order.
      specifications: options.map((opt) => ({
        name: nameFor(opt.name),
        values: orderValuesLike([...(variesByValues[nameFor(opt.name)] || new Set())], opt.values, (x) => mapOptionValue(opt.name, x)),
      })),
    },
    variantSKUs: perVariant.map((pv) => pv.sku),
  });

  // 1. Inventory items + 2. the group.
  await putAllItems();
  await putGroup();

  // 3. One offer per variant. Existing offers are updated in place (bounded
  // fan-out); new ones are created 25 at a time, adopting an existing offer
  // when eBay says it already exists.
  const offerArgsFor = (pv) => ({
    sku: pv.sku, price: pv.price, quantity: pv.qty,
    categoryId, description, listingPolicies, merchantLocationKey,
  });
  const toUpdate = perVariant.filter((pv) => offersBySku[pv.sku]);
  const toCreate = perVariant.filter((pv) => !offersBySku[pv.sku]);
  await mapLimit(toUpdate, VARIANT_CONCURRENCY, async (pv) => {
    const existing = offersBySku[pv.sku];
    await ebayRequest(uid, "PUT", `/sell/inventory/v1/offer/${existing}`, buildEbayOfferPayload(offerArgsFor(pv), { forUpdate: true }));
    pv.offerId = existing;
  });
  const createdIds = await bulkCreateOffers(
    (method, path, body) => ebayRequest(uid, method, path, body),
    toCreate.map((pv) => ({ sku: pv.sku, body: buildEbayOfferPayload(offerArgsFor(pv)) })),
    (sku, body) => createOrAdoptOffer(uid, sku, body),
  );
  for (const pv of toCreate) pv.offerId = createdIds[pv.sku];

  // 4. Publish the whole group as one multi-variation listing.
  const published = await publishWithRecovery({
    doPublish: () => ebayRequest(uid, "POST", "/sell/inventory/v1/offer/publish_by_inventory_item_group", {
      inventoryItemGroupKey: groupKey,
      marketplaceId: MARKETPLACE_ID,
    }),
    refresh: async ({ addedAspects, condition }) => {
      await putAllItems({ addedAspects, condition });
      await putGroup({ addedAspects });
    },
    categoryAspects, brand, title, description,
  });
  const listingId = published?.listingId ?? null;
  return { listingId, groupKey, perVariant };
}

// Post a multi-variation product: plan the eBay listings (one per ≤250
// variations / ≤30 values per name — see ebay_variant_groups.js), post each
// group, and record the result on the product doc after every group so a
// failure on group 3 never loses track of the live groups 1–2.
async function postMultiVariant(ctx) {
  const { product, productId, docRef, title } = ctx;
  const productVariants = Array.isArray(product.variants)
    ? product.variants
    : Object.values(product.variants || {});
  // What eBay sees: resolved prices, and a menu flattened to one dimension
  // ("Hoodie - M", "Keychain"). Same order as the doc, so `i` still indexes
  // `productVariants`, which is what gets written back below.
  const view = platformView({ ...product, variants: productVariants });
  const viewOptions = Array.isArray(view.options) ? view.options : [];
  const activeVariants = view.variants
    .map((v, i) => ({ v, i }))
    .filter(({ v }) => v.active !== false);
  if (activeVariants.length === 0) {
    throw new HttpsError("failed-precondition", "This product has no active variants to post.");
  }

  let plan;
  try {
    plan = planVariantGroups(activeVariants, viewOptions, { productId });
  } catch (e) {
    if (e.code === "too-many-dimensions") throw new HttpsError("failed-precondition", e.message);
    throw e;
  }

  // NEVER `update({ "variants.0.x": … })` (dotted numeric paths turn the array
  // into a map) — keep one whole array and rewrite it.
  let nextVariants = productVariants.slice();
  const groups = [];
  const priorGroups = new Map((product.ebayGroups || []).map((g) => [g.groupKey, g.listingId]));
  for (let gi = 0; gi < plan.length; gi++) {
    const { key, items } = plan[gi];
    const last = gi === plan.length - 1;

    // A group a previous run of this background job already published.
    if ((ctx.skipGroupKeys || []).includes(key) && priorGroups.get(key)) {
      groups.push({ groupKey: key, listingId: priorGroups.get(key) });
      continue;
    }

    const result = await postVariantGroup(
      { ...ctx, title: groupTitle(title, gi, plan.length), options: viewOptions },
      { groupKey: key, activeVariants: items },
    );
    for (const pv of result.perVariant) {
      nextVariants[pv.variantIndex] = {
        ...nextVariants[pv.variantIndex],
        ebayVariantSku: pv.sku, ebayOfferId: pv.offerId, ebayGroupKey: key,
      };
    }
    groups.push({ groupKey: key, listingId: result.listingId });
    const first = groups[0];
    await docRef.update({
      // "active" only once EVERY listing is up: a half-posted product must not
      // look done (a retry/continuation resumes from the saved pointers).
      "crossPostStatus.ebay": last ? "active" : "pending",
      "crossPostErrors.ebay": admin.firestore.FieldValue.delete(),
      "crossPostListingIds.ebay": first.listingId,
      ebayInventoryItemGroupKey: first.groupKey,
      // Only written when split; a single listing keeps the old shape.
      ebayGroups: plan.length > 1 ? groups : admin.firestore.FieldValue.delete(),
      ebayOfferId: admin.firestore.FieldValue.delete(), // single-variant only; clear any stale one
      ebayListingId: first.listingId,
      ebayListingUrl: first.listingId ? `https://www.ebay.com/itm/${first.listingId}` : null,
      ebayHasVariations: true,
      // Multi-variant items can never be auctions (ebaySetListingFormat already
      // rejects that combination) — mirror FIXED_PRICE explicitly.
      ebayListingFormat: "FIXED_PRICE",
      variants: nextVariants,
      ebayLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    if (ctx.onProgress) await ctx.onProgress({ groupCount: plan.length, groups: groups.slice() });
    // Out of time budget with listings still to post: stop cleanly; the job
    // runner queues a continuation that skips what is already live.
    if (!last && ctx.shouldStop && ctx.shouldStop()) {
      return { partial: true, groupCount: plan.length, groups, listingId: first.listingId };
    }
  }

  const first = groups[0];
  return {
    listingId: first.listingId, groupKey: first.groupKey, alreadyListed: false, hasVariations: true,
    variantOfferIds: nextVariants.filter((v) => v.ebayOfferId).map((v) => v.ebayOfferId),
    listings: groups,
  };
}

// One-click list a product on eBay. Single- or multi-variation; re-posting a
// previously-withdrawn product reuses its stable offer(s).
// Core create-listing logic, shared by the `ebayCreateListing` callable and
// any other server-side caller (e.g. cross_post.js's rule-driven cross-post)
// that needs to post to eBay without going through another Cloud Function
// over HTTP. Assumes `uid`/`productId` are already validated/authenticated —
// mirrors the `recordSale` / `recordSaleCore` split in sales.js.
async function ebayCreateListingCore(uid, productId, opts = {}) {
  try {
    const result = await postProductToEbay(uid, productId, opts);
    if (opts.duplicateRenamedTo) result.renamedTo = opts.duplicateRenamedTo;
    return result;
  } catch (e) {
    // eBay's identical-item refusal: rename to "Title (n)" when another Wonni
    // product owns the live listing, then retry once (duplicate_titles.js).
    const dup = ebayDuplicateOf(e);
    const db = admin.firestore();
    if (!dup) {
      // Record every failure on the product (the app's progress row and status
      // list read it). Before 2026-11-26 only the duplicate case did, so most
      // failures left crossPostStatus.ebay unset and the app showed nothing.
      // Only on the caller's own product: a permission-denied (someone else's id)
      // must never write to that product.
      const message = e.ebayErrors?.[0]?.message || e.message || "eBay refused the listing.";
      const ref = productId ? db.collection("products").doc(String(productId)) : null;
      const owned = ref ? await ref.get().then((s) => s.exists && s.data().userId === uid).catch(() => false) : false;
      if (owned) {
        await ref.update({ "crossPostStatus.ebay": "failed", "crossPostErrors.ebay": String(message).slice(0, 500) }).catch(() => {});
      }
      throw e;
    }
    if (opts.duplicateRenamedTo) {
      const message = `eBay still sees "${opts.duplicateRenamedTo}" as a duplicate of listing ${dup.existingListingId}. Change the title or description and post again.`;
      await db.collection("products").doc(productId).update({ "crossPostStatus.ebay": "failed", "crossPostErrors.ebay": message });
      throw new HttpsError("already-exists", message);
    }
    const { title } = await resolveEbayDuplicate(db, uid, productId, dup);
    return ebayCreateListingCore(uid, productId, { ...opts, duplicateRenamedTo: title });
  }
}

/** An option with more than one value — a real choice, not a one-value label. */
function hasRealOptions(product) {
  const options = Array.isArray(product.options) ? product.options : [];
  return options.some((o) => Array.isArray(o.values) && o.values.length > 1)
    && Array.isArray(product.variants) && product.variants.length > 1;
}

async function postProductToEbay(uid, productId, opts = {}) {
  if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

  const db = admin.firestore();
  const docRef = db.collection("products").doc(productId);
  const snap = await docRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

  const product = snap.data();
  if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");
  if (product.crossPostStatus?.ebay === "active") {
    return { listingId: product.crossPostListingIds?.ebay, alreadyListed: true };
  }

  // Fill any blank shared fields (description/brand/condition/tags/category
  // hint) with one Gemini call, persisted for later cross-posts. Best-effort.
  await fillBlankFieldsInline(product, productId);

  const { title, description } = ebayListingText(product);
  const basePrice = resolveListingPrice(product);

  const [merchantLocationKey, listingPolicies, categoryId] = await Promise.all([
    getMerchantLocationKey(uid),
    getListingPolicies(uid, product.shippingInfo?.handlingTimeDays ?? product.handlingTimeDays),
    resolveCategoryId(uid, title, product),
  ]);

  // Fill eBay's category-required fields the user left blank: item aspects
  // (Brand/Type/…) from the title + known brands, and a category-valid
  // condition. Both degrade gracefully — the publish retry loop is the net.
  const [categoryAspects, conditionPolicy] = await Promise.all([
    getCategoryAspects(categoryId),
    getConditionPolicy(uid, categoryId),
  ]);
  const brand = resolveBrand(product);
  const { conditionEnum, conditionDescriptors } = resolveItemCondition(product, conditionPolicy);

  const ctx = {
    uid, product, productId, docRef, basePrice, categoryId, listingPolicies,
    merchantLocationKey, title, description, categoryAspects, brand, conditionEnum, conditionDescriptors,
    // Background-job hooks (post_jobs.js): progress after each group, a time
    // budget check between groups, and groups a previous run of this job finished.
    onProgress: opts.onProgress, shouldStop: opts.shouldStop, skipGroupKeys: opts.skipGroupKeys || [],
  };
  // A one-value label ("Style: Scarf") is not a choice: posted as a group it fails
  // in categories without variations (25005, 2026-11-26), so it posts plain.
  const hasVariations = buildEbayVariations(product) !== null && hasRealOptions(product);
  // Real choices (sizes, members) but every one turned off (Weverse imports turn off
  // what's sold out THERE): posting it plain would list a shirt with no size at the
  // full quantity. Seen 2026-11-26 on several BTS tour shirts.
  if (!hasVariations && hasRealOptions(product)) {
    throw new HttpsError("failed-precondition", "Every variation is turned off. Turn on the ones you have in stock, then post again.");
  }
  return hasVariations ? postMultiVariant(ctx) : postSingleVariant(ctx);
}

exports.ebayCreateListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET, geminiApiKey], timeoutSeconds: 120, memory: "512MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    return ebayCreateListingCore(uid, request.data?.productId);
  }
);

/**
 * Withdraw a product's eBay listing(s): the item stops being purchasable, the offer(s)
 * stay, so a re-post re-publishes the same offer and usually the same listing id.
 * Shared by ebayDeleteListing and the "End listing" sold-out setting (sales.js).
 * `call` is the eBay transport (tests swap it). Already-withdrawn / gone is success.
 */
async function withdrawEbayListing(uid, product, productId, call = ebayRequest) {
  const alreadyGone = (e) => {
    const code = e?.ebayErrors?.[0]?.errorId;
    // 25702 = nothing published to withdraw; 404 / 25713 = offer or group not found.
    return code === 25702 || code === 25713 || e?.status === 404;
  };
  const multi = !!(product.ebayHasVariations || product.ebayInventoryItemGroupKey);
  if (multi) {
    // A big product is several eBay listings (`ebayGroups`); withdraw every one.
    const groupKeys = Array.isArray(product.ebayGroups) && product.ebayGroups.length
      ? product.ebayGroups.map((g) => g.groupKey)
      : [product.ebayInventoryItemGroupKey || productId];
    for (const groupKey of groupKeys) {
      try {
        await call(uid, "POST", "/sell/inventory/v1/offer/withdraw_by_inventory_item_group", {
          inventoryItemGroupKey: groupKey,
          marketplaceId: MARKETPLACE_ID,
        });
      } catch (e) {
        if (!alreadyGone(e)) throw e;
        console.warn(`[withdrawEbayListing] ${productId}: group ${groupKey} not found / nothing published (${e?.ebayErrors?.[0]?.errorId ?? e?.status})`);
      }
    }
  } else {
    let offerId = product.ebayOfferId;
    if (!offerId) {
      try {
        offerId = (await resolveEbayOffer(uid, product, productId))?.offerId;
      } catch (_) {
        throw new HttpsError(
          "not-found",
          "No eBay offer found for this listing. If you already ended it manually on eBay, you can mark it as removed here."
        );
      }
    }
    if (offerId) {
      try {
        await call(uid, "POST", `/sell/inventory/v1/offer/${offerId}/withdraw`);
      } catch (e) {
        if (!alreadyGone(e)) throw e;
        console.warn(`[withdrawEbayListing] ${productId}: offer ${offerId} not found / nothing published (${e?.ebayErrors?.[0]?.errorId ?? e?.status})`);
      }
    }
  }

  // Never report success while eBay still sells it (2026-12-03: a bulk delete on the web
  // left listings live — a stored offer id that eBay no longer knew counted as "already
  // gone"). Look the product's SKUs up and withdraw any offer still published.
  let live = await findPublishedEbayOffers(uid, product, productId, call);
  if (live.length && !multi) {
    for (const o of live) {
      try {
        await call(uid, "POST", `/sell/inventory/v1/offer/${o.offerId}/withdraw`);
      } catch (e) {
        if (!alreadyGone(e)) throw e;
      }
    }
    live = await findPublishedEbayOffers(uid, product, productId, call);
  }
  if (live.length) {
    const ids = [...new Set(live.map((o) => o.listingId || o.offerId))].join(", ");
    console.error(`[withdrawEbayListing] ${productId}: still published after withdraw: ${ids}`);
    throw new HttpsError(
      "failed-precondition",
      `eBay still shows this item for sale (listing ${ids}). End it on eBay, then delete again.`
    );
  }
}

/** The product's SKUs on eBay: the product id, or one per variant. */
function ebaySkusFor(product, productId) {
  const variants = Array.isArray(product.variants) ? product.variants : [];
  const multi = product.ebayHasVariations || product.ebayInventoryItemGroupKey;
  if (!multi || !variants.length) return [productId];
  return variants.map((v, i) => v?.ebayVariantSku || variantSkuFor(productId, v, i)).filter(Boolean);
}

/** Offers for the product's SKUs that eBay still has PUBLISHED. A SKU eBay doesn't know = none. */
async function findPublishedEbayOffers(uid, product, productId, call = ebayRequest) {
  const out = [];
  for (const sku of ebaySkusFor(product, productId)) {
    let res;
    try {
      res = await call(uid, "GET", `/sell/inventory/v1/offer?sku=${encodeURIComponent(sku)}&marketplace_id=${MARKETPLACE_ID}`);
    } catch (e) {
      const code = e?.ebayErrors?.[0]?.errorId;
      if (e?.status === 404 || code === 25713 || code === 25702) continue;
      throw e;
    }
    for (const o of res?.offers || []) {
      if (o?.status === "PUBLISHED") out.push({ sku, offerId: o.offerId, listingId: o.listing?.listingId || null });
    }
  }
  return out;
}

// Remove an eBay listing: withdraw the offer(s) so the item is no longer
// purchasable, but KEEP the stable offer pointer(s) (`ebayOfferId` /
// `ebayInventoryItemGroupKey` / `variants[i].ebayOfferId`) so a later re-post
// reuses the same offer(s) rather than creating fresh ones.
exports.ebayDeleteListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 60, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId, force } = request.data;
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

    const db = admin.firestore();
    const docRef = db.collection("products").doc(productId);
    const snap = await docRef.get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    const hasEbay = product.crossPostStatus?.ebay === "active"
      || product.crossPostListingIds?.ebay
      || product.ebayOfferId
      || product.ebayInventoryItemGroupKey;
    if (!hasEbay) {
      throw new HttpsError("failed-precondition", "No eBay listing found.");
    }

    // force=true: user has confirmed they already ended the listing on eBay
    // manually — skip the API call, just clear the Firestore record.
    if (!force) {
      try {
        await withdrawEbayListing(uid, product, productId);
      } catch (e) {
        if (e instanceof HttpsError) throw e;
        const errorMsg = e.ebayErrors?.map((err) => `${err.errorId}: ${err.message}`).join("; ") || e.message;
        throw new HttpsError("internal", `Failed to remove eBay listing: ${errorMsg}`);
      }
    }

    // Clear the live-listing fields; keep the offer pointer(s) for re-posting.
    await docRef.update({
      "crossPostStatus.ebay": admin.firestore.FieldValue.delete(),
      "crossPostListingIds.ebay": admin.firestore.FieldValue.delete(),
      ebayListingId: admin.firestore.FieldValue.delete(),
      ebayListingUrl: admin.firestore.FieldValue.delete(),
      ebayLastSyncedAt: admin.firestore.FieldValue.delete(),
      // Removed on purpose: a restock must not put it back (sales.js restockCore).
      ebayEndedWhenSoldOut: admin.firestore.FieldValue.delete(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      // KEPT: ebayHasVariations, ebayOfferId, ebayInventoryItemGroupKey, and
      // every variants[i].* (ebayVariantSku / ebayOfferId included) so a
      // re-post reuses them.
    });

    return { success: true };
  }
);

// Fetch current eBay listing details for comparison/sync
exports.ebayGetListingDetails = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 30, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId } = request.data;
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

    const db = admin.firestore();
    const snap = await db.collection("products").doc(productId).get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    const wonniPhotos = listingImagesFor(product);
    const wonni = {
      title: product.title ?? "",
      description: canonicalDescription(product),
      price: Number.isFinite(Number(product.listingPrice)) ? Number(product.listingPrice) : null,
      quantity: wonniTotalQuantity(product),
      photoCount: wonniPhotos.length,
      handlingTimeDays: product.shippingInfo?.handlingTimeDays ?? product.handlingTimeDays ?? null,
    };

    try {
      let ebayTitle, ebayDescription, ebayPrice, ebayQuantity, ebayPhotoCount, offerId, listingId, ended;
      if (hasKnownMultiVariantOffers(product)) {
        const data = await readMultiVariantEbayData(uid, product);
        ebayTitle = data.title;
        ebayDescription = data.description;
        ebayPrice = data.price;
        ebayQuantity = data.quantity;
        ebayPhotoCount = data.photoCount;
        offerId = data.offerId;
        listingId = data.listingId;
        ended = data.ended;
      } else {
        let offer = null, sku = null;
        try {
          ({ offer, sku } = await resolveEbayOffer(uid, product, productId));
        } catch (_) {
          // Nothing found anywhere on eBay — treat as ended, not a hard error.
        }
        ended = !offer || offer.status !== "PUBLISHED";
        let inventory = null;
        if (sku) {
          try {
            inventory = await ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`);
          } catch {
            // Ignore inventory fetch error for multi-variant items
          }
        }
        ebayTitle = offer?.title || inventory?.product?.title || "";
        ebayDescription = offer?.listingDescription ?? "";
        ebayPrice = offer?.pricingSummary?.price?.value
          ? parseFloat(offer.pricingSummary.price.value)
          : (offer?.pricingSummary?.minimumAdvertisedPrice?.value ? parseFloat(offer.pricingSummary.minimumAdvertisedPrice.value) : null);
        ebayQuantity = inventory?.availability?.shipToLocationAvailability?.quantity ?? (offer?.availableQuantity ?? 0);
        ebayPhotoCount = inventory?.product?.imageUrls?.length ?? 0;
        offerId = offer?.offerId;
        listingId = offer?.listingId;
      }

      // Ended (user or eBay took it down directly on eBay): a gone listing's
      // title/description/price are meaningless to diff — the only real
      // drift is quantity, which is now 0. Mirror Wonni's own values for
      // everything else so the sync-diff UI's existing "keep eBay version"
      // choice reduces to exactly "mark out of stock" (see readMultiVariantEbayData).
      if (ended) {
        return {
          wonni,
          ebay: { ...wonni, quantity: 0, offerId, listingId, ended: true },
        };
      }

      return {
        wonni,
        ebay: {
          title: ebayTitle,
          description: ebayDescription,
          price: ebayPrice,
          quantity: ebayQuantity,
          photoCount: ebayPhotoCount,
          offerId,
          listingId,
        },
      };
    } catch (e) {
      throw new HttpsError("internal", `Failed to fetch eBay listing: ${e.message}`);
    }
  }
);

// ── In-place edit of a live single-variation listing ──────────────────────
//
// Shared by `ebayUpdateListing` (the app's "save edits" push) and
// `ebaySyncListing({applyFrom:"wonni"})`. Rewritten 2026-10-03: the old inline
// version PUT a bare `{product, condition:"NEW", availability}` inventory
// item — which REPLACES the item, so it wiped the item specifics and package
// weight the create path had filled and relabelled every used item "NEW" —
// then sent `PATCH /offer/{id}` (updateOffer is a PUT), so every call ended
// in an error after the item had already been overwritten. Verified live
// 2026-10-03 on listings 147617463800 / 147617462316: photos, price, condition
// and specifics all land on the public listing with this version.
//
// This builds the item exactly the way `postSingleVariant` does (same
// aspects, condition and package helpers) and updates the offer with the
// real `PUT /offer/{id}` (updateOffer), which eBay applies to the live
// listing when the offer is published.

/** Pure: the two request bodies for an in-place edit. `existingItem` is the
 *  current eBay inventory item — its aspects are kept under ours so a value
 *  eBay already accepted is never dropped by a replace. */
function buildSingleVariantEditPayloads({
  product, title, description, basePrice, offer, existingItem,
  categoryAspects, brand, conditionEnum, conditionDescriptors, listingPolicies, merchantLocationKey,
}) {
  const qty = typeof product.quantity === "number" && product.quantity >= 0 ? product.quantity : 1;
  const aspects = {
    ...(existingItem?.product?.aspects || {}),
    ...buildProductAspects(categoryAspects, brand, title, {}, {
      ...toAspectArrays(product.geminiItemSpecifics),
      ...toAspectArrays(product.ebayAspects),
    }, description),
  };
  const itemPayload = {
    product: { ...toEbayInventoryProduct(product, { imageLimit: 12, title }), aspects },
    ...conditionFields(conditionEnum, conditionDescriptors),
    packageWeightAndSize: ebayPackageWeightAndSize(product),
    availability: { shipToLocationAvailability: { quantity: qty } },
  };
  const offerPayload = buildEbayOfferPayload({
    sku: offer?.sku,
    price: basePrice,
    quantity: qty,
    categoryId: offer?.categoryId,
    description,
    listingPolicies,
    merchantLocationKey,
  }, { forUpdate: true });
  // updateOffer replaces the offer: with no policies to send (account without
  // business policies, or the lookup failed) leave the key out rather than
  // send `undefined`/an empty object that would clear what the offer has.
  if (!listingPolicies) delete offerPayload.listingPolicies;
  if (!merchantLocationKey) delete offerPayload.merchantLocationKey;
  return { itemPayload, offerPayload };
}

/** The current offer for a product: the stored pointer first (cheap, exact),
 *  the migrate/search recovery only when that is missing or gone. */
async function currentSingleOffer(uid, product, productId) {
  if (product.ebayOfferId) {
    const offer = await getOfferOrNull(uid, product.ebayOfferId);
    if (offer?.offerId) return { offer, offerId: offer.offerId, sku: offer.sku || productId };
  }
  const resolved = await resolveEbayOffer(uid, product, productId);
  const offer = resolved.offer || await ebayRequest(uid, "GET", `/sell/inventory/v1/offer/${resolved.offerId}`);
  return { offer, offerId: resolved.offerId, sku: resolved.sku || offer?.sku || productId };
}

async function pushSingleVariantEdit(uid, product, productId) {
  const { offer, offerId, sku } = await currentSingleOffer(uid, product, productId);

  const { title, description } = ebayListingText(product);
  const basePrice = resolveListingPrice(product);
  const categoryId = offer?.categoryId || await resolveCategoryId(uid, title, product);

  const handlingTimeDays = product.shippingInfo?.handlingTimeDays ?? product.handlingTimeDays;
  const [categoryAspects, conditionPolicy, existingItem, freshPolicies] = await Promise.all([
    getCategoryAspects(categoryId),
    getConditionPolicy(uid, categoryId),
    ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`).catch(() => null),
    getListingPolicies(uid, handlingTimeDays).catch((e) => {
      console.warn("[ebay edit] keeping the offer's existing listing policies:", e.message);
      return null;
    }),
  ]);
  const brand = resolveBrand(product);
  const { conditionEnum, conditionDescriptors } = resolveItemCondition(product, conditionPolicy);
  const existingPolicies = offer?.listingPolicies?.fulfillmentPolicyId ? offer.listingPolicies : null;

  const build = ({ addedAspects = {}, condition } = {}) => {
    const payloads = buildSingleVariantEditPayloads({
      product, title, description, basePrice,
      offer: { ...offer, sku, categoryId },
      existingItem, categoryAspects, brand,
      conditionEnum: condition || conditionEnum,
      conditionDescriptors: condition ? undefined : conditionDescriptors,
      listingPolicies: freshPolicies || existingPolicies,
      merchantLocationKey: offer?.merchantLocationKey,
    });
    Object.assign(payloads.itemPayload.product.aspects, addedAspects);
    return payloads;
  };
  // Recovery overrides (aspects eBay asked for, a fallback condition) stick for
  // every later attempt, not just the refresh that introduced them.
  let overrides = {};
  const putItem = (next) => {
    if (next) overrides = next;
    return ebayRequest(uid, "PUT", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`, build(overrides).itemPayload);
  };

  // Item first (title, photos, specifics, condition, package), then the offer
  // (price, description, quantity, policies). Both revise a published listing
  // in place. A missing-aspect / rejected-condition answer is retried through
  // the same recovery loop the create path uses.
  await publishWithRecovery({
    doPublish: async () => {
      await putItem();
      await ebayRequest(uid, "PUT", `/sell/inventory/v1/offer/${offerId}`, build(overrides).offerPayload);
      // Only an unpublished (withdrawn / never published) offer needs publishing.
      if (offer?.status !== "PUBLISHED") {
        await ebayRequest(uid, "POST", `/sell/inventory/v1/offer/${offerId}/publish`);
      }
    },
    refresh: putItem,
    categoryAspects, brand, title, description,
  });
  return { offerId, sku };
}


// Sync bidirectional: apply chosen version (wonni or ebay) to the other platform
exports.ebaySyncListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 300, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId, applyFrom } = request.data;
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");
    if (!["wonni", "ebay"].includes(applyFrom)) throw new HttpsError("invalid-argument", "applyFrom must be 'wonni' or 'ebay'.");

    const db = admin.firestore();
    const docRef = db.collection("products").doc(productId);
    const snap = await docRef.get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    try {
      const isMultiVariant = product.ebayHasVariations || !!product.ebayInventoryItemGroupKey
        || buildEbayVariations(product) !== null;

      if (isMultiVariant) {
        if (applyFrom === "wonni") {
          await syncMultiVariantToEbay(uid, product, productId, docRef);
        } else {
          await syncMultiVariantFromEbay(uid, product, productId, docRef);
        }
      } else if (applyFrom === "ebay") {
        // Pull eBay version to Wonni. First check whether the listing is
        // even still live — a gone/unpublished offer has no meaningful
        // title/description/price to pull, only "mark out of stock" (see
        // readMultiVariantEbayData's comment for the full ended-listing design).
        let offer = null, sku = null;
        try {
          ({ offer, sku } = await resolveEbayOffer(uid, product, productId));
        } catch (_) {
          // Nothing found anywhere on eBay — treat as ended.
        }
        const ended = !offer || offer.status !== "PUBLISHED";
        if (ended) {
          await docRef.update({ quantity: 0 });
        } else {
          const inventory = await ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`);

          const updatePayload = {
            title: offer?.title ?? product.title,
            description: offer?.listingDescription ?? product.description,
            listingPrice: offer?.pricingSummary?.price?.value
              ? parseFloat(offer.pricingSummary.price.value)
              : product.listingPrice,
          };

          if (inventory?.availability?.shipToLocationAvailability?.quantity != null) {
            updatePayload.quantity = inventory.availability.shipToLocationAvailability.quantity;
          }

          await docRef.update(updatePayload);
        }
      } else {
        // applyFrom === "wonni": push Wonni version to eBay (title,
        // description, price, photos, shipping/handling time, quantity).
        await pushSingleVariantEdit(uid, product, productId);
      }

      // Update sync timestamp
      await docRef.update({
        ebayLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { success: true };
    } catch (e) {
      console.error(`[ebaySyncListing] ${productId} failed: ${e.message}`);
      throw new HttpsError("internal", `Failed to sync listing: ${e.message}`);
    }
  }
);

// Push the Wonni doc's current data to an already-live multi-variation eBay
// listing. Reuses `postMultiVariant` — the same PUT-items → PUT-group →
// per-variant offer create-or-update → publish_by_inventory_item_group flow
// the create path uses. Each variant already carries its stable
// `ebayVariantSku` / `ebayOfferId` from the original post, so this updates
// those inventory items/offers and republishes in place rather than minting
// new SKUs or offers.
async function syncMultiVariantToEbay(uid, product, productId, docRef) {
  const { title, description } = ebayListingText(product);
  const basePrice = resolveListingPrice(product);

  const [merchantLocationKey, listingPolicies, categoryId] = await Promise.all([
    getMerchantLocationKey(uid),
    getListingPolicies(uid, product.shippingInfo?.handlingTimeDays ?? product.handlingTimeDays),
    resolveCategoryId(uid, title, product),
  ]);
  const [categoryAspects, conditionPolicy] = await Promise.all([
    getCategoryAspects(categoryId),
    getConditionPolicy(uid, categoryId),
  ]);
  const brand = resolveBrand(product);
  const { conditionEnum, conditionDescriptors } = resolveItemCondition(product, conditionPolicy);

  await postMultiVariant({
    uid, product, productId, docRef, basePrice, categoryId, listingPolicies,
    merchantLocationKey, title, description, categoryAspects, brand, conditionEnum, conditionDescriptors,
  });
}

// Pull the live eBay group + per-variant offers/inventory items back onto the
// Wonni doc. Mirrors `ebayGetListing`'s multi-variant read, but writes the
// result back: group title/description at the top level, and per-variant
// price/quantity into `product.variants`. Always read-modify-write the WHOLE
// `variants` array — a dotted `variants.N.x` update path clobbers the array
// into a map and drops every other field on each variant.
async function syncMultiVariantFromEbay(uid, product, productId, docRef) {
  // First group carries the title/description; the rest are "Part N of M" copies.
  const group = (await fetchEbayGroups(uid, product, productId))[0]?.group ?? null;

  const baseVariants = Array.isArray(product.variants) ? product.variants : Object.values(product.variants || {});
  const nextVariants = await Promise.all(baseVariants.map(async (v) => {
    if (!v.ebayOfferId && !v.ebayVariantSku) return v;
    const [offer, item] = await Promise.all([
      v.ebayOfferId ? getOfferOrNull(uid, v.ebayOfferId) : null,
      v.ebayVariantSku ? readEbayInventoryItem(uid, v.ebayVariantSku) : null,
    ]);
    const next = { ...v };
    // Ended (offer gone or unpublished) — mirrors the ended-listing handling
    // in readMultiVariantEbayData/ebaySyncListing's single-variant branch:
    // no meaningful price to pull, just mark this variant out of stock.
    if (!offer || offer.status !== "PUBLISHED") {
      next.quantity = 0;
      return next;
    }
    if (offer.pricingSummary?.price?.value != null) {
      const ebayPrice = parseFloat(offer.pricingSummary.price.value);
      // Only an actual difference becomes the variant's own price: a size that
      // follows its variation's (or the listing's) price keeps following it.
      const current = resolvedVariantPrice(product, v) ?? Number(product.listingPrice);
      if (!(Number.isFinite(current) && Math.abs(current - ebayPrice) < 0.005)) next.price = ebayPrice;
    }
    if (item?.availability?.shipToLocationAvailability?.quantity != null) {
      next.quantity = item.availability.shipToLocationAvailability.quantity;
    }
    return next;
  }));

  const updatePayload = { variants: nextVariants };
  if (group?.title) updatePayload.title = stripGroupTitle(group.title);
  if (group?.description != null) updatePayload.description = group.description;

  await docRef.update(updatePayload);
}

// Push the Wonni doc to its live eBay listing, whichever shape it has.
// Multi-variation goes through the item-group flow `postMultiVariant` uses
// (PUT items → PUT group → per-variant offers → publish_by_inventory_item_group;
// every variant keeps its stored SKU/offer, so the live listing is revised in
// place). Before 2026-11-11 this threw `unimplemented` ("delete and re-post").
// `deps` are injectable for tests.
async function pushEbayEdit(uid, product, productId, docRef, deps = {}) {
  const pushMulti = deps.pushMulti || syncMultiVariantToEbay;
  const pushSingle = deps.pushSingle || pushSingleVariantEdit;
  const isMulti = product.ebayHasVariations === true
    || !!product.ebayInventoryItemGroupKey
    || buildEbayVariations(product) !== null;
  if (isMulti) return pushMulti(uid, product, productId, docRef);
  return pushSingle(uid, product, productId);
}

// Update an eBay listing with current Wonni product data (title, description, price, images, variations/quantities, shipping)
exports.ebayUpdateListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 300, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId } = request.data;
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

    const db = admin.firestore();
    const docRef = db.collection("products").doc(productId);
    const snap = await docRef.get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    try {
      await pushEbayEdit(uid, product, productId, docRef);

      // Update last-synced timestamp
      await docRef.update({
        ebayLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { success: true };
    } catch (e) {
      // Logged, not just thrown: four failed calls on 2026-10-03 left nothing in the
      // logs to say which eBay step had rejected what.
      console.error(`[ebayUpdateListing] ${productId} failed: ${e.message}`);
      if (e instanceof HttpsError) throw e;
      throw new HttpsError("internal", `Failed to update eBay listing: ${e.message}`);
    }
  }
);

// Pull sync: check eBay listing drift against local Wonni product
exports.ebayPullSync = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 30, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const { productId } = request.data;
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

    const db = admin.firestore();
    const snap = await db.collection("products").doc(productId).get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    try {
      let ebayTitle, ebayPrice, ebayQuantity, offerId, listingId, ended;
      if (hasKnownMultiVariantOffers(product)) {
        const data = await readMultiVariantEbayData(uid, product);
        ebayTitle = data.title;
        ebayPrice = data.price;
        ebayQuantity = data.quantity;
        offerId = data.offerId;
        listingId = data.listingId;
        ended = data.ended;
      } else {
        let offer = null, sku = null;
        try {
          ({ offer, sku } = await resolveEbayOffer(uid, product, productId));
        } catch (_) {
          // Nothing found anywhere on eBay — treat as ended, not a hard error.
        }
        ended = !offer || offer.status !== "PUBLISHED";
        let inventory = null;
        if (sku) {
          try {
            inventory = await ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`);
          } catch (_) {}
        }
        ebayTitle = offer?.title || inventory?.product?.title || "";
        ebayPrice = offer?.pricingSummary?.price?.value
          ? parseFloat(offer.pricingSummary.price.value)
          : (offer?.pricingSummary?.minimumAdvertisedPrice?.value ? parseFloat(offer.pricingSummary.minimumAdvertisedPrice.value) : null);
        ebayQuantity = inventory?.availability?.shipToLocationAvailability?.quantity ?? (offer?.availableQuantity ?? 0);
        offerId = offer?.offerId;
        listingId = offer?.listingId;
      }

      const localTitle = product.title ?? "";
      const localPrice = Number(product.listingPrice);
      const localQuantity = wonniTotalQuantity(product);

      // Ended (taken down directly on eBay): title/price of a gone listing
      // aren't meaningful drift — surface only the quantity→0 row, so
      // "keep eBay version" in the sync-diff UI means exactly "mark out of
      // stock" (see readMultiVariantEbayData's comment for the full design).
      const diff = [];
      if (ended) {
        ebayQuantity = 0;
        if (localQuantity !== 0) diff.push({ field: "quantity", wonni: localQuantity, external: 0 });
      } else {
        if (ebayTitle && ebayTitle !== localTitle) {
          diff.push({ field: "title", wonni: localTitle, external: ebayTitle });
        }
        if (ebayPrice != null && Number.isFinite(localPrice) && Math.abs(ebayPrice - localPrice) > 0.01) {
          diff.push({ field: "price", wonni: localPrice, external: ebayPrice });
        }
        if (ebayQuantity != null && ebayQuantity !== localQuantity) {
          diff.push({ field: "quantity", wonni: localQuantity, external: ebayQuantity });
        }
      }

      const hasDrift = diff.length > 0;

      return {
        hasDrift,
        diff,
        ebayData: {
          title: ebayTitle,
          price: ebayPrice,
          quantity: ebayQuantity,
          offerId,
          listingId,
          ended,
        },
        lastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
      };
    } catch (e) {
      console.warn("eBay pull sync check error:", e.message);
      return { hasDrift: false, diff: [], error: e.message };
    }
  }
);

// Import pull sync changes into local Wonni product
exports.ebayImportPullSync = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

  const { productId, fields } = request.data;
  if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");
  if (!fields || typeof fields !== "object") throw new HttpsError("invalid-argument", "Missing fields to update.");

  const db = admin.firestore();
  const docRef = db.collection("products").doc(productId);
  const snap = await docRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "Product not found.");

  const product = snap.data();
  if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

  const updatePayload = {
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    ebayLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  if (fields.title) updatePayload.title = fields.title;
  if (typeof fields.price === "number") updatePayload.listingPrice = fields.price;
  if (typeof fields.quantity === "number") {
    if (product.ebayHasVariations && Array.isArray(product.variants)) {
      // Rewrite the whole array — a dotted `variants.N.x` path clobbers it to a map.
      updatePayload.variants = product.variants.map((v) => ({ ...v, quantity: Math.max(0, fields.quantity) }));
    } else {
      updatePayload.quantity = fields.quantity;
    }
  }

  await docRef.update(updatePayload);
  return { success: true };
});

// Fetch ANY eBay listing by its item id (Browse API, app token, no
// ownership check) — used to seed a new product from an existing eBay
// listing (iOS's "paste an eBay URL" import). `fetchImpl` is injectable so
// this is testable without a live eBay call. Accept-Language pinned to
// en-US: undici's default `*` value gets rejected by eBay error 25709 on
// REST calls (see wonni-repo memory on this).
async function ebayImportListingCore(itemId, { fetchImpl = fetch } = {}) {
  const appToken = await getEbayAppTokenCached();
  const res = await fetchImpl(
    `https://${ebayApiHost()}/buy/browse/v1/item/get_item_by_legacy_id?legacy_item_id=${encodeURIComponent(itemId)}`,
    {
      headers: {
        Authorization: `Bearer ${appToken}`,
        "X-EBAY-C-MARKETPLACE-ID": "EBAY_US",
        "Accept-Language": "en-US",
        "Content-Language": "en-US",
      },
    }
  );
  const json = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new HttpsError(
      "not-found",
      `eBay item ${itemId} not found or unavailable (${res.status}): ${json.errors?.[0]?.message ?? JSON.stringify(json)}`
    );
  }

  const price = parseFloat(json.price?.value ?? "0");
  const imageUrls = [json.image?.imageUrl, ...(json.additionalImages ?? []).map((i) => i.imageUrl)].filter(Boolean);

  return {
    title: json.title ?? "",
    price: Number.isFinite(price) ? price : 0,
    description: (json.shortDescription ?? json.description ?? "").toString(),
    imageUrls,
    condition: json.condition ?? "",
  };
}

exports.ebayImportListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 30, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const { itemId } = request.data ?? {};
    if (!itemId) throw new HttpsError("invalid-argument", "Missing itemId.");
    return ebayImportListingCore(itemId);
  }
);

// READ: the full current state of a product's eBay listing, pulled live from
// the Inventory API. Single- or multi-variation. Uses the stable pointers on
// the product doc (ebayOfferId / ebayInventoryItemGroupKey /
// variants[i].ebayOfferId) — no reliance on the group-key offer query.
async function readEbayInventoryItem(uid, sku) {
  try {
    return await ebayRequest(uid, "GET", `/sell/inventory/v1/inventory_item/${encodeURIComponent(sku)}`);
  } catch (e) {
    if (e.status === 404) return null;
    throw e;
  }
}

function shapeOffer(o) {
  if (!o) return null;
  return {
    offerId: o.offerId,
    sku: o.sku,
    status: o.status, // PUBLISHED | UNPUBLISHED
    price: o.pricingSummary?.price?.value != null ? parseFloat(o.pricingSummary.price.value) : null,
    availableQuantity: o.availableQuantity ?? null,
    categoryId: o.categoryId ?? null,
    listingId: o.listing?.listingId ?? null,
    listingStatus: o.listing?.listingStatus ?? null, // ACTIVE | ENDED | ...
    soldQuantity: o.listing?.soldQuantity ?? 0,
  };
}

exports.ebayGetListing = onCall(
  { secrets: [EBAY_CLIENT_ID, EBAY_CLIENT_SECRET], timeoutSeconds: 60, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");
    const { productId } = request.data ?? {};
    if (!productId) throw new HttpsError("invalid-argument", "Missing productId.");

    const snap = await admin.firestore().collection("products").doc(productId).get();
    if (!snap.exists) throw new HttpsError("not-found", "Product not found.");
    const product = snap.data();
    if (product.userId !== uid) throw new HttpsError("permission-denied", "Not your product.");

    const hasVariations = product.ebayHasVariations || !!product.ebayInventoryItemGroupKey;
    const variants = Array.isArray(product.variants) ? product.variants : Object.values(product.variants || {});

    try {
      if (hasVariations) {
        const groupList = await fetchEbayGroups(uid, product, productId);
        const groupKey = groupList[0].groupKey;
        const group = groupList[0].group;

        const rows = await Promise.all(
          variants
            .filter((v) => v.ebayOfferId || v.ebayVariantSku)
            .map(async (v) => {
              const [offer, item] = await Promise.all([
                v.ebayOfferId ? getOfferOrNull(uid, v.ebayOfferId) : null,
                v.ebayVariantSku ? readEbayInventoryItem(uid, v.ebayVariantSku) : null,
              ]);
              return {
                sku: v.ebayVariantSku ?? null,
                optionValues: item?.product?.aspects ?? null,
                quantity: item?.availability?.shipToLocationAvailability?.quantity ?? null,
                condition: item?.condition ?? null,
                packageWeightAndSize: item?.packageWeightAndSize ?? null,
                offer: shapeOffer(offer),
              };
            })
        );

        const anyLive = rows.find((r) => r.offer?.listingStatus === "ACTIVE");
        return {
          productId,
          hasVariations: true,
          found: !!group || rows.some((r) => r.offer || r.optionValues),
          listingId: anyLive?.offer?.listingId ?? product.ebayListingId ?? null,
          listingStatus: anyLive ? "ACTIVE" : (rows.some((r) => r.offer) ? "NOT_PUBLISHED" : "GONE"),
          listingUrl: product.ebayListingUrl ?? null,
          inventoryItemGroupKey: groupKey,
          // One entry per eBay listing: a product over eBay's 250-variation /
          // 30-value limits is split across several (see ebay_variant_groups.js).
          groups: groupList.map(({ groupKey: key, group: g }) => ({
            groupKey: key,
            title: g?.title ?? null,
            variantSKUs: g?.variantSKUs ?? [],
            found: !!g,
            listingId: (product.ebayGroups || []).find((x) => x.groupKey === key)?.listingId
              ?? (key === groupKey ? product.ebayListingId ?? null : null),
          })),
          group: group && {
            title: group.title ?? null,
            description: group.description ?? null,
            imageCount: group.imageUrls?.length ?? 0,
            variesBy: group.variesBy?.specifications ?? null,
            variantSKUs: group.variantSKUs ?? [],
          },
          variants: rows,
          totalSold: rows.reduce((s, r) => s + (r.offer?.soldQuantity ?? 0), 0),
        };
      }

      // single-variant
      const offerId = product.ebayOfferId
        || (/^\d{12}$/.test(String(product.crossPostListingIds?.ebay || "")) ? null : product.crossPostListingIds?.ebay);
      const [offer, item] = await Promise.all([
        offerId ? getOfferOrNull(uid, offerId) : null,
        readEbayInventoryItem(uid, productId),
      ]);
      return {
        productId,
        hasVariations: false,
        found: !!(offer || item),
        listingId: offer?.listing?.listingId ?? product.ebayListingId ?? null,
        listingStatus: offer?.listing?.listingStatus ?? (offer ? "NOT_PUBLISHED" : "GONE"),
        listingUrl: product.ebayListingUrl ?? null,
        title: item?.product?.title ?? null,
        description: offer?.listingDescription ?? null,
        imageCount: item?.product?.imageUrls?.length ?? 0,
        condition: item?.condition ?? null,
        quantity: item?.availability?.shipToLocationAvailability?.quantity ?? null,
        packageWeightAndSize: item?.packageWeightAndSize ?? null,
        aspects: item?.product?.aspects ?? null,
        offer: shapeOffer(offer),
      };
    } catch (e) {
      if (e instanceof HttpsError) throw e;
      const msg = e.ebayErrors?.map((x) => `${x.errorId}: ${x.message}`).join("; ") || e.message;
      throw new HttpsError("internal", `Failed to read eBay listing: ${msg}`);
    }
  }
);

module.exports = {
  ebayCreateListing: exports.ebayCreateListing,
  ebayDeleteListing: exports.ebayDeleteListing,
  ebayUpdateListing: exports.ebayUpdateListing,
  ebayGetListing: exports.ebayGetListing,
  ebayGetListingDetails: exports.ebayGetListingDetails,
  ebaySyncListing: exports.ebaySyncListing,
  ebayPullSync: exports.ebayPullSync,
  ebayImportPullSync: exports.ebayImportPullSync,
  ebayImportListing: exports.ebayImportListing,
  ebaySetListingFormat: exports.ebaySetListingFormat,
  ebaySetShippingRule: exports.ebaySetShippingRule,
  ebayListShippingRules: exports.ebayListShippingRules,
  // shared helpers (used by sales.js cascade)
  variantSkuFor,
  ebayPackageWeightAndSize,
  // app-level (client_credentials) token — shared with ebay_comps.js instead
  // of each spinning up its own cache (Browse API is public data, same token
  // works for any caller).
  getEbayAppTokenCached,
  // testable core (used by functions/test/ebay_import_listing.test.js)
  _internal: {
    productConditionToEbayEnum,
    sanitizeEbayText,
    ebayListingText,
    ebayPolicyError,
    toAspectArrays, resolveItemCondition, conditionFields,
    resolveCategoryId,
    ebayImportListingCore, ebayCreateListingCore, withdrawEbayListing, findPublishedEbayOffers,
    buildShippingRuleName, buildShippingRulePayload,
    validateListingFormatInput, buildEbayOfferPayload,
    buildSingleVariantEditPayloads, pushSingleVariantEdit, pushEbayEdit, mapLimit, postMultiVariant,
    fillValueForAspect, buildProductAspects, hasRealOptions, getCategoryAspects, resolveBrand,
    categoryQuery, suggestCategoryId, ebayTaxonomyFetch,
    setPublicFetch: (f, sleepFn) => { _aspectCache.clear(); _ebayPublicFetch = f || ((...a) => fetch(...a)); _ebayPublicSleep = sleepFn || ((ms) => new Promise((r) => setTimeout(r, ms))); _appTokenCache = { token: f ? "test" : null, exp: f ? Date.now() + 1e9 : 0 }; },
  },
};
