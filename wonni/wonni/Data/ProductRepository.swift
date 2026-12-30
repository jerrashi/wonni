//
//  ProductRepository.swift
//  wonni
//

import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseFunctions

/// One flagged row for the per-variant Mercari action queue — `products/{productId}
/// .variants[variantId]` carrying a `pendingMercariDeactivation`/`pendingMercariRelist`
/// flag the on-device headless flow (`CrossPostWebView`'s `MercariProfileSyncSheet`) needs
/// to act on. See `ProductRepository.fetchPendingMercariVariantActions`.
struct PendingMercariVariantAction: Identifiable {
    enum Kind { case deactivate, relist }

    var id: String { "\(productId)#\(variantId)" }
    let productId: String
    let variantId: String
    let kind: Kind
    /// The SPECIFIC Mercari listing this variant maps to — never the product-level
    /// `mercariUrl`/listing id, since Mercari is one-item-one-size.
    let mercariId: String
    let productTitle: String
    /// e.g. "Size: L, Color: Red" — the variant's `optionValues`, joined for display.
    let variantLabel: String
    let price: Double?
    let photoURL: String?
}

/// Explicit-nil mutators for `Variant`'s two pending-Mercari flags and its Mercari
/// cross-post fields. The generated `Variant.with(...)` mutator (`Generated/
/// BackendContracts.swift`) can't express "clear this field to nil": its
/// `pendingMercariDeactivation`/`pendingMercariRelist`/etc. parameters are `Bool??`/
/// `String??`, where passing `nil` (the default) means "leave unchanged", not "set to
/// nil" — there's no way to pass the "present-but-.none" case through a default
/// argument. These go through `Variant`'s full memberwise init instead, so intent is
/// unambiguous. See `CrossPostWebView`'s `MercariAutoDeactivateSheet`/
/// `MercariAutoPosterView` variant-relist path for where these are used.
extension Variant {
    func clearingPendingMercariDeactivation() -> Variant {
        Variant(active: active, crossPostListingIds: crossPostListingIds, crossPostStatus: crossPostStatus,
                id: id, mercariUrl: mercariUrl, optionValues: optionValues,
                pendingMercariDeactivation: nil, pendingMercariRelist: pendingMercariRelist,
                price: price, quantity: quantity, sku: sku, sourcePrice: sourcePrice, sourceVariantId: sourceVariantId)
    }

    func clearingPendingMercariRelist() -> Variant {
        Variant(active: active, crossPostListingIds: crossPostListingIds, crossPostStatus: crossPostStatus,
                id: id, mercariUrl: mercariUrl, optionValues: optionValues,
                pendingMercariDeactivation: pendingMercariDeactivation, pendingMercariRelist: nil,
                price: price, quantity: quantity, sku: sku, sourcePrice: sourcePrice, sourceVariantId: sourceVariantId)
    }

    /// Records a captured Mercari listing id + cross-post status for this variant
    /// (a successful re-list), and clears `pendingMercariRelist` in the same write.
    func withMercariListing(id mercariId: String, status: String) -> Variant {
        Variant(
            active: active,
            crossPostListingIds: VariantCrossPostListingIds(
                ebay: crossPostListingIds.ebay, etsy: crossPostListingIds.etsy,
                mercari: mercariId, tiktok: crossPostListingIds.tiktok
            ),
            crossPostStatus: VariantCrossPostStatus(
                ebay: crossPostStatus.ebay, etsy: crossPostStatus.etsy,
                mercari: status, tiktok: crossPostStatus.tiktok
            ),
            id: id, mercariUrl: mercariUrl, optionValues: optionValues,
            pendingMercariDeactivation: pendingMercariDeactivation, pendingMercariRelist: nil,
            price: price, quantity: quantity, sku: sku, sourcePrice: sourcePrice, sourceVariantId: sourceVariantId
        )
    }

    /// Updates just `crossPostStatus.mercari` (e.g. "pending" while a re-list submit is
    /// in flight), leaving everything else — including both pending flags — untouched.
    func withMercariStatus(_ status: String) -> Variant {
        Variant(
            active: active,
            crossPostListingIds: crossPostListingIds,
            crossPostStatus: VariantCrossPostStatus(
                ebay: crossPostStatus.ebay, etsy: crossPostStatus.etsy,
                mercari: status, tiktok: crossPostStatus.tiktok
            ),
            id: id, mercariUrl: mercariUrl, optionValues: optionValues,
            pendingMercariDeactivation: pendingMercariDeactivation, pendingMercariRelist: pendingMercariRelist,
            price: price, quantity: quantity, sku: sku, sourcePrice: sourcePrice, sourceVariantId: sourceVariantId
        )
    }
}

/// The shared `products/{id}` collection wonni_dropship (web) already owns and iOS now
/// also writes into — the single "Product" record described in the cross-platform draft
/// continuity plan: an unpublished-or-ready working item, distinct from `listings`
/// (ListingRepository's collection), which is only ever a real, published, for-sale
/// posting. A product only ever becomes a `listings` doc via the explicit "Post to
/// Wonni" action (`postToWonni` Cloud Function), never automatically here.
///
/// Unlike `ListingRepository`, every write here is a `merge: true` set — a product may
/// not have a Firestore doc yet (a brand-new iOS draft) or may already (something
/// continued from web), and the caller shouldn't need to know which.
class ProductRepository: ObservableObject {
    static let shared = ProductRepository()

    private let db = Firestore.firestore()
    private let productsCollection = "products"

    /// Creates or updates `products/{productId}` with `data`, merging rather than
    /// overwriting — safe to call repeatedly as a draft is edited, regardless of
    /// whether the doc already exists.
    func syncProduct(productId: String, data: [String: Any]) async throws {
        var data = data
        // A photo write must keep the three photo fields in step, like web's saveMedia.
        // Every reader (web, eBay/Etsy/TikTok pushes) prefers listingImages, then
        // imageAssets, over images — so an iOS edit that wrote only `images` left a
        // web/Weverse-imported product posting its OLD photos (eBay showed broken
        // images once the replaced files were deleted, 2026-11-30).
        if let images = data["images"] as? [String], data["imageAssets"] == nil {
            let existing = (try? await fetchProduct(productId: productId))?["imageAssets"] as? [Any] ?? []
            data.merge(Self.photoFields(images: images, existingAssets: existing)) { _, new in new }
        }
        try await db.collection(productsCollection).document(productId)
            .setData(data, merge: true)
    }

