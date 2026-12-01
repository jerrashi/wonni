//
//  VariationPhotos.swift
//  wonni
//
//  Variation and sub-variation photos (mock https://claude.ai/artifact/6T6E6mBrYPdSb5eAWZcx3k
//  v6, approved 2026-12-01). Generic over the product's options: the first option is the
//  variation (Member, Color…), the second the sub-variation (Size…).
//
//  Data model (same as web, one model on both clients): every photo is in the listing's
//  photo list (`images` / `imageAssets` / `listingImages`); `imageAssets[].variantTags`
//  says which block it belongs to:
//    - no tags                                   → Product photo (every listing)
//    - exactly [first option = v]                → photo of variation v
//    - tags incl. the second option, all match   → photo of that one sub-variation
//  `products/{id}.variantPhotoOrder` = { variantId: ["sub","var","product"] } is the block
//  order one sub-variation's Mercari listing uses; a missing entry = all three in that order.
//  Mercari is the only platform with a listing per sub-variation, so sub-variation photos
//  and block order only change Mercari. eBay / Etsy / TikTok switch photos with the first
//  option (backend, not here).
//
//  Pure: reads and writes raw `products/{id}` dicts so fields this file doesn't know about
//  (photo width/height/kind, variant eBay pointers…) survive every write.
//

import Foundation

enum PhotoBlock: String, CaseIterable, Identifiable {
    case sub
    case variation = "var"
    case product

    var id: String { rawValue }
}

struct VariationPhoto: Identifiable, Equatable {
    /// `imageAssets[].id`, or the url when an old asset has none.
    let id: String
    let url: String
    /// optionName → value.
    let tags: [String: String]
}

struct SubVariationRow: Identifiable, Equatable {
    let variantId: String
    let name: String
    let values: [String: String]
    let price: Double?
    let isOnMercari: Bool
    var id: String { variantId }
}

struct VariationGroup: Identifiable, Equatable {
    let value: String
    /// The variant itself when the product has only one option.
    let variantId: String?
    let price: Double?
    let subs: [SubVariationRow]
    var id: String { value }
}

struct VariationPhotos {
    static let defaultOrder: [PhotoBlock] = [.sub, .variation, .product]
    static let orderField = "variantPhotoOrder"

    let primary: String?
    let secondary: String?
    let photos: [VariationPhoto]
    let order: [String: [PhotoBlock]]
    private let product: [String: Any]

    init(product: [String: Any]) {
        self.product = product
        var names = Self.options(product).map(\.name)
        if names.isEmpty {
            // No `options` list (older imports): the names the variants use.
            names = Array(Set(Self.variants(product).flatMap { Self.optionValues($0).keys })).sorted()
        }
        primary = names.first
        secondary = names.count > 1 ? names[1] : nil
        photos = Self.rawAssets(product).map(Self.photo)
        var order: [String: [PhotoBlock]] = [:]
        for (id, raw) in (product[Self.orderField] as? [String: Any]) ?? [:] {
            order[id] = ((raw as? [String]) ?? []).compactMap(PhotoBlock.init(rawValue:))
        }
        self.order = order
    }

    var hasSubVariations: Bool { secondary != nil }

    // MARK: Blocks

    var productPhotos: [VariationPhoto] { photos.filter { $0.tags.isEmpty } }

    func variationPhotos(_ value: String) -> [VariationPhoto] {
        guard let primary else { return [] }
        return photos.filter { $0.tags == [primary: value] }
    }

    func subPhotos(_ values: [String: String]) -> [VariationPhoto] {
        guard let secondary else { return [] }
        return photos.filter { photo in
            photo.tags[secondary] != nil && photo.tags.allSatisfy { values[$0.key] == $0.value }
        }
    }

    /// `variantPhotoOrder` key for a variation's own order (two options: the default for
    /// every size under it). One-option products key by the variant id (it IS the variation).
    static func variationKey(_ value: String) -> String { "variation:\(value)" }

