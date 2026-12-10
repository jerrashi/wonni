/**
 * contracts/listings.js — cross-post create / delete / sync.
 *
 * Scope for now: the eBay path, which is the confirmed shared surface (both
 * apps call `ebayCreateListing`). TikTok / Etsy / Wonni follow the same
 * `{ productId }`-in shape and get added here as their functions are folded
 * into the consolidated codebase (BACKEND.md §Consolidation).
 *
 * The request key is `productId`, not `listingId` — iOS already calls
 * `ebayCreateListing({ productId })` (`wonni/wonni/Views/ProfileView.swift`
 * :829, :1775), matching this contract.
 */

const { z } = require("zod");
const { ProductIdSchema, CrossPostPlatformSchema } = require("./_shared");

/** Every cross-post create/delete/sync callable takes at least this. */
const ProductRefRequestSchema = z.object({
  productId: ProductIdSchema,
});

const EbayCreateListingRequestSchema = ProductRefRequestSchema.extend({
  /** Override the listing title without editing the product doc. */
  titleOverride: z.string().max(80).nullish(),
  /** Skip the AI gap-fill of blank shared fields for this call. */
  skipAutofill: z.boolean().default(false),
});

const EbayCreateListingResponseSchema = z.object({
  listingId: z.string(),                    // numeric eBay listingId, as a string
  /** Single-variant listing. */
  offerId: z.string().nullish(),
  /** Multi-variant listing. */
  inventoryItemGroupKey: z.string().nullish(),
  variantOfferIds: z.record(z.string(), z.string()).nullish(),
  listingUrl: z.string().url(),
  /** Set when eBay refused the post as identical to another Wonni product's live
   *  listing and the product was renamed "Title (n)" and re-posted. */
  renamedTo: z.string().nullish(),
});

const EbayListingVariantGroupSchema = z.object({
  title: z.string().nullish(),
  variesBy: z.array(z.string()).nullish(),
  variantSkus: z.array(z.string()).nullish(),
});

const EbayGetListingResponseSchema = z.object({
  productId: ProductIdSchema,
  listingId: z.string().nullable(),
  status: z.string(),
  totalSold: z.number().int(),
  group: EbayListingVariantGroupSchema.nullish(),
});

const CrossPostStatusResponseSchema = z.object({
  productId: ProductIdSchema,
  platform: CrossPostPlatformSchema,
  status: z.enum(["active", "inactive", "sold", "error", "none"]),
  listingId: z.string().nullish(),
});

module.exports = {
  ProductRefRequestSchema,
  EbayListingVariantGroupSchema,
  contracts: [
    {
      name: "ebayCreateListing",
      summary: "Create or re-publish an eBay listing from a products/{id} doc (single or multi-variant).",
      request: EbayCreateListingRequestSchema,
      response: EbayCreateListingResponseSchema,
    },
    {
      name: "ebayDeleteListing",
      summary: "Withdraw the eBay offer(s); keep the stable offer pointers for a later re-post.",
      request: ProductRefRequestSchema,
      response: z.object({ ok: z.literal(true) }),
    },
    {
      name: "ebayGetListing",
      summary: "Live READ from the eBay Inventory API via the doc's stable pointers.",
      request: ProductRefRequestSchema,
      response: EbayGetListingResponseSchema,
    },
    {
      name: "ebayUpdateListing",
      summary: "Apply product-doc edits to the live eBay listing (single-variant only for now).",
      request: ProductRefRequestSchema,
      response: CrossPostStatusResponseSchema,
    },
    {
      name: "startPostJob",
      summary: "Post a product to eBay or Etsy as a BACKGROUND job (for products split across several listings). Returns a job id at once; progress is on postJobs/{jobId} (status queued|running|partial|done|failed, groupsDone/groupsTotal, groups[]). An unfinished job for the same product+platform is returned instead of starting a second.",
      request: ProductRefRequestSchema.extend({ platform: z.enum(["ebay", "etsy"]) }),
      response: z.object({ jobId: z.string(), alreadyRunning: z.boolean() }),
    },
    {
      name: "deleteProductEverywhere",
      summary: "Stop selling a product everywhere: delete its live eBay / Etsy / TikTok listings in parallel, then the products/{id} doc. If any platform delete fails the doc is KEPT (retry-safe) and the failures are returned. Mercari has no delete automation, so it is reported in manualRemoval.",
      request: ProductRefRequestSchema,
      response: z.object({
        /** true = the products/{id} doc was deleted. */
        deleted: z.boolean(),
        /** API platforms whose listing was removed this call. */
        removedFrom: z.array(z.string()),
        failed: z.array(z.object({ platform: z.string(), error: z.string() })),
        /** Platforms the user must remove by hand (Mercari). */
        manualRemoval: z.array(z.string()),
      }),
    },
    {
      name: "pushProductEdits",
      summary: "After editing products/{id} (e.g. bulk edit), push its current title / description / price / package to every platform where it is live: eBay, Etsy and TikTok in parallel. One failing never stops the others. Mercari has no edit automation, so it is reported in manualUpdate.",
      request: ProductRefRequestSchema,
      response: z.object({
        /** API platforms whose listing was updated this call. */
        updated: z.array(z.string()),
        failed: z.array(z.object({ platform: z.string(), error: z.string() })),
        /** Platforms the user must update by hand (Mercari). */
        manualUpdate: z.array(z.string()),
      }),
    },
    {
      name: "postToWonni",
      summary: "Publish a products/{id} to the Wonni marketplace feed (listings/{id}, status:active). Skips a re-write when a live listing already exists.",
      request: ProductRefRequestSchema.extend({
        /** The phone's own AI tracking (on-device Vision title, Undo AI taps): no product field holds them. */
        aiTracking: z.object({
          visionTitle: z.string().nullish(),
          visionTitleAccepted: z.boolean().optional(),
          undoCount: z.number().int().nonnegative().optional(),
        }).optional(),
      }),
      response: z.object({
        listingId: z.string(),
        alreadyPosted: z.boolean(),
        /** true = a live listing already existed; only the product flags were synced. */
        skipped: z.boolean().optional(),
      }),
    },
  ],
};