    /// `imageAssets` + `listingImages` for a new `images` list. A photo that stays keeps
    /// its asset (id, kind, size, sourceUrl, variantTags); a new one gets web's
    /// `buildImagePayload` shape. Pure, so it is unit-tested.
    static func photoFields(images: [String], existingAssets: [Any]) -> [String: Any] {
        var unused = existingAssets.compactMap { $0 as? [String: Any] }
        let assets: [[String: Any]] = images.enumerated().map { index, url in
            if let i = unused.firstIndex(where: { ($0["url"] as? String) == url }) {
                return unused.remove(at: i)
            }
            return [
                "id": "\(url)-\(index)", "url": url, "sourceUrl": url,
                "width": NSNull(), "height": NSNull(), "kind": "catalog", "variantTags": [Any]()
            ]
        }
        return ["imageAssets": assets, "listingImages": images]
    }

    /// Raw-dictionary fetch — `products` docs carry wonni_dropship's own schema, and no
    /// single Swift `Codable` model exists for the WHOLE doc yet (title, pricing, images,
    /// source-specific fields, etc. are all still loose dict access — see
    /// `fetchProductVariants` below for the one part of the doc that IS typed).
    /// Hard-deletes products/{id}. Only for drafts: a live listing must go through the
    /// platform deletes first (web `deleteProductEverywhere`).
    func deleteProduct(productId: String) async throws {
        try await db.collection(productsCollection).document(productId).delete()
    }

    func fetchProduct(productId: String) async throws -> [String: Any]? {
        let snap = try await db.collection(productsCollection).document(productId).getDocument()
        return snap.data()
    }

    /// Typed read of just the variant-related subset of `products/{id}` — `options`,
    /// `variants`, `hasVariants`, `quantityVariesByVariant` — decoded into the
    /// generated `ProductDoc` / `Variant` / `Option` structs (`Generated/BackendContracts.swift`,
    /// sourced from `functions/contracts/products.js`). Everything else on the doc still
    /// goes through `fetchProduct`'s raw dict; see that method's doc comment.
    ///
    /// Returns `nil` if the doc doesn't exist. A doc that exists but predates variants
    /// (no `options`/`variants` keys at all) decodes fine — every field on `ProductDoc`
    /// is optional/defaulted in the JSON Schema this was generated from.
    func fetchProductVariants(productId: String) async throws -> ProductDoc? {
        let snap = try await db.collection(productsCollection).document(productId).getDocument()
        guard snap.exists else { return nil }
        return try snap.data(as: ProductDoc.self)
    }

    /// Typed read of `products/{id}.imageAssets[]` — the per-photo array
    /// `variantTags` live on (see `VariantEditing.swift`'s `ProductImageAsset`/
    /// `variantPhotos` for the matching rules). Not part of the generated
    /// `ProductDoc` contract (only the variant subset is covered there — see
    /// `functions/contracts/products.js`'s file header), so this decodes the
    /// field straight out of the raw dict `fetchProduct` already returns
    /// rather than adding a second network round-trip.
    func fetchProductImageAssets(productId: String) async throws -> [ProductImageAsset] {
        guard let data = try await fetchProduct(productId: productId) else { return [] }
        guard let raw = data["imageAssets"] as? [[String: Any]] else { return [] }
        let jsonData = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode([ProductImageAsset].self, from: jsonData)
    }

    /// Merge-writes the WHOLE `imageAssets` array — same whole-array-replace
    /// rule as `syncVariants` (see that method's doc comment): never patch a
    /// single element by dotted path.
    /// `ProductImageAsset` only carries id/url/tags, so each photo's other fields (width,
    /// height, kind, sourceUrl) are copied from the stored asset — this used to drop them.
    func syncProductImageAssets(productId: String, imageAssets: [ProductImageAsset]) async throws {
        let jsonData = try JSONEncoder().encode(imageAssets)
        let typed = try JSONSerialization.jsonObject(with: jsonData) as? [[String: Any]] ?? []
        let stored = ((try await fetchProduct(productId: productId))?["imageAssets"] as? [Any] ?? [])
            .compactMap { $0 as? [String: Any] }
        let array = typed.map { asset -> [String: Any] in
            guard let id = asset["id"] as? String,
                  let old = stored.first(where: { $0["id"] as? String == id }) else { return asset }
            return old.merging(asset) { _, new in new }
        }
        try await syncProduct(productId: productId, data: ["imageAssets": array])
    }

