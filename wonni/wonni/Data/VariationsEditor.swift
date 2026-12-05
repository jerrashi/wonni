//
//  VariationsEditor.swift
//  wonni
//
//  Manage variations (mock: Wonni Mocks › Variation photos v12.5, approved 2026-12-02).
//  The first option is the VARIATION (Member, Item), the second the SUB-VARIATION (Size).
//  Pure: reads and writes raw `products/{id}` dicts, so fields this file doesn't know about
//  (variant eBay/Etsy/TikTok pointers, photo width/height…) survive every write. Every edit
//  returns the fields to write; `ProductRepository.updateProductFields` writes each whole.
//
//  Same fields and rules as the backend (functions/variation_model.js,
//  functions/variation_photos.js — one data model on both clients):
//    priceVariesByVariant / priceVariesBySubVariation, variationPrices {value: price}
//      price of a variant = own (sub-variations vary) → its variation's → listing price
//    quantityVariesByVariant / quantityVariesBySubVariation
//      sub-variations off = one stock number per variation, carried by every size under it
//    photosVaryByVariation / photosVaryBySubVariation (photo tags: VariationPhotos.swift)
//    mercariPhotoOrder ["sub", "var", <listing photo url>…] + mercariPhotosExcluded [url]
//      one order for every Mercari listing; listing photos can be left out
//  Grid = every variation has the same sub-variations (posts with both dimensions);
//  menu = they differ (Hoodie S/M/L + Keychain), posted flattened on eBay/Etsy/TikTok.
//

import Foundation

enum VariationShape: Equatable {
    case none, single, grid, menu
}

/// One entry of the Mercari photo order: a block (all of the size's / variation's own
/// photos) or one listing photo.
enum MercariPhotoToken: Hashable, Identifiable {
    case sub
    case variation
    case photo(String)

    init(raw: String) {
        switch raw {
        case "sub": self = .sub
        case "var": self = .variation
        default: self = .photo(raw)
        }
    }

    var raw: String {
        switch self {
        case .sub: "sub"
        case .variation: "var"
        case .photo(let url): url
        }
    }

    var id: String { raw }
}

struct VariationsEditor {
    static let mercariOrderField = "mercariPhotoOrder"
    static let mercariExcludedField = "mercariPhotosExcluded"
    static let mercariMaxPhotos = 12

    enum Flag: String, CaseIterable {
        case price = "priceVariesByVariant"
        case subPrice = "priceVariesBySubVariation"
        case quantity = "quantityVariesByVariant"
        case subQuantity = "quantityVariesBySubVariation"
        case photos = "photosVaryByVariation"
        case subPhotos = "photosVaryBySubVariation"
    }

    enum EditError: Error, Equatable {
        case emptyName
        case nameTaken(String)
        case notFound
        case noSubOption
        case lastVariation
    }

    struct SubRow: Identifiable, Equatable {
        let variantId: String
        let name: String
        let values: [String: String]
        /// Its own price; nil = follows its variation.
        let ownPrice: Double?
        let quantity: Int
        let photos: [VariationPhoto]
        var id: String { variantId }
    }

    struct Row: Identifiable, Equatable {
        let value: String
        /// The variant itself when this variation has no sub-variations (Keychain).
        let variantId: String?
        /// `variationPrices[value]`, or (no sub-variations) the variant's own price.
        let price: Double?
        /// No sub-variations: its own. Pooled: the shared number. Else the sizes' total.
        let quantity: Int
        let photos: [VariationPhoto]
        let subs: [SubRow]
        var id: String { value }
    }

    let product: [String: Any]
    let photos: VariationPhotos

    init(product: [String: Any]) {
        self.product = product
        photos = VariationPhotos(product: product)
    }

    var primary: String? { photos.primary }
    var secondary: String? { photos.secondary }

    // MARK: Settings (unset = what the data already does)

    private func flag(_ flag: Flag) -> Bool? { product[flag.rawValue] as? Bool }

    var variationPrices: [String: Double] {
        var out: [String: Double] = [:]
        for (key, raw) in (product["variationPrices"] as? [String: Any]) ?? [:] {
            if let num = Self.number(raw), num > 0 { out[key] = num }
        }
        return out
    }

