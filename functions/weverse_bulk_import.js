const { onCall, HttpsError } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");

const { downloadBuffer, savePublicBuffer } = require("./product_media");
const { fetchWeverseSale, validateSaleForImport, mapSaleToProduct, parseWeverseUrl } = require("./weverse_product");
const { geminiApiKey } = require("./gemini_identify");
const { buildNewProductDoc, extractSourceImages } = require("./product_schema");
const { mergeShippingEstimate, getStoredEstimate } = require("./weverse_shipping_estimate");
const { findPossibleDuplicates } = require("./weverse_duplicate_detection");
const { maybeApplyCrossPostRulesAfterImport } = require("./cross_post");
const { newProductRef, madeOnFields } = require("./client_product_id");

const BATCH_SIZE_LIMIT = 25;
const CONCURRENCY_CHUNK_SIZE = 4;

function chunkArray(array, size) {
  const chunks = [];
  for (let i = 0; i < array.length; i += size) {
    chunks.push(array.slice(i, i + size));
  }
  return chunks;
}

// Bulk import a list of Weverse items (up to 25 per request).
// Expects: { items: [{ productUrl, saleId, title, orderSheetNumber?, shippingCost?, productId? }] }
// productId: an iOS UUID to create the doc under (a phone import; client_product_id.js).
// Returns importedSaleIds alongside productIds so a client can tell which item landed
// where (existing = this user already imported that sale; nothing is created).
// orderSheetNumber (present when importing from Order History) is the
// user-facing order number, kept for accounting reconciliation. shippingCost
// (present when the client already ran a per-item shipping estimate, e.g.
// the extension's cart/checkout probe) is stored as sourceShippingCost.
exports.weverseBulkImportProducts = onCall(
  // Bumped from 120s: each item now also does a best-effort Gemini call
  // (capped at 15s) on top of the existing scrape/image work.
  { timeoutSeconds: 300, memory: "1GiB", secrets: [geminiApiKey] },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Must be signed in.");

    const rawItems = request.data?.items;
    if (!Array.isArray(rawItems) || rawItems.length === 0) {
      throw new HttpsError("invalid-argument", "Missing items array.");
    }
    if (rawItems.length > BATCH_SIZE_LIMIT) {
      throw new HttpsError("invalid-argument", `Batch size exceeds limit of ${BATCH_SIZE_LIMIT}.`);
    }

    const db = admin.firestore();
    const storage = admin.storage().bucket();

    // Collect existing drafts for this user to avoid duplicates
    const existingSnap = await db
      .collection("products")
      .where("userId", "==", uid)
      .where("source", "==", "weverse")
      .get();

    const existingSaleIds = new Set(
      existingSnap.docs.map((doc) => doc.data().weverseSaleId).filter(Boolean)
    );
    // saleId -> the product that already has it, so a client can open that product
    // instead of being told only "already imported" (iOS downloads it as a draft when
    // it isn't on the phone — e.g. a retry after a dropped connection, 2026-11-25).
    const existingDocBySale = new Map(
      existingSnap.docs.filter((doc) => doc.data().weverseSaleId).map((doc) => [doc.data().weverseSaleId, doc.id])
    );

    // Fuzzy repost/duplicate check (second layer, on top of the exact
    // saleId check above): fetched ONCE up front, same as existingSaleIds,
    // and reused across the whole batch instead of querying per item. Items
    // successfully imported within this same batch are appended as they
    // land, so later items in the batch can also be flagged against
    // earlier ones. Purely informational — never blocks the import, never
    // auto-merges. See weverse_duplicate_detection.js.
    const existingWeverseProducts = existingSnap.docs.map((doc) => ({
      id: doc.id,
      title: doc.data().title,
      artistName: doc.data().artistName,
      weverseSaleId: doc.data().weverseSaleId,
    }));

    const importedProductIds = [];
    const importedSaleIds = [];
    const existingProductIds = [];
    const existingDocIds = [];
    const errors = [];

    // Resolve per-item-type shipping cost UP FRONT, before any concurrent
    // item processing starts — see weverse_shipping_estimate.js for the
    // (userId, platform, itemType) lookup-table design. Doing this in one
    // sequential pass (rather than per-item inside the concurrency chunks
    // below) avoids a race where an item of a type gets processed in an
    // earlier chunk than the batch's one probed item of that same type,
    // which would otherwise read the stale pre-merge value.
    //
    // Client contract: at most one item per distinct itemType in a batch
    // carries a numeric `shippingCost` (the one the client actually probed,
    // after any out-of-stock retry — see WeverseShopImportModal.jsx); that
    // value is merged (max) into the stored estimate for its type. Every
    // item sharing that itemType — probed or not — gets the resulting
    // resolved value. An item with no `itemType` at all (extension not
    // installed / classification skipped) falls back to the old per-item
    // `shippingCost`-or-null behavior.
    const resolvedTypeShippingCost = {};
    const probedByType = new Map();
    for (const item of rawItems) {
      if (item.itemType && typeof item.shippingCost === "number" && !probedByType.has(item.itemType)) {
        probedByType.set(item.itemType, item.shippingCost);
      }
    }
    for (const [itemType, newCost] of probedByType) {
      resolvedTypeShippingCost[itemType] = await mergeShippingEstimate(db, uid, "weverse", itemType, newCost);
    }
    const typesNeedingLookup = new Set(
      rawItems.map((it) => it.itemType).filter((t) => t && !(t in resolvedTypeShippingCost))
    );
    for (const itemType of typesNeedingLookup) {
      resolvedTypeShippingCost[itemType] = await getStoredEstimate(db, uid, "weverse", itemType);
    }

    // Process items in concurrency chunks of 4 to prevent server spikes
    const itemChunks = chunkArray(rawItems, CONCURRENCY_CHUNK_SIZE);

    for (const chunk of itemChunks) {
      await Promise.all(
        chunk.map(async (item) => {
          let saleId;
          try {
            const parsed = parseWeverseUrl(item.productUrl ?? "");
            saleId = parsed?.saleId ?? item.saleId;
            if (!saleId || !parsed) {
              errors.push({ title: item.title ?? item.productUrl, error: "Invalid Weverse URL." });
              return;
            }

            if (existingSaleIds.has(saleId)) {
              existingProductIds.push(saleId);
              if (existingDocBySale.has(saleId)) existingDocIds.push(existingDocBySale.get(saleId));
              return;
            }
            // Claim the saleId synchronously (before any await) so a duplicate
            // saleId in the same concurrency chunk can't both pass this check.
            existingSaleIds.add(saleId);

            const sale = await fetchWeverseSale(parsed.url, saleId);
            const verdict = validateSaleForImport(sale);
            if (!verdict.ok) {
              errors.push({ title: sale.name ?? item.title, error: verdict.reason ?? "Cannot be imported." });
              return;
            }

            const product = mapSaleToProduct(sale, parsed.url);

            // Re-host images in Firebase Storage
            const storedImages = [];
            const storedImageAssets = [];
            for (let i = 0; i < product.imageAssets.length; i++) {
              try {
                const sourceAsset = product.imageAssets[i];
                const buffer = await downloadBuffer(sourceAsset.url);
                const ext = sourceAsset.url.endsWith(".png") ? "png" : "jpg";
                const path = `dropship/${uid}/weverse-${saleId}/${i}.${ext}`;
                const file = storage.file(path);
                const storedUrl = await savePublicBuffer(
                  storage.name,
                  file,
                  buffer,
                  ext === "png" ? "image/png" : "image/jpeg"
                );
                storedImages.push(storedUrl);
                storedImageAssets.push({ ...sourceAsset, url: storedUrl, sourceUrl: sourceAsset.url });
              } catch {
                // Skip failed image downloads
              }
            }

            const finalImages = storedImages.length ? storedImages : product.images;
            const sourceImages = extractSourceImages(storedImageAssets, product.images);

            // AI enrichment is opt-in now (see "AI autofill" / post-time gap-fill).

            const possibleDuplicates = findPossibleDuplicates(
              { title: product.title, artistName: product.artistName, weverseSaleId: saleId },
              existingWeverseProducts
            );

            // iOS passes each item's own UUID (client_product_id.js).
            const { ref: docRef, madeOn } = await newProductRef(db, item.productId, uid);
            const newProduct = buildNewProductDoc({
              userId: uid,
              source: "weverse",
              sourceId: saleId,
              sourceUrl: parsed.url,
              title: product.title,
              description: product.description,
              sourcePrice: product.price,
              sourceShippingCost: item.itemType
                ? (resolvedTypeShippingCost[item.itemType] ?? null)
                : (typeof item.shippingCost === "number" ? item.shippingCost : null),
              weverseItemType: item.itemType ?? null,
              sourceImages,
              images: finalImages,
              imageAssets: storedImageAssets.length ? storedImageAssets : product.imageAssets,
              options: product.options,
              variants: product.variants,
              weverseSaleId: saleId,
              weverseArtistId: parsed.artistId,
              weverseInfoTable: product.infoTable,
              artistName: product.artistName,
              saleStatus: product.saleStatus,
              preOrder: product.preOrder,
              importedAt: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            // buildNewProductDoc only emits its own explicit field
            // allowlist, so the fuzzy-duplicate hint is attached after.
            if (possibleDuplicates.length > 0) {
              newProduct.possibleDuplicateOf = possibleDuplicates.map((m) => m.productId);
            }

            await docRef.set({ ...newProduct, ...madeOnFields(madeOn) });

            // Rule-based cross-posting: automatic, best-effort, never blocks
            // the import — and only runs at all when this user has
            // configured at least one crossPostRules doc. See cross_post.js.
            await maybeApplyCrossPostRulesAfterImport(db, uid, docRef.id);

            importedProductIds.push(docRef.id);
            importedSaleIds.push(saleId);
            existingWeverseProducts.push({
              id: docRef.id,
              title: product.title,
              artistName: product.artistName,
              weverseSaleId: saleId,
            });
          } catch (err) {
            // Release the claim so this saleId isn't misreported as "existing"
            // when it never actually got created.
            existingSaleIds.delete(saleId);
            errors.push({ title: item.title ?? item.saleId, error: err.message ?? "Import failed." });
          }
        })
      );
    }

    return {
      importedCount: importedProductIds.length,
      existingCount: existingProductIds.length,
      productIds: importedProductIds,
      importedSaleIds,
      existingSaleIds: existingProductIds,
      existingProductIds: existingDocIds,
      errors,
    };
  }
);