    /// "Desktop Drafts" — dropship (web-originated) products still in progress
    /// (`isDraft != false`), for the iOS side of the "start on one client, finish on
    /// the other" flow. Filters out `source == "ios"` client-side rather than adding a
    /// `!=` Firestore filter — this reuses the exact same `userId`+`isDraft` composite
    /// index dropship's own web dashboard already needs (see wonni's
    /// firestore.indexes.json), instead of requiring a second one just for this query.
    func fetchDesktopDrafts(userId: String) async throws -> [(id: String, data: [String: Any])] {
        let snap = try await db.collection(productsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("isDraft", isEqualTo: true)
            .getDocuments()
        return snap.documents
            // Made on the web = not an iOS UUID id (DraftOrigin, PCDrafts.swift). The id,
            // not `source`, because the old iOS sync overwrote `source` on edited PC drafts.
            .filter { DraftOrigin.isMadeOnPC(productId: $0.documentID) }
            .map { (id: $0.documentID, data: $0.data()) }
    }

    /// Merge-writes the WHOLE `options`/`variants` arrays onto `products/{productId}`,
    /// plus the `hasVariants`/`quantityVariesByVariant` flags. This is the ONLY entry
    /// point for touching variant data — never write a dotted path like
    /// `"variants.2.price"`: Firestore coerces a dotted numeric segment into a map key,
    /// which silently turns the whole `variants` array into a `{"0": …, "1": …, "2": …}`
    /// map and corrupts every other reader of the doc (web, the eBay/Mercari cross-post
    /// functions). See `functions/ebay_listing.js` / `functions/sales.js` for the
    /// server-side comments explaining the same rule, enforced there by always
    /// read-modify-writing the full array.
    ///
    /// No UI calls this yet — iOS has no variant-editing surface (that's a later
    /// phase). This is data-layer plumbing for that phase, and for anything server-side
    /// that needs iOS to push a full variant set (e.g. importing a multi-variant
    /// Weverse/AliExpress source).
    func syncVariants(
        productId: String,
        options: [Option],
        variants: [Variant],
        hasVariants: Bool,
        quantityVariesByVariant: Bool
    ) async throws {
        let encoder = Firestore.Encoder()
        // Each variant is merged onto the stored one with the same id: only the contract
        // fields are replaced, so per-variant fields the contract doesn't know (ebayOfferId,
        // ebayVariantSku, etsyGroupKey, tiktokSkuId, …) survive a structural edit. Before
        // 2026-12-02 the typed array replaced every variant and dropped them.
        let ref = db.collection(productsCollection).document(productId)
        let stored = (try? await ref.getDocument().data()?["variants"] as? [[String: Any]]) ?? []
        var byId: [String: [String: Any]] = [:]
        for raw in stored { if let id = raw["id"] as? String, byId[id] == nil { byId[id] = raw } }
        let merged = try variants.map { variant in
            Self.mergingVariant(stored: byId[variant.id], encoded: try encoder.encode(variant))
        }
        let data: [String: Any] = [
            "options": try options.map { try encoder.encode($0) },
            "variants": merged,
            "hasVariants": hasVariants,
            "quantityVariesByVariant": quantityVariesByVariant,
            "updatedAt": Timestamp(date: Date()),
        ]
        try await ref.setData(data, merge: true)
    }

    /// `stored` with the contract fields from `encoded` (a `Variant` through
    /// Firestore.Encoder, which leaves nil optionals out — so a cleared price is removed).
    /// Per-platform maps merge. A variant with nothing stored is `encoded` as is. Pure.
    static func mergingVariant(stored: [String: Any]?, encoded: [String: Any]) -> [String: Any] {
        guard var out = stored else { return encoded }
        for key in variantContractKeys {
            guard let value = encoded[key] else { out.removeValue(forKey: key); continue }
            if key == "crossPostStatus" || key == "crossPostListingIds", let map = value as? [String: Any] {
                out[key] = (out[key] as? [String: Any] ?? [:]).merging(map) { _, fresh in fresh }
            } else {
                out[key] = value
            }
        }
        return out
    }

    /// Manage variations › select photos › Delete: takes them off the listing. Saved through
    /// productUpdate, which also updates the app's listings/{id} photos and pushes the
    /// change to live marketplaces. Returns the urls removed.
    func deleteVariationPhotos(productId: String, ids: Set<String>) async throws -> [String] {
        var removed: [String] = []
        try await saveProductFields(productId: productId) { product in
            let result = VariationsEditor(product: product).deletingPhotos(ids: ids)
            removed = result.urls
            return result.patch
        }
        return removed
    }

    /// Read products/{id}, build a patch from it, save the patch through productUpdate (the
    /// server mirrors it onto listings/{id} and pushes it). Returns false when the doc is
    /// missing or the change returned nil.
    @discardableResult
    func saveProductFields(productId: String, _ change: ([String: Any]) -> [String: Any]?) async throws -> Bool {
        guard let product = try await db.collection(productsCollection).document(productId).getDocument().data(),
              let patch = change(product) else { return false }
        if patch.isEmpty { return true }
        _ = try await ProductOps.update(productId: productId, fields: patch)
        return true
    }

    /// Read-modify-write helper for touching ONE variant: fetches the product, applies
    /// `transform` to the variant matching `variantId`, and persists the WHOLE
    /// `options`/`variants` arrays back through `syncVariants` — never a dotted path
    /// like `"variants.2.pendingMercariDeactivation"` (see `syncVariants`'s doc
    /// comment). No-ops if the product or the variant doesn't exist.
    ///
    /// This is the entry point the per-variant Mercari deactivate/relist flow
    /// (`CrossPostWebView`'s `MercariAutoDeactivateSheet`/`MercariAutoPosterView`) uses
    /// to clear a `pendingMercariDeactivation`/`pendingMercariRelist` flag or record a
    /// fresh `crossPostListingIds.mercari` after a successful re-list.
    func updateVariant(productId: String, variantId: String, transform: (Variant) -> Variant) async throws {
        // Raw read-modify-write of the ONE variant (2026-11-29). It used to decode the
        // product as ProductDoc and write every variant back through the 13-field
        // `Variant` contract, which dropped every other per-variant field on the doc
        // (ebayOfferId / ebayVariantSku: eBay offer reuse, sourceStock, …), and a
        // web-imported variant missing a required field failed the decode, so the
        // write silently did nothing. Now only the contract fields `transform` changed
        // are written; everything else on every variant stays as stored.
        let ref = db.collection(productsCollection).document(productId)
        let snap = try await ref.getDocument()
        guard var variants = snap.data()?["variants"] as? [[String: Any]],
              let idx = variants.firstIndex(where: { $0["id"] as? String == variantId }) else { return }
        guard let merged = try Self.applyingVariantTransform(to: variants[idx], transform) else { return }
        variants[idx] = merged
        try await ref.setData(["variants": variants, "updatedAt": Timestamp(date: Date())], merge: true)
    }

    /// The `Variant` contract's keys — the only ones `applyingVariantTransform` writes.
    static let variantContractKeys = [
        "active", "crossPostListingIds", "crossPostStatus", "id", "mercariUrl", "optionValues",
        "pendingMercariDeactivation", "pendingMercariRelist", "price", "quantity", "sku",
        "sourcePrice", "sourceVariantId"
    ]

    /// `raw` with `transform`'s changes applied, or nil when nothing changed. Missing
    /// required contract fields are filled only for decoding, never written unless the
    /// transform changed them. Pure, so it is unit-tested (ProductRepositoryVariantTests).
    static func applyingVariantTransform(to raw: [String: Any], _ transform: (Variant) -> Variant) throws -> [String: Any]? {
        var filled = raw.filter { variantContractKeys.contains($0.key) }
        if filled["active"] == nil { filled["active"] = true }
        if filled["crossPostListingIds"] == nil { filled["crossPostListingIds"] = [String: Any]() }
        if filled["crossPostStatus"] == nil { filled["crossPostStatus"] = [String: Any]() }
        if filled["optionValues"] == nil { filled["optionValues"] = [String: String]() }
        if filled["quantity"] == nil { filled["quantity"] = 0 }
        let data = try JSONSerialization.data(withJSONObject: filled)
        let before = try JSONDecoder().decode(Variant.self, from: data)
        let after = transform(before)
        guard after != before else { return nil }
        let beforeDict = try Self.jsonDict(before), afterDict = try Self.jsonDict(after)
        var out = raw
        for key in variantContractKeys {
            let old = beforeDict[key], new = afterDict[key]
            if let new, let old, NSDictionary(dictionary: [key: new]).isEqual(to: [key: old]) { continue }
            if old == nil && new == nil { continue }
            if let newMap = new as? [String: Any], key == "crossPostStatus" || key == "crossPostListingIds" {
                // Per-platform maps merge, so a platform outside the contract survives.
                out[key] = (raw[key] as? [String: Any] ?? [:]).merging(newMap) { _, fresh in fresh }
                continue
            }
            out[key] = new // nil removes it (a flag the transform cleared)
        }
        return out
    }

    private static func jsonDict(_ variant: Variant) throws -> [String: Any] {
        let data = try JSONEncoder().encode(variant)
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    // MARK: Edits → API platforms

    /// The fields a draft's Edit screen changes, as `productUpdate` takes them (One Edit
    /// screen step 2, 2026-12-10: drafts and live listings are the same products/{id}
    /// doc and save through the same call). A cleared field is sent as null so it clears
    /// on the doc too (the full `syncProductData` write leaves nil keys out).
    /// Not here on purpose: photos (they upload and sync on their own path, and an
    /// unfinished upload would come back as a "photos missing" warning), `isDraft`
    /// (server-owned: only publishing changes it), the AI-suggestion fields and the
    /// origin tags (`source`, `madeOn`, `importedAt`), which an edit never changes.
    /// Pure, so it is unit-tested (ListingEditFieldsTests).
    static func draftEditPatch(from item: Item) -> [String: Any] {
        func orNull(_ value: Any?) -> Any { value ?? NSNull() }
        var data: [String: Any] = [:]
        // The contract takes a title as a string only; a draft with none yet keeps the doc's.
        if let title = item.userEditedTitle ?? item.aiSuggestedTitle { data["title"] = title }
        data["description"] = orNull(item.userEditedDescription ?? item.aiSuggestedDescription)
        // listingPrice must be > 0 when set; 0 / blank both mean "no price yet".
        let price = item.userEditedPrice ?? item.aiSuggestedPrice
        data["listingPrice"] = orNull(price.flatMap { $0 > 0 ? $0 : nil })
        data["sourcePrice"] = orNull(item.sourcePrice)
        data["autoLower"] = orNull(item.autoLower?.dictionary)
        data["quantity"] = item.quantity ?? 1
        data["condition"] = orNull(item.condition.map { raw in
            ItemCondition(rawValue: raw).map(webCondition(for:)) ?? raw
        })
        data["brand"] = orNull(item.aiSuggestedBrand)
        data["category"] = orNull(item.aiSuggestedCategory)
        data["tags"] = item.tags
        data["suggestedTags"] = item.suggestedTags
        data["personalNote"] = orNull(item.personalNote)
        data["weightLbs"] = orNull(item.weightLbs)
        data["lengthIn"] = orNull(item.lengthIn)
        data["widthIn"] = orNull(item.widthIn)
        data["heightIn"] = orNull(item.heightIn)
        data["buyerPaysShipping"] = item.buyerPaysShipping
        data["handlingFee"] = item.handlingFee
        data["estimatedShippingDays"] = item.estimatedShippingDays
        data["handlingTimeDays"] = orNull(item.handlingTimeDays)
        data["facebookOfferShipping"] = orNull(item.facebookOfferShipping)
        data["facebookHideFromFriends"] = orNull(item.facebookHideFromFriends)
        return data
    }

    /// Edit Listing's Save, as `productUpdate` takes it (One Edit screen step 3,
    /// 2026-12-10). The app no longer writes listings/{id} here: the server saves
    /// products/{id}, updates listings/{id} from it, then pushes to every live marketplace.
    /// Cleared fields go as null. `sendPaid`: only when Paid changed, since the form
    /// loads it from products/{id} after opening. `original`: the form as opened; a price
    /// that wasn't edited is left out, so a drop made while Edit was open isn't undone, and
    /// auto-lower is sent only when it changed. Pure; unit-tested (ListingEditFieldsTests).
    static func listingEditPatch(from fields: DraftEditFields, original: DraftEditFields? = nil, photoPaths: [String], sendPaid: Bool,
                                 publicURL: (String) -> String) -> [String: Any] {
        func orNull(_ value: Any?) -> Any { value ?? NSNull() }
        var data: [String: Any] = [:]
        let title = fields.title.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty { data["title"] = title }
        data["description"] = fields.description.trimmingCharacters(in: .whitespaces)
        if fields.priceText != original?.priceText {
            data["listingPrice"] = orNull(fields.price.flatMap { $0 > 0 ? $0 : nil })
        }
        if let original, fields.autoLower != original.autoLower {
            data["autoLower"] = orNull(fields.autoLower?.schedule?.dictionary)
        }
        if sendPaid { data["sourcePrice"] = orNull(fields.paid) }
        data["quantity"] = fields.quantity
        if let condition = fields.condition { data["condition"] = webCondition(for: condition) }
        data["brand"] = orNull(fields.trimmedBrand)
        data["category"] = orNull(fields.trimmedCategory)
        data["tags"] = fields.tags
        let note = fields.personalNote.trimmingCharacters(in: .whitespaces)
        data["personalNote"] = note.isEmpty ? NSNull() : note
        // `photoPaths` mixes bare Storage keys and full URLs; products.images are URLs.
        data["images"] = photoPaths.map { $0.hasPrefix("http") ? $0 : publicURL($0) }
        data["weightLbs"] = orNull(fields.weightLbs)
        let box = fields.packageDimensions
        data["lengthIn"] = orNull(box?.lengthIn)
        data["widthIn"] = orNull(box?.widthIn)
        data["heightIn"] = orNull(box?.heightIn)
        data["buyerPaysShipping"] = fields.buyerPaysShipping
        data["handlingFee"] = fields.buyerPaysShipping ? 0 : (DraftEditFields.money(fields.handlingFee) ?? 0)
        data["estimatedShippingDays"] = Int(fields.estimatedDays) ?? 3
        data["handlingTimeDays"] = orNull(fields.handlingTimeDays)
        return data
    }

    /// `products/{listing.id}` twin for a `UserListing` written straight into `listings`
    /// (bulk Mercari import, single-URL import, "sell similar" duplication — none of
    /// these go through UploadManager's `Item`-draft flow, so nothing else ever calls
    /// `syncProduct` for them). Without this, the listing has no `products` doc: it's
    /// invisible to web/every Cloud Function, and `ebayCreateListing`/`etsyCreateListing`
    /// (called with the listing's own id as `productId` — see ProfileView) fail outright
    /// because there's nothing at that id in `products`.
    ///
    /// Most of these listings are already `status: .active` at creation (bulk/URL
    /// import re-posts something already live elsewhere); "sell similar" duplication
    /// is the one path that creates a genuine `status: .draft` copy instead. `isDraft`
    /// mirrors `listing.status` either way, same as the `Item`-draft path tracks the
    /// draft's own in-progress state.
    /// The `options`/`variants`/`hasVariants`/`quantityVariesByVariant` params are
    /// pass-through plumbing, not wired to real data yet: `UserListing` (iOS's own
    /// listing model) has no variant fields today, and no iOS UI produces variant
    /// data — there's nothing to source them from until a later phase builds
    /// variant-editing. They're accepted here (default `nil`/`false`, so every
    /// existing call site compiles unchanged) purely so this is the ONE place a
    /// future caller needs to touch to start carrying variants through this path,
    /// instead of this method silently dropping them the way it does today.
    /// "Import a listing by link" (ImportListingSheet, BulkImportManager): writes
    /// products/{id}, then publishes it with postToWonni, which creates the app's
    /// listings/{id} (2026-12-11: the importers used to write listings/{id} themselves).
    /// No price: it stays a draft (postToWonni refuses to publish without one). Returns
    /// whether it was published.
    @discardableResult
    func importAsListing(_ listing: UserListing) async throws -> Bool {
        var listing = listing
        let publish = (listing.price ?? 0) > 0
        if !publish { listing.status = .draft }
        try await syncProductFromListing(listing)
        guard publish, let id = listing.id else { return false }
        try await callCloudFunction("postToWonni", ["productId": id])
        return true
    }

    func syncProductFromListing(
        _ listing: UserListing,
        options: [Option]? = nil,
        variants: [Variant]? = nil,
        hasVariants: Bool? = nil,
        quantityVariesByVariant: Bool? = nil
    ) async throws {
        guard let productId = listing.id else { return }
        var data: [String: Any] = [:]
        data["userId"] = listing.userId
        data["source"] = "ios"
        data["isDraft"] = (listing.status == .draft)
        data["title"] = listing.customTitle
        data["description"] = listing.customDescription
        data["listingPrice"] = listing.price
        data["condition"] = Self.webCondition(for: listing.condition)
        data["category"] = listing.category
        data["brand"] = listing.brand
        data["tags"] = listing.tags
        data["personalNote"] = listing.personalNote
        // `listing.photoPaths` are bare Storage object keys (kept that way — deletion,
        // cross-post webviews, and templates all still key off the bare path). `products`
        // is the one field web/every Cloud Function reads directly as `<img src>`, so it
        // needs the resolved public URL, same convention StorageService.publicURL already
        // uses when it writes `products.images` from a fresh Storage upload.
        data["images"] = listing.photoPaths.map { StorageService.shared.publicURL(forPath: $0) }
        if let shipping = listing.shippingInfo {
            data["buyerPaysShipping"] = shipping.buyerPaysShipping
            data["handlingFee"] = shipping.handlingFee
            data["estimatedShippingDays"] = shipping.estimatedShippingDays
            data["handlingTimeDays"] = shipping.handlingTimeDays as Any
            data["weightLbs"] = shipping.weightLbs as Any
        }
        if let crossPostStatus = listing.crossPostStatus { data["crossPostStatus"] = crossPostStatus }
        if let crossPostListingIds = listing.crossPostListingIds { data["crossPostListingIds"] = crossPostListingIds }
        if let options {
            let encoder = Firestore.Encoder()
            data["options"] = try options.map { try encoder.encode($0) }
        }
        if let variants {
            let encoder = Firestore.Encoder()
            data["variants"] = try variants.map { try encoder.encode($0) }
        }
        if let hasVariants { data["hasVariants"] = hasVariants }
        if let quantityVariesByVariant { data["quantityVariesByVariant"] = quantityVariesByVariant }
        data["updatedAt"] = Timestamp(date: Date())
        try await syncProduct(productId: productId, data: data)
    }

    /// All variant-level `pendingMercariDeactivation`/`pendingMercariRelist` rows across the
    /// user's variant products, flattened to one row per flagged variant — the per-variant
    /// analog of `ListingRepository`/`UserListing.pendingMercariDeactivation`/
    /// `pendingMercariRelist`. See `functions/sales.js`'s `applyMercariFlags` doc comment:
    /// Mercari has no API and is one-item-one-size, so a variant product has ONE Mercari
    /// listing PER VARIANT, and the backend cascade sets these flags on the specific
    /// `variants[i]` that needs action.
    ///
    /// No Firestore query can look inside `variants[]` for a per-element boolean, so this
    /// fetches every variant product the user owns (the same `userId` index
    /// `fetchDesktopDrafts` already needs) and filters client-side — fine at the small
    /// per-user scale this runs at (a user's own products, checked when they open the
    /// Mercari sync sheet / their profile badge).
    /// Cross-post state of the API platforms (eBay, Etsy) for every product this user owns,
    /// keyed by product id. The Cloud Functions own these fields and write them ONLY to
    /// `products/{id}` (CLAUDE.md "The Cloud Function owns all eBay fields on the doc"),
    /// while the app's listing screens read `listings/{id}` — so a successful
    /// `ebayCreateListing` left the Profile row showing no eBay badge at all
    /// (2026-10-01: listing 147612911453 was live on eBay, the app said nothing).
    /// Vocabulary differs too: products say "active", the app's badges say "posted".
    struct APIPlatformStatus {
        var status: [String: String] = [:]
        var listingIds: [String: String] = [:]
        /// Mercari state the product doc carries (the extension / web post there) —
        /// used only when the listing doc says nothing about Mercari itself (2026-10-16:
        /// albums re-posted from the extension showed no badge in the app).
        var fallbackStatus: [String: String] = [:]
        var fallbackListingIds: [String: String] = [:]
        /// Auto-lower price: " · $38 on Jan 2" for the tile.
        var autoLowerTileText: String?

        var isEmpty: Bool { status.isEmpty && listingIds.isEmpty && fallbackStatus.isEmpty && fallbackListingIds.isEmpty }
    }

    /// Product-doc "active" (and the web's older "posted") both mean live here.
    private static func appStatus(_ value: String) -> String {
        value == "active" ? "posted" : value
    }

    /// Platforms whose state only the server writes, on products/{id}. When a product doc
    /// exists, the app shows its word for these, even when it says nothing (a removed
    /// listing): the listing doc's copy can be stale, and the app no longer writes it.
    static let apiPlatforms = ["ebay", "etsy", "tiktok"]

    static func apiPlatformStatus(fromProductData raw: [String: Any]) -> APIPlatformStatus {
        var out = APIPlatformStatus()
        let platforms = apiPlatforms
        let status = raw["crossPostStatus"] as? [String: Any] ?? [:]
        let ids = raw["crossPostListingIds"] as? [String: Any] ?? [:]
        for platform in platforms {
            if let value = status[platform] as? String, !value.isEmpty { out.status[platform] = appStatus(value) }
            if let id = ids[platform] as? String, !id.isEmpty { out.listingIds[platform] = id }
        }
        // Mercari: a post made from the extension / web lands only here.
        if let value = status["mercari"] as? String, !value.isEmpty { out.fallbackStatus["mercari"] = appStatus(value) }
        if let id = ids["mercari"] as? String, !id.isEmpty { out.fallbackListingIds["mercari"] = id }
        out.autoLowerTileText = AutoLowerStatus(product: raw)?.tileText
        return out
    }

    // MARK: Mercari state → server (both docs)

    /// What the app reports to `mercariListingState` (functions/mercari_state.js). The
    /// server writes products/{id} ("active") and the app's listings/{id} ("posted") in
    /// one transaction; the app no longer writes Mercari state itself (2026-12-11).
    enum MercariStateAction: String {
        case pending, posted, unlink, pendingTimedOut, handled, remind, smartPricing, priceUpdated
    }

    /// The request body. nil values are left out (the contract takes them as absent).
    static func mercariStateRequest(
        productId: String, action: MercariStateAction, variantId: String? = nil, mercariId: String? = nil,
        price: Double? = nil, smartPricingLeftOn: Bool? = nil, includeSizes: Bool = false, flags: [String]? = nil
    ) -> [String: Any] {
        var body: [String: Any] = ["productId": productId, "action": action.rawValue]
        if let variantId { body["variantId"] = variantId }
        if let mercariId { body["mercariId"] = mercariId }
        if let price { body["price"] = price }
        if let smartPricingLeftOn { body["smartPricingLeftOn"] = smartPricingLeftOn }
        if includeSizes { body["includeSizes"] = true }
        if let flags { body["flags"] = flags }
        return body
    }

    /// Sends one Mercari state change. Throws when the server refused or was unreachable.
    func setMercariState(
        productId: String, _ action: MercariStateAction, variantId: String? = nil, mercariId: String? = nil,
        price: Double? = nil, smartPricingLeftOn: Bool? = nil, includeSizes: Bool = false, flags: [String]? = nil
    ) async throws {
        try await callCloudFunction("mercariListingState", Self.mercariStateRequest(
            productId: productId, action: action, variantId: variantId, mercariId: mercariId,
            price: price, smartPricingLeftOn: smartPricingLeftOn, includeSizes: includeSizes, flags: flags))
    }

    /// Variation photos (VariationPhotos): read the product, build the patch, write each
    /// returned field WHOLE (updateData replaces the field — a merge would keep keys
    /// removed from `variantPhotoOrder`). Returns false when the doc is missing or the
    /// change returned nil.
    @discardableResult
    func updateProductFields(productId: String, _ change: ([String: Any]) -> [String: Any]?) async throws -> Bool {
        let ref = db.collection(productsCollection).document(productId)
        guard let product = try await ref.getDocument().data(),
              var patch = change(product) else { return false }
        if patch.isEmpty { return true }
        patch["updatedAt"] = Timestamp(date: Date())
        try await ref.updateData(patch)
        return true
    }

    /// Photos picked from the "+" on a variation (or in a sub-variation's sheet): upload,
    /// append to the listing's photos on both docs, tag them. Returns the Storage paths so
    /// Edit Listing's own photo list keeps them on its next Save.
    func addVariationPhotos(_ images: [UIImage], productId: String, userId: String,
                            tags: [String: String]) async throws -> [String] {
        var paths: [String] = []
        for image in images {
            paths.append(try await StorageService.shared.uploadListingImageWithUUID(image: image, userId: userId, listingId: productId))
        }
        guard !paths.isEmpty else { return [] }
        let urls = paths.map { StorageService.shared.publicURL(forPath: $0) }
        try await saveProductFields(productId: productId) { product in
            VariationPhotos(product: product).addingPhotos(urls: urls, tags: tags)
        }
        return paths
    }

    func fetchAPIPlatformStatuses(userId: String) async throws -> [String: APIPlatformStatus] {
        let snap = try await db.collection(productsCollection)
            .whereField("userId", isEqualTo: userId)
            .getDocuments()
        var out: [String: APIPlatformStatus] = [:]
        for doc in snap.documents {
            // Every product, even one with no marketplace state: its silence is an answer.
            out[doc.documentID] = Self.apiPlatformStatus(fromProductData: doc.data())
        }
        return out
    }

    func fetchPendingMercariVariantActions(userId: String) async throws -> [PendingMercariVariantAction] {
        let snap = try await db.collection(productsCollection)
            .whereField("userId", isEqualTo: userId)
            .whereField("hasVariants", isEqualTo: true)
            .getDocuments()
        var results: [PendingMercariVariantAction] = []
        for doc in snap.documents {
            guard let product = try? doc.data(as: ProductDoc.self) else { continue }
            let raw = doc.data()
            let title = (raw["title"] as? String) ?? "Untitled"
            let images = raw["images"] as? [String]
            for variant in product.variants ?? [] {
                guard let mercariId = variant.crossPostListingIds.mercari, !mercariId.isEmpty else { continue }
                let kind: PendingMercariVariantAction.Kind
                if variant.pendingMercariDeactivation == true { kind = .deactivate }
                else if variant.pendingMercariRelist == true { kind = .relist }
                else { continue }
                let label = variant.optionValues
                    .sorted { $0.key < $1.key }
                    .map { "\($0.key): \($0.value)" }
                    .joined(separator: ", ")
                results.append(PendingMercariVariantAction(
                    productId: doc.documentID,
                    variantId: variant.id,
                    kind: kind,
                    mercariId: mercariId,
                    productTitle: title,
                    variantLabel: label,
                    price: variant.price,
                    photoURL: images?.first
                ))
            }
        }
        return results
    }

    /// `ItemCondition` raw value → the canonical `product.condition` both apps and every
    /// function read (`new|likenew|good|fair|forparts`, functions/conditions.js).
    /// Mercari compare's "use Mercari's version": products/{id} field names, only the
    /// fields being taken (an empty title is never sent; the contract takes none).
    static func mercariComparePatch(price: Double?, title: String?, description: String?) -> [String: Any] {
        var patch: [String: Any] = [:]
        if let price, price > 0 { patch["listingPrice"] = price }
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { patch["title"] = title }
        if let description { patch["description"] = description }
        return patch
    }

    static func webCondition(for condition: ItemCondition) -> String {
        switch condition.merged {
        case .new: return "new"
        case .likeNew: return "likenew"
        case .good: return "good"
        case .forParts: return "forparts"
        default: return "fair"
        }
    }
}

/// What a failed draft save through `productUpdate` means (UploadManager.saveDraftEdits).
enum DraftSaveFailure: Equatable {
    /// products/{id} doesn't exist yet: the draft's first sync hasn't landed.
    case noProductYet
    /// The server read the request and said no. Resending the same patch won't help.
    case refused
    /// Offline, timed out, server busy, or signed out for now: resend later.
    case retryLater

    init(_ error: Error) {
        let nsError = error as NSError
        guard nsError.domain == FunctionsErrorDomain, let code = FunctionsErrorCode(rawValue: nsError.code) else {
            self = .retryLater   // NSURLErrorDomain and anything else from the transport
            return
        }
        switch code {
        case .notFound: self = .noProductYet
        case .invalidArgument, .permissionDenied, .failedPrecondition, .outOfRange, .alreadyExists:
            self = .refused
        default: self = .retryLater
        }
    }
}

// MARK: - Where the variations editor reads and saves the product

/// The variations editor (VariantsEditorView / ManageVariationsList) reads and saves the
/// product through this. `StagedProductEdit` keeps every change on a copy until Save in Edit
/// Listing (user, 2026-12-15) and draft Edit (2026-12-30): Cancel must discard, nothing may
/// reach a marketplace before Save. `LiveProductEdit` writes products/{id} at once; it is
/// only the fallback when a screen passes no store.
@MainActor
protocol ProductEditStore: AnyObject {
    var productId: String { get }
    /// True when changes wait for a Save (the editor hides actions that post right away).
    var isStaged: Bool { get }
    func product() async throws -> [String: Any]?
    /// Applies a patch built from the current product; each returned field replaces the stored one.
    @discardableResult
    func update(_ change: ([String: Any]) -> [String: Any]?) async throws -> Bool
    func syncVariants(options: [Option], variants: [Variant], hasVariants: Bool, quantityVariesByVariant: Bool) async throws
    func deleteVariationPhotos(ids: Set<String>) async throws -> [String]
    func addVariationPhotos(_ images: [UIImage], userId: String, tags: [String: String]) async throws -> [String]
}

extension ProductEditStore {
    func variantsDoc() async throws -> ProductDoc? {
        guard let product = try await product() else { return nil }
        return try Firestore.Decoder().decode(ProductDoc.self, from: product)
    }

    func imageAssets() async throws -> [ProductImageAsset] {
        guard let raw = try await product()?["imageAssets"] as? [[String: Any]] else { return [] }
        return try JSONDecoder().decode([ProductImageAsset].self, from: JSONSerialization.data(withJSONObject: raw))
    }
}

/// Writes products/{id} at once (the editor's behavior before staging).
@MainActor
final class LiveProductEdit: ProductEditStore {
    let productId: String
    let isStaged = false
    private let repo = ProductRepository.shared

    init(productId: String) { self.productId = productId }

    func product() async throws -> [String: Any]? { try await repo.fetchProduct(productId: productId) }

    func update(_ change: ([String: Any]) -> [String: Any]?) async throws -> Bool {
        try await repo.updateProductFields(productId: productId, change)
    }

    func syncVariants(options: [Option], variants: [Variant], hasVariants: Bool, quantityVariesByVariant: Bool) async throws {
        try await repo.syncVariants(productId: productId, options: options, variants: variants,
                                    hasVariants: hasVariants, quantityVariesByVariant: quantityVariesByVariant)
    }

    func deleteVariationPhotos(ids: Set<String>) async throws -> [String] {
        try await repo.deleteVariationPhotos(productId: productId, ids: ids)
    }

    func addVariationPhotos(_ images: [UIImage], userId: String, tags: [String: String]) async throws -> [String] {
        try await repo.addVariationPhotos(images, productId: productId, userId: userId, tags: tags)
    }
}

/// Edit Listing's copy of products/{id}: every variation change lands here, Save sends
/// `changedFields` through productUpdate, Cancel calls `discard` (deletes the photos
/// uploaded this session). Photos still upload at once so they can be shown.
@MainActor
final class StagedProductEdit: ProductEditStore {
    let productId: String
    let isStaged = true
    private(set) var original: [String: Any]
    private(set) var staged: [String: Any]
    /// Storage paths uploaded this session.
    private(set) var uploadedPaths: [String] = []

    init(productId: String, product: [String: Any]) {
        self.productId = productId
        original = product
        staged = product
    }

    var hasChanges: Bool { !changedFields.isEmpty }
    var changedFields: [String: Any] { Self.changedFields(original: original, staged: staged) }

    func product() async throws -> [String: Any]? { staged }

    func update(_ change: ([String: Any]) -> [String: Any]?) async throws -> Bool {
        guard let patch = change(staged) else { return false }
        for (key, value) in patch { staged[key] = value }
        return true
    }

    func syncVariants(options: [Option], variants: [Variant], hasVariants: Bool, quantityVariesByVariant: Bool) async throws {
        let encoder = Firestore.Encoder()
        var byId: [String: [String: Any]] = [:]
        for raw in (staged["variants"] as? [[String: Any]]) ?? [] {
            if let id = raw["id"] as? String, byId[id] == nil { byId[id] = raw }
        }
        staged["options"] = try options.map { try encoder.encode($0) }
        staged["variants"] = try variants.map { ProductRepository.mergingVariant(stored: byId[$0.id], encoded: try encoder.encode($0)) }
        staged["hasVariants"] = hasVariants
        staged["quantityVariesByVariant"] = quantityVariesByVariant
    }

    func deleteVariationPhotos(ids: Set<String>) async throws -> [String] {
        let result = VariationsEditor(product: staged).deletingPhotos(ids: ids)
        for (key, value) in result.patch { staged[key] = value }
        return result.urls
    }

    func addVariationPhotos(_ images: [UIImage], userId: String, tags: [String: String]) async throws -> [String] {
        var paths: [String] = []
        for image in images {
            paths.append(try await StorageService.shared.uploadListingImageWithUUID(image: image, userId: userId, listingId: productId))
        }
        uploadedPaths += paths
        let urls = paths.map { StorageService.shared.publicURL(forPath: $0) }
        for (key, value) in VariationPhotos(product: staged).addingPhotos(urls: urls, tags: tags) { staged[key] = value }
        return paths
    }

    /// After something outside this screen changed marketplace state (the trash can took
    /// the listing off Mercari): take each variant's Mercari / marketplace pointers from
    /// the server, on both copies, so Save never writes the old ones back.
    func adoptPointers(from server: [String: Any]) {
        original = Self.withPointers(original, from: server)
        staged = Self.withPointers(staged, from: server)
    }

    /// Cancel: the photos uploaded here are on no saved listing.
    func discard(userId: String) {
        let paths = uploadedPaths
        uploadedPaths = []
        guard !paths.isEmpty else { return }
        Task.detached {
            for path in paths { try? await StorageService.shared.deletePhoto(path: path, userId: userId) }
        }
    }

    /// Save: photos uploaded here and then deleted again before Save.
    func discardUnused(keeping urls: Set<String>, userId: String) {
        let unused = uploadedPaths.filter { !urls.contains(StorageService.shared.publicURL(forPath: $0)) && !urls.contains($0) }
        uploadedPaths = []
        guard !unused.isEmpty else { return }
        Task.detached {
            for path in unused { try? await StorageService.shared.deletePhoto(path: path, userId: userId) }
        }
    }

    /// Fields the server owns (product_update.js SERVER_OWNED); never part of a save.
    nonisolated static let serverOwned: Set<String> = [
        "userId", "createdAt", "updatedAt", "importedAt", "platformSync", "isDraft",
        "crossPostStatus", "crossPostListingIds", "crossPostErrors", "crossPostUrls"
    ]

    /// Top-level fields that differ, whole (NSNull = removed). Pure.
    nonisolated static func changedFields(original: [String: Any], staged: [String: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        for key in Set(original.keys).union(staged.keys) where !serverOwned.contains(key) && !isMarketplacePointer(key) {
            let before = original[key], after = staged[key]
            if !NSDictionary(dictionary: ["v": before ?? NSNull()]).isEqual(to: ["v": after ?? NSNull()]) {
                out[key] = after ?? NSNull()
            }
        }
        return out
    }

    /// ebayOfferId, etsyListingId, tiktokSkuId… (product_update.js isVariantPointer).
    nonisolated static func isMarketplacePointer(_ key: String) -> Bool {
        key.range(of: "^(ebay|etsy|tiktok)[A-Z]", options: .regularExpression) != nil
    }

    /// `product` with each variant's crossPostListingIds / crossPostStatus / marketplace
    /// pointers taken from the same variant in `server`. Pure.
    nonisolated static func withPointers(_ product: [String: Any], from server: [String: Any]) -> [String: Any] {
        guard let variants = product["variants"] as? [[String: Any]] else { return product }
        var fresh: [String: [String: Any]] = [:]
        for raw in (server["variants"] as? [[String: Any]]) ?? [] {
            if let id = raw["id"] as? String { fresh[id] = raw }
        }
        var out = product
        out["variants"] = variants.map { variant -> [String: Any] in
            guard let id = variant["id"] as? String, let server = fresh[id] else { return variant }
            var next = variant.filter { key, _ in
                key != "crossPostListingIds" && key != "crossPostStatus" && !isMarketplacePointer(key)
            }
            for (key, value) in server where key == "crossPostListingIds" || key == "crossPostStatus" || isMarketplacePointer(key) {
                next[key] = value
            }
            return next
        }
        return out
    }
}