    var priceVaries: Bool {
        flag(.price) ?? (!variationPrices.isEmpty || activeVariants.contains { VariationPhotos.price($0) != nil })
    }
    var subPriceVaries: Bool { flag(.subPrice) ?? true }
    /// Unset = one shared number for the whole product (quantity_model.js).
    var quantityVaries: Bool { flag(.quantity) ?? false }
    var subQuantityVaries: Bool { flag(.subQuantity) ?? true }
    var photosVary: Bool { flag(.photos) ?? photos.photos.contains { !$0.tags.isEmpty } }
    var subPhotosVary: Bool {
        flag(.subPhotos) ?? photos.photos.contains { photo in secondary.map { photo.tags[$0] != nil } ?? false }
    }
    /// One stock number per variation.
    var pooled: Bool { quantityVaries && !subQuantityVaries }

    var sharedQuantity: Int { Self.int(product["quantity"]) ?? 1 }
    var listingPrice: Double? { Self.number(product["listingPrice"]).flatMap { $0 > 0 ? $0 : nil } }

    // MARK: Shape + rows

    private var activeVariants: [[String: Any]] {
        VariationPhotos.variants(product).filter { $0["active"] as? Bool != false }
    }

    var hasSubVariations: Bool {
        guard let secondary else { return false }
        return activeVariants.contains { VariationPhotos.optionValues($0)[secondary] != nil }
    }

    var shape: VariationShape {
        guard let primary, !activeVariants.isEmpty else { return .none }
        guard let secondary, hasSubVariations else { return .single }
        var subs: [String: Set<String>] = [:]
        for variant in activeVariants {
            let values = VariationPhotos.optionValues(variant)
            let first = values[primary] ?? ""
            subs[first, default: []].formUnion(values[secondary].map { [$0] } ?? [])
        }
        let sets = Array(subs.values)
        return sets.allSatisfy { $0 == sets[0] } ? .grid : .menu
    }

    /// Variations in the first option's order, each with its sub-variations.
    func rows() -> [Row] {
        guard let primary else { return [] }
        let variants = activeVariants
        var values = VariationPhotos.options(product).first?.values ?? []
        for variant in variants {
            if let value = VariationPhotos.optionValues(variant)[primary], !values.contains(value) { values.append(value) }
        }
        let subOrder = VariationPhotos.options(product).count > 1 ? VariationPhotos.options(product)[1].values : []
        let prices = variationPrices
        return values.compactMap { value -> Row? in
            let mine = variants.filter { VariationPhotos.optionValues($0)[primary] == value }
            guard !mine.isEmpty else { return nil }
            let withSub = secondary.map { name in mine.filter { VariationPhotos.optionValues($0)[name] != nil } } ?? []
            let ownPhotos = photos.variationPhotos(value)
            if withSub.isEmpty {
                let only = mine[0]
                return Row(value: value, variantId: only["id"] as? String,
                           price: prices[value] ?? VariationPhotos.price(only),
                           quantity: Self.int(only["quantity"]) ?? 0, photos: ownPhotos, subs: [])
            }
            let subs = withSub.compactMap { variant -> SubRow? in
                guard let id = variant["id"] as? String, let secondary,
                      let name = VariationPhotos.optionValues(variant)[secondary] else { return nil }
                let values = VariationPhotos.optionValues(variant)
                return SubRow(variantId: id, name: name, values: values, ownPrice: VariationPhotos.price(variant),
                              quantity: Self.int(variant["quantity"]) ?? 0, photos: photos.subPhotos(values))
            }
            .sorted { (subOrder.firstIndex(of: $0.name) ?? .max) < (subOrder.firstIndex(of: $1.name) ?? .max) }
            let quantity = pooled ? (subs.first?.quantity ?? 0) : subs.reduce(0) { $0 + $1.quantity }
            return Row(value: value, variantId: nil, price: prices[value], quantity: quantity, photos: ownPhotos, subs: subs)
        }
    }

    /// What a variant sells at (same chain as the backend's resolvedVariantPrice): own
    /// price (sub-variations vary) → its variation's → the listing price.
    func price(of variant: [String: Any]) -> Double? {
        guard priceVaries else { return listingPrice }
        let value = primary.flatMap { VariationPhotos.optionValues(variant)[$0] }
        let ofVariation = value.flatMap { variationPrices[$0] }
        if !subPriceVaries { return ofVariation ?? listingPrice }
        return VariationPhotos.price(variant) ?? ofVariation ?? listingPrice
    }

    // MARK: Edits — each returns the fields to write