    /// Blocks a listing can have: no sub-variation block on a one-option product.
    var allBlocks: [PhotoBlock] { hasSubVariations ? Self.defaultOrder : [.variation, .product] }

    /// A size's order: its own, else its variation's, else the default.
    func blocks(variantId: String, variation: String? = nil) -> [PhotoBlock] {
        let found = order[variantId] ?? variation.flatMap { order[Self.variationKey($0)] }
        return found ?? allBlocks
    }

    /// The order a variation's pencil edits.
    func variationBlocks(_ group: VariationGroup) -> [PhotoBlock] {
        if let id = group.variantId { return blocks(variantId: id) }
        return order[Self.variationKey(group.value)] ?? allBlocks
    }

    func variationOrderKey(_ group: VariationGroup) -> String {
        group.variantId ?? Self.variationKey(group.value)
    }

    func photos(in block: PhotoBlock, values: [String: String]) -> [VariationPhoto] {
        switch block {
        case .sub: subPhotos(values)
        case .variation: primary.flatMap { values[$0] }.map(variationPhotos) ?? []
        case .product: productPhotos
        }
    }

    /// One variant's own listing (Mercari): its blocks in order, empty blocks skipped,
    /// each url once.
    func listingPhotos(variantId: String, values: [String: String], order: [PhotoBlock]? = nil) -> [VariationPhoto] {
        var seen = Set<String>()
        return (order ?? blocks(variantId: variantId, variation: primary.flatMap { values[$0] }))
            .flatMap { photos(in: $0, values: values) }
            .filter { seen.insert($0.url).inserted }
    }

    /// Where a photo is assigned, for the picker caption: nil = Product.
    func assignmentLabel(_ photo: VariationPhoto) -> String? {
        guard !photo.tags.isEmpty else { return nil }
        let names = [primary, secondary].compactMap { $0 }
        let known = names.compactMap { photo.tags[$0] }
        let rest = photo.tags.filter { !names.contains($0.key) }.sorted { $0.key < $1.key }.map(\.value)
        return (known + rest).joined(separator: " / ")
    }

    // MARK: List

    /// Variations in the first option's order, each with its sub-variations. Inactive
    /// variants are left out.
    func groups() -> [VariationGroup] {
        guard let primary else { return [] }
        let variants = Self.variants(product).filter { $0["active"] as? Bool != false }
        let declared = Self.options(product).first?.values ?? []
        var values = declared
        for variant in variants {
            if let value = Self.optionValues(variant)[primary], !values.contains(value) { values.append(value) }
        }
        return values.compactMap { value -> VariationGroup? in
            let mine = variants.filter { Self.optionValues($0)[primary] == value }
            guard !mine.isEmpty else { return nil }
            guard let secondary else {
                let only = mine[0]
                return VariationGroup(value: value, variantId: only["id"] as? String,
                                      price: Self.price(only), subs: [])
            }
            let order = Self.options(product).count > 1 ? Self.options(product)[1].values : []
            let subs = mine.compactMap { variant -> SubVariationRow? in
                guard let id = variant["id"] as? String, let name = Self.optionValues(variant)[secondary] else { return nil }
                return SubVariationRow(variantId: id, name: name, values: Self.optionValues(variant),
                                       price: Self.price(variant), isOnMercari: MercariVariantSplit.isOnMercari(variant))
            }
            .sorted { (order.firstIndex(of: $0.name) ?? .max) < (order.firstIndex(of: $1.name) ?? .max) }
            return VariationGroup(value: value, variantId: nil, price: nil, subs: subs)
        }
    }

    // MARK: Edits — each returns the fields to merge into products/{id}

    /// Photos of variation `value` become exactly `selected` (in gallery order). A selected
    /// photo moves here from wherever it was; one that was here and isn't selected goes
    /// back to Product.
    func settingVariationPhotos(_ value: String, selected: Set<String>) -> [String: Any] {
        guard let primary else { return [:] }
        return ["imageAssets": retagging(selected: selected, tags: [primary: value])]
    }

