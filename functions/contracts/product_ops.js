/**
 * contracts/product_ops.js — the platform-agnostic product operations.
 *
 * Both apps edit a product the same way: they collect input however suits the
 * device (iOS photo picker, web file input) and call ONE operation with a
 * structured request; every operation answers with the same envelope
 * (`ProductOpResultSchema`), which both apps render identically.
 *
 * Operation catalog (2026-12-06, user: "decompose the apps into CRUD"):
 *   create  — import / textToListings / commitListingProposals (existing)
 *   update  — productUpdate (here): save fields + push to every live marketplace
 *   delete  — deleteProductEverywhere (contracts/listings.js)
 *   stock   — adjustQuantityAndCascade / markSoldOutAndCascade (contracts/sales.js)
 *   publish — per-platform *CreateListing for now (a productPublish wrapper is next)
 * Reads are NOT operations: both apps listen to products/{id} directly.
 */

const { z } = require("zod");
const { ProductIdSchema } = require("./_shared");

/** What happened on one marketplace because of an operation. */
/** updated = pushed; failed = pushed and refused; skipped = not pushed (see message);
 *  needsClient = no API (Mercari) — the app or extension must apply it. */
const PlatformOutcomeStateSchema = z.enum(["updated", "failed", "skipped", "needsClient"]);

const PlatformOutcomeSchema = z.object({
  state: PlatformOutcomeStateSchema,
  message: z.string().nullish(),
});

/** The envelope every product operation returns. */
const ProductOpResultSchema = z.object({
  productId: ProductIdSchema,
  /** Keyed by platform id (ebay / etsy / tiktok / mercari). Absent = not live there. */
  platforms: z.record(z.string(), PlatformOutcomeSchema),
  /** Plain sentences for the user, e.g. "2 photos aren't uploaded yet." */
  warnings: z.array(z.string()),
});

/** Editable product fields. Typed where a wrong type would break a marketplace;
 *  any other plain top-level field passes through (the server refuses the ones it
 *  owns — see product_update.js SERVER_OWNED). */
const ProductFieldsPatchSchema = z.object({
  title: z.string().max(500).optional(),
  description: z.string().nullish(),
  listingPrice: z.number().positive().nullish(),
  sourcePrice: z.number().nonnegative().nullish(),
  /** Auto-lower price (auto_lower.js): `amount` off every `everyDays` down to `minPrice`. null = off. */
  autoLower: z.object({
    amount: z.number().positive(),
    everyDays: z.union([z.literal(3), z.literal(5), z.literal(7), z.literal(14), z.literal(30)]),
    minPrice: z.number().positive(),
  }).nullish(),
  quantity: z.number().int().nonnegative().optional(),
  condition: z.string().nullish(),
  brand: z.string().nullish(),
  tags: z.array(z.string()).optional(),
  /** Fetchable photo URLs, in order. Every one must exist. */
  images: z.array(z.string()).optional(),
  listingImages: z.array(z.string()).optional(),
  // Plain objects in the contract (each still checked below) so the Swift codegen
  // doesn't mint new structs that steal the names of the doc-shape types.
  imageAssets: z.array(z.record(z.string(), z.unknown()))
    .refine((a) => a.every((x) => typeof x.url === "string"), "every imageAssets entry needs a url").optional(),
  options: z.array(z.record(z.string(), z.unknown()))
    .refine((a) => a.every((o) => typeof o.name === "string" && Array.isArray(o.values)), "every option needs a name and values").optional(),
  /** Whole array, never a dotted path. Marketplace pointers (ebayOfferId, …) are kept server-side. */
  variants: z.array(z.record(z.string(), z.unknown()))
    .refine((a) => a.every((v) => typeof v.id === "string" && v.id.length > 0), "every variant needs an id").optional(),
  weightLbs: z.number().nonnegative().nullish(),
  weightOz: z.number().nonnegative().nullish(),
  lengthIn: z.number().nonnegative().nullish(),
  widthIn: z.number().nonnegative().nullish(),
  heightIn: z.number().nonnegative().nullish(),
}).passthrough();

/** One photo's background → plain white (remove_background.js). Send the bytes
 *  (a phone draft not uploaded yet) OR a photo URL in our bucket. */
const RemovePhotoBackgroundRequestSchema = z.object({
  imageBase64: z.string().min(1).optional(),
  mimeType: z.string().optional(),
  photoUrl: z.string().url().optional(),
}).refine((d) => Boolean(d.imageBase64) !== Boolean(d.photoUrl), "send imageBase64 or photoUrl, not both");

const RemovePhotoBackgroundResponseSchema = z.object({
  /** Bytes in → bytes out (nothing saved). */
  imageBase64: z.string().optional(),
  mimeType: z.string().optional(),
  /** URL in → a NEW public object next to the original (never overwritten). */
  url: z.string().optional(),
});

const PhotoSwapSchema = z.object({ from: z.string(), to: z.string() });
const BackgroundScopeSchema = z.enum(["cover", "all"]);

const contracts = [
  {
    name: "removePhotoBackground",
    summary: "Remove one photo's background (Gemini, plain white). Bytes in → bytes out; a URL in our bucket → a new object next to it.",
    request: RemovePhotoBackgroundRequestSchema,
    response: RemovePhotoBackgroundResponseSchema,
  },
  {
    name: "removeProductBackgrounds",
    summary: "Bulk edit: replace a product's cover (or every) photo with a white-background copy, then save + push like productUpdate. Originals stay in Storage.",
    request: z.object({ productId: ProductIdSchema, which: BackgroundScopeSchema }),
    response: ProductOpResultSchema.extend({
      /** Each replaced photo, old URL → new URL, so the client can offer Undo. */
      replaced: z.array(PhotoSwapSchema),
    }),
  },
  {
    name: "productUpdate",
    summary: "Save edits to products/{id} and push them to every marketplace the product is live on (eBay, Etsy, TikTok in parallel; Mercari reported as needsClient). Photos must exist in Storage before anything is pushed.",
    request: z.object({
      productId: ProductIdSchema,
      fields: ProductFieldsPatchSchema,
    }),
    response: ProductOpResultSchema.extend({
      /** Fields whose value actually changed. */
      changed: z.array(z.string()),
    }),
  },
];

module.exports = { PhotoSwapSchema, BackgroundScopeSchema, PlatformOutcomeStateSchema, PlatformOutcomeSchema, ProductOpResultSchema, ProductFieldsPatchSchema, contracts };