    /// Turns a switch on or off. Turning sub-variation quantities off pools each
    /// variation: every size under it gets the sizes' total ("3 hoodies, any size").
    func setting(_ flag: Flag, _ isOn: Bool) -> [String: Any] {
        var patch: [String: Any] = [flag.rawValue: isOn]
        if flag == .subQuantity, !isOn, let primary {
            var totals: [String: Int] = [:]
            for variant in activeVariants {
                guard let value = VariationPhotos.optionValues(variant)[primary] else { continue }
                totals[value, default: 0] += max(0, Self.int(variant["quantity"]) ?? 0)
            }
            patch["variants"] = VariationPhotos.variants(product).map { raw -> [String: Any] in
                guard raw["active"] as? Bool != false,
                      let value = VariationPhotos.optionValues(raw)[primary], let total = totals[value] else { return raw }
                var out = raw
                out["quantity"] = total
                return out
            }
        }
        return patch
    }

    /// A variation's price (nil clears it: its sizes follow the listing price). A variation
    /// with no sub-variations IS its variant, so that variant's own price is cleared too
    /// (an own price would win over the variation's).
    func settingVariationPrice(_ value: String, _ price: Double?) -> [String: Any] {
        var map = (product["variationPrices"] as? [String: Any]) ?? [:]
        if let price, price > 0 { map[value] = price } else { map.removeValue(forKey: value) }
        var patch: [String: Any] = ["variationPrices": map]
        if let lone = rows().first(where: { $0.value == value })?.variantId {
            patch["variants"] = VariationPhotos.variants(product).map { raw -> [String: Any] in
                guard raw["id"] as? String == lone, raw["price"] != nil, !(raw["price"] is NSNull) else { return raw }
                var out = raw
                out["price"] = NSNull()
                return out
            }
        }
        return patch
    }

    /// A size's own price; nil, or the same as its variation's, = follows the variation.
    func settingSubPrice(variantId: String, _ price: Double?) -> [String: Any] {
        let variants = VariationPhotos.variants(product)
        guard let variant = variants.first(where: { $0["id"] as? String == variantId }) else { return [:] }
        let value = primary.flatMap { VariationPhotos.optionValues(variant)[$0] }
        let follows = price == nil || price ?? 0 <= 0 || value.flatMap { variationPrices[$0] } == price
        return ["variants": variants.map { raw -> [String: Any] in
            guard raw["id"] as? String == variantId else { return raw }
            var out = raw
            out["price"] = follows ? NSNull() : price
            return out
        }]
    }

    /// A variation's quantity: its own variant, or (pooled) every size under it.
    func settingVariationQuantity(_ value: String, _ quantity: Int) -> [String: Any] {
        guard let primary else { return [:] }
        return ["variants": VariationPhotos.variants(product).map { raw -> [String: Any] in
            guard VariationPhotos.optionValues(raw)[primary] == value else { return raw }
            var out = raw
            out["quantity"] = max(0, quantity)
            return out
        }]
    }

    func settingSubQuantity(variantId: String, _ quantity: Int) -> [String: Any] {
        ["variants": VariationPhotos.variants(product).map { raw -> [String: Any] in
            guard raw["id"] as? String == variantId else { return raw }
            var out = raw
            out["quantity"] = max(0, quantity)
            return out
        }]
    }

    func settingSharedQuantity(_ quantity: Int) -> [String: Any] { ["quantity": max(0, quantity)] }

    /// Renames a variation everywhere: its variants, the option's values, its price key and
    /// its photos' tags.
    func renamingVariation(_ old: String, to rawName: String) -> Result<[String: Any], EditError> {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let primary else { return .failure(.notFound) }
        guard !name.isEmpty else { return .failure(.emptyName) }
        if name == old { return .success([:]) }
        if rows().contains(where: { $0.value == name }) { return .failure(.nameTaken(name)) }
        let variants = VariationPhotos.variants(product).map { raw -> [String: Any] in
            var values = VariationPhotos.optionValues(raw)
            guard values[primary] == old else { return raw }
            values[primary] = name
            var out = raw
            out["optionValues"] = values
            return out
        }
        var options = VariationPhotos.rawOptions(product)
        if !options.isEmpty {
            options[0]["values"] = ((options[0]["values"] as? [String]) ?? []).map { $0 == old ? name : $0 }
        }
        var patch: [String: Any] = ["variants": variants, "options": options, "imageAssets": retagged { tags in
            guard tags[primary] == old else { return nil }
            var next = tags
            next[primary] = name
            return next
        }]
        if let price = variationPrices[old] {
            var map = (product["variationPrices"] as? [String: Any]) ?? [:]
            map.removeValue(forKey: old)
            map[name] = price
            patch["variationPrices"] = map
        }
        return .success(patch)
    }