    /// One sub-variation's own photos become exactly `selected`.
    func settingSubPhotos(values: [String: String], selected: Set<String>) -> [String: Any] {
        guard let primary, let secondary, let parent = values[primary], let size = values[secondary] else { return [:] }
        return ["imageAssets": retagging(selected: selected, tags: [primary: parent, secondary: size])]
    }

    /// New photos (just uploaded from the photo picker) appended to the listing's photos,
    /// tagged for `tags` (a variation, or one sub-variation). Same asset shape as
    /// ProductRepository.photoFields / web's media.js.
    func addingPhotos(urls: [String], tags: [String: String]) -> [String: Any] {
        let order = [primary, secondary].compactMap { $0 }
        let images = ((product["images"] as? [String]) ?? []) + urls
        let listing = ((product["listingImages"] as? [String]) ?? (product["images"] as? [String]) ?? []) + urls
        let added = urls.map { url -> [String: Any] in
            Self.withTags(["id": url, "url": url, "sourceUrl": url, "width": NSNull(), "height": NSNull(),
                           "kind": "catalog"], tags, order: order)
        }
        return ["images": images, "listingImages": listing, "imageAssets": Self.rawAssets(product) + added]
    }

    /// Takes one photo out of its variation / sub-variation; it becomes a Product photo.
    func releasingPhoto(id: String) -> [String: Any] {
        let order = [primary, secondary].compactMap { $0 }
        return ["imageAssets": Self.rawAssets(product).map { raw in
            Self.photo(raw).id == id ? Self.withTags(raw, [:], order: order) : raw
        }]
    }

    /// The tags a variation's / sub-variation's own photos carry.
    func tags(variation value: String, sub: String? = nil) -> [String: String] {
        guard let primary else { return [:] }
        guard let sub, let secondary else { return [primary: value] }
        return [primary: value, secondary: sub]
    }

    /// `key` = a variant id or `variationKey(value)`. Saving the default (or nil) removes it.
    func settingOrder(variantId key: String, blocks: [PhotoBlock]?) -> [String: Any] {
        var map: [String: [String]] = [:]
        for (id, value) in order where id != key { map[id] = value.map(\.rawValue) }
        if let blocks, blocks != allBlocks { map[key] = blocks.map(\.rawValue) }
        return [Self.orderField: map]
    }

    enum EditError: Error, Equatable {
        case emptyName
        case nameTaken(String)
        case notFound
    }

    /// Renames ONE sub-variation (this variation's "S" only, not every "S"): its variant's
    /// value, the option's value list, and its photos' tags.
    func renamingSub(variantId: String, to rawName: String) -> Result<[String: Any], EditError> {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let primary, let secondary else { return .failure(.notFound) }
        guard !name.isEmpty else { return .failure(.emptyName) }
        var variants = Self.variants(product)
        guard let index = variants.firstIndex(where: { $0["id"] as? String == variantId }) else { return .failure(.notFound) }
        var values = Self.optionValues(variants[index])
        guard let old = values[secondary], let parent = values[primary] else { return .failure(.notFound) }
        if old == name { return .success([:]) }
        let clash = variants.contains { other in
            let otherValues = Self.optionValues(other)
            return other["id"] as? String != variantId && otherValues[primary] == parent && otherValues[secondary] == name
                && other["active"] as? Bool != false
        }
        if clash { return .failure(.nameTaken(name)) }

        values[secondary] = name
        variants[index]["optionValues"] = values
        var options = Self.rawOptions(product)
        if options.count > 1 {
            var list = (options[1]["values"] as? [String]) ?? []
            if !list.contains(name) {
                if let index = list.firstIndex(of: old) { list.insert(name, at: index + 1) } else { list.append(name) }
            }
            let stillUsed = variants.contains { Self.optionValues($0)[secondary] == old }
            if !stillUsed { list.removeAll { $0 == old } }
            options[1]["values"] = list
        }
        let assets = Self.rawAssets(product).map { raw -> [String: Any] in
            let photo = Self.photo(raw)
            guard photo.tags == [primary: parent, secondary: old] else { return raw }
            return Self.withTags(raw, [primary: parent, secondary: name], order: [primary, secondary])
        }
        return .success(["variants": variants, "options": options, "imageAssets": assets])
    }

