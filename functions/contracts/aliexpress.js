/**
 * contracts/aliexpress.js — AliExpress restock orders (functions/purchase_orders.js).
 * AliExpress always ships to the seller and orders are never paid by Wonni. "received"
 * adds the units to stock, or holds them for the sale they were ordered for.
 */

const { z } = require("zod");
const { ProductIdSchema } = require("./_shared");

const RestockAddressSchema = z.object({
  fullName: z.string().min(1),
  phone: z.string().min(1),
  line1: z.string().min(1),
  line2: z.string().nullish(),
  city: z.string().min(1),
  state: z.string().min(1),
  zip: z.string().min(1),
  country: z.string().default("US"),
});

const PurchaseOrderStatusSchema = z.enum(["queued", "placing", "review", "failed", "unknown", "placed", "paid", "shipped", "delivered", "received", "cancelled"]);

module.exports = {
  contracts: [
    {
      name: "aliexpressCreateRestockOrder",
      summary: "Place an (unpaid) AliExpress order for more stock, shipped to the seller's address.",
      request: z.object({
        productId: ProductIdSchema,
        /** Required when the product has variants: which one to reorder. */
        variantSku: z.string().nullish(),
        quantity: z.number().int().min(1).max(100),
        address: RestockAddressSchema,
        /** One id per tap: sending the same request again returns the same order. */
        requestId: z.string().min(8).max(80).nullish(),
      }),
      response: z.object({ purchaseOrderId: z.string(), aeOrderIds: z.array(z.string()), status: PurchaseOrderStatusSchema }),
    },
    {
      name: "syncPurchaseOrders",
      summary: "Refresh status + tracking of open restock orders from AliExpress.",
      request: z.object({}).passthrough(),
      response: z.object({ updated: z.number().int(), failed: z.number().int() }),
    },
    {
      name: "markPurchaseOrderReceived",
      summary: "Add a restock order's units to stock (once) and push the new stock to every live platform.",
      request: z.object({
        purchaseOrderId: z.string().min(1),
        /** How many arrived; defaults to the ordered quantity. */
        quantity: z.number().int().min(0).max(100).nullish(),
      }),
      response: z.object({ success: z.literal(true), added: z.number().int(), newQuantity: z.number().nullable(),
        /** Set when the units belong to a sale instead of stock. */
        forSaleId: z.string().nullable() }),
    },
    {
      name: "retryPurchaseOrder",
      summary: "Place an AliExpress order that is waiting for the seller (review) or was refused (failed). Unpaid.",
      request: z.object({ purchaseOrderId: z.string().min(1) }),
      response: z.object({ purchaseOrderId: z.string(), aeOrderIds: z.array(z.string()), status: PurchaseOrderStatusSchema }),
    },
    {
      name: "resolvePurchaseOrder",
      summary: "Settle an order AliExpress never confirmed: its order number(s), or none if it isn't there.",
      request: z.object({ purchaseOrderId: z.string().min(1), aeOrderIds: z.array(z.string()).max(20).default([]) }),
      response: z.object({ purchaseOrderId: z.string(), aeOrderIds: z.array(z.string()), status: PurchaseOrderStatusSchema }),
    },
    {
      name: "cancelPurchaseOrder",
      summary: "Cancel an order not placed yet; for a placed one, say what to do on AliExpress (manual = true).",
      request: z.object({ purchaseOrderId: z.string().min(1) }),
      response: z.object({ status: PurchaseOrderStatusSchema, manual: z.boolean(), message: z.string() }),
    },
  ],
};