    /// Adds a sub-variation to ONE variation (a menu can give Hoodie sizes and Keychain
    /// none). A variation with no sub-variation yet becomes its first one, keeping its
    /// variant (SKU, platform pointers, stock).
    /// `typeName` (e.g. "Size") starts the sub-variation option when the product has none
    /// yet; ignored once it exists. Same rule as web lib/variations.js addingSub.
    func addingSub(to value: String, name rawName: String, productId: String, typeName: String? = nil) -> Result<[String: Any], EditError> {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let primary else { return .failure(.notFound) }
        let newType = self.secondary == nil ? (typeName ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
        if self.secondary == nil, newType.isEmpty { return .failure(.noSubOption) }
        if !newType.isEmpty, newType.lowercased() == primary.lowercased() { return .failure(.nameTaken(newType)) }
        let secondary = self.secondary ?? newType
        guard !name.isEmpty else { return .failure(.emptyName) }
        guard let row = rows().first(where: { $0.value == value }) else { return .failure(.notFound) }
        if row.subs.contains(where: { $0.name == name }) { return .failure(.nameTaken(name)) }

        var variants = VariationPhotos.variants(product)
        if let lone = row.variantId, let index = variants.firstIndex(where: { $0["id"] as? String == lone }) {
            var values = VariationPhotos.optionValues(variants[index])
            values[secondary] = name
            variants[index]["optionValues"] = values
        } else {
            variants.append([
                "id": VariantLogic.generateVariantId(),
                "active": true,
                "optionValues": [primary: value, secondary: name],
                "price": NSNull(),
                "quantity": pooled ? row.quantity : 1,
                "sku": "\(productId)-\(variants.count)",
                "crossPostStatus": [String: Any](),
                "crossPostListingIds": [String: Any]()
            ])
        }
        var options = VariationPhotos.rawOptions(product)
        if !newType.isEmpty {
            let first = options.first ?? ["name": primary, "values": rows().map(\.value)]
            options = [first, ["id": VariantLogic.generateVariantId(), "name": newType, "values": [name]]]
        } else if options.count > 1 {
            var list = (options[1]["values"] as? [String]) ?? []
            if !list.contains(name) { list.append(name) }
            options[1]["values"] = list
        }
        return .success(["variants": variants, "options": options, "hasVariants": true])
    }

    /// Deletes one sub-variation. The last one under a variation leaves the variation
    /// itself (its variant drops the sub-variation value). Its own photos become its
    /// variation's.
    func deletingSub(variantId: String) -> Result<[String: Any], EditError> {
        guard let primary, let secondary else { return .failure(.notFound) }
        guard let row = rows().first(where: { $0.subs.contains { $0.variantId == variantId } }) else { return .failure(.notFound) }
        guard row.subs.count == 1 else { return photos.deletingSub(variantId: variantId).mapError { _ in .notFound } }
        let old = row.subs[0].name
        let variants = VariationPhotos.variants(product).map { raw -> [String: Any] in
            guard raw["id"] as? String == variantId else { return raw }
            var values = VariationPhotos.optionValues(raw)
            values.removeValue(forKey: secondary)
            var out = raw
            out["optionValues"] = values
            return out
        }
        var options = VariationPhotos.rawOptions(product)
        if options.count > 1, !variants.contains(where: { VariationPhotos.optionValues($0)[secondary] == old }) {
            options[1]["values"] = ((options[1]["values"] as? [String]) ?? []).filter { $0 != old }
        }
        return .success(["variants": variants, "options": options, "imageAssets": retagged { tags in
            tags == [primary: row.value, secondary: old] ? [primary: row.value] : nil
        }])
    }

    /// Deletes a variation and its sizes. Its photos stay as listing photos.
    func deletingVariation(_ value: String) -> Result<[String: Any], EditError> {
        guard let primary else { return .failure(.notFound) }
        guard rows().contains(where: { $0.value == value }) else { return .failure(.notFound) }
        guard rows().count > 1 else { return .failure(.lastVariation) }
        let variants = VariationPhotos.variants(product).filter { VariationPhotos.optionValues($0)[primary] != value }
        var options = VariationPhotos.rawOptions(product)
        if !options.isEmpty { options[0]["values"] = ((options[0]["values"] as? [String]) ?? []).filter { $0 != value } }
        if options.count > 1, let secondary {
            let used = Set(variants.compactMap { VariationPhotos.optionValues($0)[secondary] })
            options[1]["values"] = ((options[1]["values"] as? [String]) ?? []).filter { used.contains($0) }
        }
        var map = (product["variationPrices"] as? [String: Any]) ?? [:]
        map.removeValue(forKey: value)
        return .success(["variants": variants, "options": options, "variationPrices": map,
                         "imageAssets": retagged { tags in tags[primary] == value ? [:] : nil }])
    }

    /// Takes photos off the listing entirely (the photos field, listing photos and assets).
    /// Returns the urls removed, for the listing doc's `photoPaths`.
    func deletingPhotos(ids: Set<String>) -> (patch: [String: Any], urls: [String]) {
        let assets = VariationPhotos.rawAssets(product)
        let urls = assets.map(VariationPhotos.photo).filter { ids.contains($0.id) }.map(\.url)
        guard !urls.isEmpty else { return ([:], []) }
        let drop = Set(urls)
        var patch: [String: Any] = ["imageAssets": assets.filter { !drop.contains(VariationPhotos.photo($0).url) }]
        for key in ["images", "listingImages"] {
            if let list = product[key] as? [String] { patch[key] = list.filter { !drop.contains($0) } }
        }
        if let order = product[Self.mercariOrderField] as? [String] { patch[Self.mercariOrderField] = order.filter { !drop.contains($0) } }
        return (patch, urls)
    }

    // MARK: Mercari photo order

    /// The listing photos Mercari can use: untagged ones (every photo when photos don't vary).
    var mercariListingPhotos: [VariationPhoto] {
        photosVary ? photos.productPhotos : photos.photos
    }

    var mercariExcluded: Set<String> { Set((product[Self.mercariExcludedField] as? [String]) ?? []) }

    /// The stored order, cleaned: both blocks always present, photos no longer on the
    /// listing dropped, new listing photos at the end.
    func mercariOrder() -> [MercariPhotoToken] {
        let listing = mercariListingPhotos.map(\.url)
        var tokens = ((product[Self.mercariOrderField] as? [String]) ?? []).map(MercariPhotoToken.init(raw:))
        tokens = tokens.filter { token in
            if case .photo(let url) = token { return listing.contains(url) }
            return true
        }
        var seen = Set<MercariPhotoToken>()
        tokens = tokens.filter { seen.insert($0).inserted }
        for block in [MercariPhotoToken.variation, .sub] where !tokens.contains(block) { tokens.insert(block, at: 0) }
        for url in listing where !tokens.contains(.photo(url)) { tokens.append(.photo(url)) }
        return tokens
    }

    func settingMercariOrder(_ tokens: [MercariPhotoToken]) -> [String: Any] {
        [Self.mercariOrderField: tokens.map(\.raw)]
    }

    func togglingMercariExcluded(_ url: String) -> [String: Any] {
        var set = mercariExcluded
        if set.contains(url) { set.remove(url) } else { set.insert(url) }
        return [Self.mercariExcludedField: mercariListingPhotos.map(\.url).filter { set.contains($0) }]
    }

    /// The photos one variant's Mercari listing gets: the order with its blocks filled in,
    /// left-out listing photos skipped, each photo once, 12 at most.
    func mercariPhotos(values: [String: String]) -> [VariationPhoto] {
        let excluded = mercariExcluded
        var seen = Set<String>()
        var out: [VariationPhoto] = []
        for token in mercariOrder() {
            let list: [VariationPhoto]
            switch token {
            case .sub:
                list = photosVary && subPhotosVary ? photos.subPhotos(values) : []
            case .variation:
                guard photosVary, let primary, let value = values[primary] else { list = []; break }
                // Sub-variation photos off: a size's photos count as its variation's.
                list = photos.photos.filter { photo in
                    photo.tags[primary] == value
                        && (subPhotosVary ? secondary.map { photo.tags[$0] == nil } ?? true : true)
                }
            case .photo(let url):
                list = excluded.contains(url) ? [] : mercariListingPhotos.filter { $0.url == url }
            }
            out += list.filter { seen.insert($0.url).inserted }
        }
        return Array(out.prefix(Self.mercariMaxPhotos))
    }

    // MARK: Helpers

    /// `imageAssets` with each photo's tags passed through `change` (nil = unchanged).
    private func retagged(_ change: ([String: String]) -> [String: String]?) -> [[String: Any]] {
        let order = [primary, secondary].compactMap { $0 }
        return VariationPhotos.rawAssets(product).map { raw in
            let photo = VariationPhotos.photo(raw)
            guard !photo.tags.isEmpty, let next = change(photo.tags) else { return raw }
            return VariationPhotos.withTags(raw, next, order: order)
        }
    }

    static func number(_ value: Any?) -> Double? {
        switch value {
        case let num as Double: num
        case let num as Int: Double(num)
        case let num as NSNumber: num.doubleValue
        default: nil
        }
    }

    static func int(_ value: Any?) -> Int? { number(value).map { Int($0) } }
}
