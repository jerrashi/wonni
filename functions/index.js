const admin = require("firebase-admin");
admin.initializeApp();

const { aliexpressExchangeToken } = require("./aliexpress_auth");
const { aliexpressImportProduct } = require("./aliexpress_product");
const { checkAliexpressSources } = require("./aliexpress_monitor");
const { aliexpressCreateRestockOrder, retryPurchaseOrder, resolvePurchaseOrder, cancelPurchaseOrder, onPurchaseOrderCreated, syncPurchaseOrders, markPurchaseOrderReceived, syncPurchaseOrdersScheduled } = require("./purchase_orders");
const { weverseImportProduct } = require("./weverse_product");
const { weverseBulkImportProducts } = require("./weverse_bulk_import");
const { weverseShopPreview } = require("./weverse_shop");
const { splitProductImage } = require("./split_image");
const { identifyProductsInImage } = require("./identify_products");
const { tiktokExchangeToken } = require("./tiktok_auth");
const { ebayExchangeToken } = require("./ebay_auth");
const { ebayWebhook } = require("./ebay_webhook");
const {
  ebayCreateListing,
  ebayDeleteListing,
  ebayUpdateListing,
  ebayGetListing,
  ebayGetListingDetails,
  ebaySyncListing,
  ebayPullSync,
  ebayImportPullSync,
  ebayImportListing,
  ebaySetListingFormat,
  ebaySetShippingRule,
  ebayListShippingRules,
} = require("./ebay_listing");
const { recoverEbayOfferIds } = require("./recover_ebay_offer_ids");
const { ebayRetrieveComps } = require("./ebay_comps");
const { tiktokCreateListing, tiktokUpdateListing, tiktokDeleteListing, getTiktokCategories, tiktokSuggestCategory } = require("./tiktok_listing");
const { etsyExchangeToken } = require("./etsy_auth");
const {
  etsyCreateListing, etsyUpdateListing, etsyDeleteListing, etsyCheckShopSetup,
  etsyPullSync, etsyImportPullSync,
  getEtsyCategories, suggestEtsyCategory, getEtsyShippingProfiles, getEtsyReturnPolicies,
} = require("./etsy_listing");
const { updateMercariListingStatus, ensureMercariListingDetails } = require("./mercari_listing");
const { mercariListingState } = require("./mercari_state");
const { facebookListingState } = require("./facebook_state");
const { syncTiktokOrders, syncTiktokOrdersScheduled, tiktokShippingProviders, tiktokMarkShipped, purgeTiktokBuyerData } = require("./tiktok_orders");
const { disconnectPlatform, updateSettings, generateOAuthState, updateSaleStages } = require("./user_settings");
const { onProductDeleted } = require("./product_cleanup");
const { generateProductDescription } = require("./generate_description");
const { aiAutofillListing } = require("./listing_fields");
const { enrichListing } = require("./enrichment");
const { textToListings, bulkDraftsFromText, generateListingPhoto, draftPhotoCandidates, draftPhotoCandidateDetail } = require("./bulk_text_drafts");
const { commitListingProposals } = require("./commit_listing_proposals");
const { publishStorageObject } = require("./publish_storage_object");
const {
  recordSale,
  decrementAndCascade,
  restockAndCascade,
  markSoldOutAndCascade,
  adjustQuantityAndCascade,
  pushEbayQuantityUpdate,
  updateSaleStatus,
  reassignSaleStage,
} = require("./sales");
const { recordMercariSalesBatch, reviewMercariSales, setMercariSalesDiscarded, listMercariSaleInbox, undoMercariAutoImport } = require("./mercari_sales");
const { syncSales, syncSalesScheduled, getOrderTakeHome } = require("./sale_poller");
const { markSaleShipped } = require("./sale_shipping");
const { postToWonni } = require("./wonni_listing");
const { deleteProductEverywhere } = require("./cascade_delete");
const { pushProductEdits } = require("./push_product_edits");
const { productUpdate } = require("./product_update");
const { autoLowerPrices } = require("./auto_lower");
const { removePhotoBackground, removeProductBackgrounds } = require("./remove_background");
const { startPostJob, onPostJobCreated } = require("./post_jobs");
const { watchStockSourcesScheduled } = require("./stock_watch");
const { applyCrossPostRules } = require("./cross_post");
const { recordWeverseOrderPlaced, listWeverseOrderTasks } = require("./weverse_order_tasks");
const { classifyWeverseItemTypes } = require("./weverse_shipping_estimate");