    /// Deletes ONE sub-variation. Its own photos become its variation's photos (they're
    /// photos of that variation's item); its block order is dropped.
    func deletingSub(variantId: String) -> Result<[String: Any], EditError> {
        guard let primary, let secondary else { return .failure(.notFound) }
        var variants = Self.variants(product)
        guard let index = variants.firstIndex(where: { $0["id"] as? String == variantId }) else { return .failure(.notFound) }
        let values = Self.optionValues(variants[index])
        guard let parent = values[primary], let old = values[secondary] else { return .failure(.notFound) }
        variants.remove(at: index)
        var options = Self.rawOptions(product)
        if options.count > 1, !variants.contains(where: { Self.optionValues($0)[secondary] == old }) {
            options[1]["values"] = ((options[1]["values"] as? [String]) ?? []).filter { $0 != old }
        }
        let assets = Self.rawAssets(product).map { raw -> [String: Any] in
            guard Self.photo(raw).tags == [primary: parent, secondary: old] else { return raw }
            return Self.withTags(raw, [primary: parent], order: [primary])
        }
        var patch: [String: Any] = ["variants": variants, "options": options, "imageAssets": assets]
        patch.merge(settingOrder(variantId: variantId, blocks: nil)) { _, new in new }
        return .success(patch)
    }

    // MARK: Raw helpers

    private func retagging(selected: Set<String>, tags: [String: String]) -> [[String: Any]] {
        let order = [primary, secondary].compactMap { $0 }
        return Self.rawAssets(product).map { raw in
            let photo = Self.photo(raw)
            if selected.contains(photo.id) { return Self.withTags(raw, tags, order: order) }
            if photo.tags == tags { return Self.withTags(raw, [:], order: order) }
            return raw
        }
    }

    private static func withTags(_ raw: [String: Any], _ tags: [String: String], order: [String]) -> [String: Any] {
        var out = raw
        let keys = order.filter { tags[$0] != nil } + tags.keys.filter { !order.contains($0) }.sorted()
        out["variantTags"] = keys.map { ["optionName": $0, "value": tags[$0] ?? ""] }
        return out
    }

    private static func photo(_ raw: [String: Any]) -> VariationPhoto {
        let url = raw["url"] as? String ?? ""
        let id = (raw["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? url
        var tags: [String: String] = [:]
        for tag in (raw["variantTags"] as? [[String: Any]]) ?? [] {
            if let name = tag["optionName"] as? String, let value = tag["value"] as? String { tags[name] = value }
        }
        return VariationPhoto(id: id, url: url, tags: tags)
    }

    private static func rawAssets(_ product: [String: Any]) -> [[String: Any]] {
        ((product["imageAssets"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
    }

    private static func rawOptions(_ product: [String: Any]) -> [[String: Any]] {
        ((product["options"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
    }

    private static func options(_ product: [String: Any]) -> [(name: String, values: [String])] {
        rawOptions(product).compactMap { raw in
            guard let name = raw["name"] as? String, !name.isEmpty else { return nil }
            return (name, (raw["values"] as? [String]) ?? [])
        }
    }

    private static func variants(_ product: [String: Any]) -> [[String: Any]] {
        ((product["variants"] as? [Any]) ?? []).compactMap { $0 as? [String: Any] }
    }

    private static func optionValues(_ variant: [String: Any]) -> [String: String] {
        (variant["optionValues"] as? [String: String]) ?? [:]
    }

    private static func price(_ variant: [String: Any]) -> Double? {
        let value: Double? = switch variant["price"] {
        case let num as Double: num
        case let num as Int: Double(num)
        case let num as NSNumber: num.doubleValue
        default: nil
        }
        return value.flatMap { $0 > 0 ? $0 : nil }
    }
}
