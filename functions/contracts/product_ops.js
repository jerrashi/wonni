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

const contracts = [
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

module.exports = { PlatformOutcomeStateSchema, PlatformOutcomeSchema, ProductOpResultSchema, ProductFieldsPatchSchema, contracts };