module.exports = {
  // Auth
  aliexpressExchangeToken,
  tiktokExchangeToken,
  ebayExchangeToken,
  ebayWebhook,
  etsyExchangeToken,

  // Products
  aliexpressImportProduct,
  checkAliexpressSources,
  aliexpressCreateRestockOrder,
  retryPurchaseOrder,
  resolvePurchaseOrder,
  cancelPurchaseOrder,
  onPurchaseOrderCreated,
  syncPurchaseOrders,
  markPurchaseOrderReceived,
  syncPurchaseOrdersScheduled,
  weverseImportProduct,
  weverseBulkImportProducts,
  weverseShopPreview,
  splitProductImage,
  identifyProductsInImage,
  generateProductDescription,
  aiAutofillListing,
  enrichListing,
  textToListings,
  bulkDraftsFromText,
  commitListingProposals,
  generateListingPhoto,
  draftPhotoCandidates,
  draftPhotoCandidateDetail,
  onProductDeleted,
  publishStorageObject,

  // TikTok Shop listings
  getTiktokCategories,
  tiktokCreateListing,
  tiktokSuggestCategory,
  tiktokUpdateListing,
  tiktokDeleteListing,
  getTiktokCategories,

  // eBay listings
  ebayCreateListing,
  ebayDeleteListing,
  ebayUpdateListing,
  ebayGetListing,
  ebayGetListingDetails,
  ebaySyncListing,
  ebayPullSync,
  ebayImportPullSync,
  ebayImportListing,
  recoverEbayOfferIds,
  ebayRetrieveComps,
  ebaySetListingFormat,
  ebaySetShippingRule,
  ebayListShippingRules,

  // Etsy listings
  etsyCreateListing,
  etsyUpdateListing,
  etsyDeleteListing,
  etsyCheckShopSetup,
  etsyPullSync,
  etsyImportPullSync,
  getEtsyCategories,
  suggestEtsyCategory,
  getEtsyShippingProfiles,
  getEtsyReturnPolicies,

  // Mercari listings
  updateMercariListingStatus,
  ensureMercariListingDetails,
  mercariListingState,
  facebookListingState,

  // User settings
  generateOAuthState,
  disconnectPlatform,
  updateSettings,
  updateSaleStages,

  // Orders + fulfillment
  syncTiktokOrders,
  syncTiktokOrdersScheduled,
  tiktokShippingProviders,
  tiktokMarkShipped,
  purgeTiktokBuyerData,

  // Sales + quantity cascade
  recordSale,
  decrementAndCascade,
  restockAndCascade,
  markSoldOutAndCascade,
  adjustQuantityAndCascade,
  pushEbayQuantityUpdate,
  recordMercariSalesBatch,
  reviewMercariSales,
  setMercariSalesDiscarded,
  listMercariSaleInbox,
  undoMercariAutoImport,
  syncSales,
  syncSalesScheduled,
  getOrderTakeHome,
  markSaleShipped,
  updateSaleStatus,
  reassignSaleStage,
  postToWonni,
  deleteProductEverywhere,
  pushProductEdits,
  productUpdate,
  autoLowerPrices,
  removePhotoBackground,
  removeProductBackgrounds,
  startPostJob,
  onPostJobCreated,

  // Stock watcher
  watchStockSourcesScheduled,

  // Cross-post rules engine
  applyCrossPostRules,

  // Weverse re-order tasks (fulfill a resale sale by re-buying on Weverse)
  recordWeverseOrderPlaced,
  listWeverseOrderTasks,

  // Weverse shipping estimate (per-user, per-item-type lookup table)
  classifyWeverseItemTypes,
};
