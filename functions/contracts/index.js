/**
 * contracts/index.js — the backend contract registry.
 *
 * ONE source of truth for the callable surface shared by the web app, the
 * iOS app, and the Chrome extension. Consumed three ways:
 *
 *   1. Runtime validation — each `onCall` does:
 *        const { RequestSchemas } = require("./contracts");
 *        const data = RequestSchemas.recordSale.parse(request.data);
 *
 *   2. Swift codegen — `node scripts/gen-swift-contracts.js` turns every
 *      schema here into `contracts/generated/backend-contracts.schema.json`
 *      and then `ios/.../Generated/BackendContracts.swift` via quicktype.
 *
 *   3. Human reference — BACKEND.md links each function to its schema here.
 *
 * Adding a function: add its `{ name, summary, request, response }` to the
 * relevant domain file's `contracts` array. Nothing else.
 */

const { z } = require("zod");

const shared = require("./_shared");
const sales = require("./sales");
const mercari = require("./mercari");
const listings = require("./listings");
const ebay = require("./ebay");
const etsy = require("./etsy");
const enrichment = require("./enrichment");
const settings = require("./settings");
const products = require("./products");
const crossPostRules = require("./cross_post_rules");
const weverseOrderTasks = require("./weverse_order_tasks");
const bulkDrafts = require("./bulk_drafts");
const tiktok = require("./tiktok");
const aliexpress = require("./aliexpress");
const productOps = require("./product_ops");

const domains = { sales, mercari, listings, ebay, etsy, enrichment, settings, crossPostRules, weverseOrderTasks, bulkDrafts, tiktok, aliexpress, productOps };

/** Flat list of every contract: [{ name, summary, request, response, domain }]. */
const ALL = Object.entries(domains).flatMap(([domain, mod]) =>
  (mod.contracts || []).map((c) => ({ ...c, domain }))
);

// Fail loud on a duplicate callable name across domains.
const seen = new Set();
for (const c of ALL) {
  if (seen.has(c.name)) throw new Error(`Duplicate contract name: ${c.name}`);
  seen.add(c.name);
}

const RequestSchemas = Object.fromEntries(ALL.map((c) => [c.name, c.request]));
const ResponseSchemas = Object.fromEntries(ALL.map((c) => [c.name, c.response]));

/**
 * Wrap an onCall handler with request validation + response validation
 * (response check is dev-only — set CONTRACTS_STRICT=1 to enforce).
 *
 *   exports.recordSale = onCall(validated("recordSale", async (data, request) => {
 *     ...
 *     return { saleId, created: true, cascade };
 *   }));
 */
function validated(name, handler) {
  const reqSchema = RequestSchemas[name];
  const resSchema = ResponseSchemas[name];
  if (!reqSchema) throw new Error(`No contract registered for "${name}"`);

  return async (request) => {
    const { HttpsError } = require("firebase-functions/v2/https");
    let data;
    try {
      data = reqSchema.parse(request.data ?? {});
    } catch (err) {
      throw new HttpsError("invalid-argument", `Bad ${name} payload: ${err.issues?.[0]?.message ?? err.message}`, err.issues);
    }
    const result = await handler(data, request);
    if (process.env.CONTRACTS_STRICT === "1" && resSchema) {
      const check = resSchema.safeParse(result);
      if (!check.success) {
        console.error(`[contract] ${name} response violates schema`, check.error.issues);
      }
    }
    return result;
  };
}

module.exports = {
  z,
  ...shared,
  SaleDocSchema: sales.SaleDocSchema,
  SyncSalesPlatformErrorSchema: sales.SyncSalesPlatformErrorSchema,
  EbayListingVariantGroupSchema: listings.EbayListingVariantGroupSchema,
  MercariScrapeItemSchema: mercari.MercariScrapeItemSchema,
  MercariRowLooseSchema: mercari.MercariRowLooseSchema,
  MercariBatchResultSchema: mercari.MercariBatchResultSchema,
  MercariReviewRowSchema: mercari.MercariReviewRowSchema,
  MercariPendingItemSchema: mercari.MercariPendingItemSchema,
  ListingFieldsSchema: enrichment.ListingFieldsSchema,
  OptionSchema: products.OptionSchema,
  VariantSchema: products.VariantSchema,
  ProductDocSchema: products.ProductDocSchema,
  WeverseOrderTaskDocSchema: weverseOrderTasks.WeverseOrderTaskDocSchema,
  WeverseOrderTaskWithIdSchema: weverseOrderTasks.WeverseOrderTaskWithIdSchema,
  DraftProposalSchema: bulkDrafts.DraftProposalSchema,
  PhotoCandidateSchema: bulkDrafts.PhotoCandidateSchema,
  PendingItemSchema: bulkDrafts.PendingItemSchema,
  SourceProductSchema: bulkDrafts.SourceProductSchema,
  CommitErrorSchema: bulkDrafts.CommitErrorSchema,
  ProductOpResultSchema: productOps.ProductOpResultSchema,
  PlatformOutcomeSchema: productOps.PlatformOutcomeSchema,
  PhotoSwapSchema: productOps.PhotoSwapSchema,
  BackgroundScopeSchema: productOps.BackgroundScopeSchema,
  PlatformOutcomeStateSchema: productOps.PlatformOutcomeStateSchema,
  ALL,
  RequestSchemas,
  ResponseSchemas,
  validated,
};
