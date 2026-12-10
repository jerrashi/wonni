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

    /// Manage variations › select photos › Delete: takes them off the listing on both docs
    /// (product photo fields + the listing's `photoPaths`). Returns the urls removed.
    func deleteVariationPhotos(productId: String, ids: Set<String>) async throws -> [String] {
        var removed: [String] = []
        try await updateProductFields(productId: productId) { product in
            let result = VariationsEditor(product: product).deletingPhotos(ids: ids)
            removed = result.urls
            return result.patch
        }
        guard !removed.isEmpty else { return [] }
        // `listing.photoPaths` mixes bare Storage keys and URLs: remove both forms.
        let paths = removed.compactMap { StorageService.shared.path(fromPublicURL: $0) }
        try? await db.collection("listings").document(productId).updateData([
            "photoPaths": FieldValue.arrayRemove(removed + paths),
            "updatedAt": Timestamp(date: Date())
        ])
        return removed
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

    /// The fields of `products/{id}` an edit to a `UserListing` can change, mapped the
    /// way the Cloud Functions read them. Deliberately NOT the cross-post status / ids
    /// (the eBay and Etsy functions own those on the product doc, with their own
    /// vocabulary — "active", not the app's "posted"), nor `isDraft` / `userId`.
    /// Pure, so the mapping is unit-tested (ListingEditProductPatchTests).
    static func editPatch(from listing: UserListing, publicURL: (String) -> String) -> [String: Any] {
        var data: [String: Any] = [:]
        // Only what the listing actually has: an absent value must not null out the
        // product's own (a missing price would unpublish-proof the product).
        if let title = listing.customTitle, !title.isEmpty { data["title"] = title }
        if let description = listing.customDescription { data["description"] = description }
        if let price = listing.price, price > 0 { data["listingPrice"] = price }
        data["condition"] = webCondition(for: listing.condition)
        if let category = listing.category { data["category"] = category }
        if let brand = listing.brand { data["brand"] = brand }
        if let tags = listing.tags { data["tags"] = tags }
        if let note = listing.personalNote { data["personalNote"] = note }
        // `listing.photoPaths` is mixed: bare Storage keys and full URLs. The functions
        // read `products.images` as fetchable URLs (eBay downloads them).
        data["images"] = listing.photoPaths.map { $0.hasPrefix("http") ? $0 : publicURL($0) }
        if let quantity = listing.quantity { data["quantity"] = quantity }
        if let shipping = listing.shippingInfo {
            data["buyerPaysShipping"] = shipping.buyerPaysShipping
            if let handling = shipping.handlingTimeDays { data["handlingTimeDays"] = handling }
            if let weight = shipping.weightLbs { data["weightLbs"] = weight }
            if let dims = shipping.packageDimensions {
                data["lengthIn"] = dims.lengthIn
                data["widthIn"] = dims.widthIn
                data["heightIn"] = dims.heightIn
            }
        }
        return data
    }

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
    /// loads it from products/{id} after opening. Pure; unit-tested (ListingEditFieldsTests).
    static func listingEditPatch(from fields: DraftEditFields, photoPaths: [String], sendPaid: Bool,
                                 publicURL: (String) -> String) -> [String: Any] {
        func orNull(_ value: Any?) -> Any { value ?? NSNull() }
        var data: [String: Any] = [:]
        let title = fields.title.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty { data["title"] = title }
        data["description"] = fields.description.trimmingCharacters(in: .whitespaces)
        data["listingPrice"] = orNull(fields.price.flatMap { $0 > 0 ? $0 : nil })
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

    /// Saves an edited listing through `productUpdate` (the same call the web's Save
    /// makes): the server writes `products/{id}` and pushes the edit to every
    /// marketplace the product is live on (eBay, Etsy, TikTok; Mercari comes back as
    /// `needsClient`).
    ///
    /// The app still edits `listings/{id}`, which the functions don't read, so EVERY
    /// "save edits" call site must come through here. Returns nil when the listing
    /// doc is gone. Marketplace failures don't throw: they are in the response
    /// (`ProductOps.summarize`).
    @discardableResult
    /// `extra`: product-only fields the listing doc doesn't hold (Edit's Paid = `sourcePrice`).
    func pushListingEdits(listingId: String, extra: [String: Any] = [:]) async throws -> ProductUpdateResponse? {
        guard let listing = try await ListingRepository.shared.fetchListing(id: listingId) else { return nil }
        var patch = Self.editPatch(from: listing) { StorageService.shared.publicURL(forPath: $0) }
        patch.merge(extra) { _, new in new }
        return try await ProductOps.update(productId: listingId, fields: patch)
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

        var isEmpty: Bool { status.isEmpty && listingIds.isEmpty && fallbackStatus.isEmpty && fallbackListingIds.isEmpty }
    }

    /// Product-doc "active" (and the web's older "posted") both mean live here.
    private static func appStatus(_ value: String) -> String {
        value == "active" ? "posted" : value
    }

    static func apiPlatformStatus(fromProductData raw: [String: Any]) -> APIPlatformStatus {
        var out = APIPlatformStatus()
        let platforms = ["ebay", "etsy"]
        let status = raw["crossPostStatus"] as? [String: Any] ?? [:]
        let ids = raw["crossPostListingIds"] as? [String: Any] ?? [:]
        for platform in platforms {
            if let value = status[platform] as? String, !value.isEmpty { out.status[platform] = appStatus(value) }
            if let id = ids[platform] as? String, !id.isEmpty { out.listingIds[platform] = id }
        }
        // Mercari: a post made from the extension / web lands only here.
        if let value = status["mercari"] as? String, !value.isEmpty { out.fallbackStatus["mercari"] = appStatus(value) }
        if let id = ids["mercari"] as? String, !id.isEmpty { out.fallbackListingIds["mercari"] = id }
        return out
    }

    // MARK: Mercari state → products/{id}

    /// Mirrors a Mercari post made from the app onto the shared product doc, in the
    /// product vocabulary ("active"), so the web dashboard's badge, `isLiveOnMercari`
    /// and the sales cascade's Mercari flags see it. Before 2026-10-16 the app wrote
    /// only `listings/{id}`, so every iOS Mercari post was invisible to the web.
    /// Merge-set: the product may not exist yet, and other platforms' keys must stay.
    func mirrorMercariPosted(productId: String, mercariId: String) async throws {
        try await db.collection(productsCollection).document(productId).setData([
            "crossPostStatus": ["mercari": "active"],
            "crossPostListingIds": ["mercari": mercariId],
            "crossPostUrls": ["mercari": "https://www.mercari.com/us/item/\(mercariId)/"],
            "updatedAt": FieldValue.serverTimestamp()
        ], merge: true)
    }

    /// Links (non-empty id) or unlinks (nil) one size's Mercari listing — the "Post to"
    /// section's per-size ID rows. Whole-array write via `PostToPlan.variantsSettingMercari`.
    func setVariantMercariId(productId: String, variantId: String, mercariId: String?) async throws {
        try await writeVariants(productId: productId) {
            PostToPlan.variantsSettingMercari($0, ids: [variantId: mercariId])
        }
    }

    /// Every size's Mercari id removed (the trash can on Mercari).
    func clearAllVariantMercariIds(productId: String) async throws {
        try await writeVariants(productId: productId) { PostToPlan.variantsClearingMercari($0) }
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
        try await updateProductFields(productId: productId) { product in
            VariationPhotos(product: product).addingPhotos(urls: urls, tags: tags)
        }
        try await db.collection("listings").document(productId).updateData([
            "photoPaths": FieldValue.arrayUnion(paths),
            "updatedAt": Timestamp(date: Date())
        ])
        return paths
    }

    private func writeVariants(productId: String, _ change: ([[String: Any]]) -> [[String: Any]]?) async throws {
        let ref = db.collection(productsCollection).document(productId)
        guard let variants = try await ref.getDocument().data()?["variants"] as? [[String: Any]],
              let next = change(variants) else { return }
        try await ref.setData(["variants": next, "updatedAt": Timestamp(date: Date())], merge: true)
    }

    /// The app unlinked a Mercari listing: drop it from the product doc too. No-op when
    /// the product doc does not exist.
    func clearMercariPosted(productId: String) async {
        try? await db.collection(productsCollection).document(productId).updateData([
            "crossPostStatus.mercari": FieldValue.delete(),
            "crossPostListingIds.mercari": FieldValue.delete(),
            "crossPostUrls.mercari": FieldValue.delete(),
            "updatedAt": FieldValue.serverTimestamp()
        ])
    }

    func fetchAPIPlatformStatuses(userId: String) async throws -> [String: APIPlatformStatus] {
        let snap = try await db.collection(productsCollection)
            .whereField("userId", isEqualTo: userId)
            .getDocuments()
        var out: [String: APIPlatformStatus] = [:]
        for doc in snap.documents {
            let status = Self.apiPlatformStatus(fromProductData: doc.data())
            if !status.isEmpty { out[doc.documentID] = status }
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
        let ns = error as NSError
        guard ns.domain == FunctionsErrorDomain, let code = FunctionsErrorCode(rawValue: ns.code) else {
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
