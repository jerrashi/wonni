//
//  MercariVariantSplit.swift
//  wonni
//
//  Mercari has no variations: a product with sizes posts as one Mercari listing per
//  active variant ("Hoodie - M", "Hoodie - L"), each recorded on its own variant
//  (CrossPostJob.variantProductId / variantId). Before 2026-11-29 every publish and
//  cross-post path built ONE job per product, so only one listing posted; the per-variant
//  queue (VariantMercariPostQueue) was never presented anywhere.
//
//  Reads the raw products/{id} dict, not the generated ProductDoc: ProductDoc's Variant
//  requires fields (crossPostListingIds, quantity) that web-imported variants can lack,
//  and a failed decode would quietly fall back to posting one listing again.
//

import Foundation

enum MercariVariantSplit {

    /// One Mercari listing to post for one variant.
    struct Target: Equatable {
        let variantId: String
        let title: String
        let price: Double
        /// Storage paths for this variant's photos (shared + its own), nil = use the job's.
        let photoPaths: [String]?
        /// The value of the variant's size option ("Size", "Sizes", "Shoe size"…), if any.
        var size: String?
    }

    /// The listings to post for `product`, or nil when it posts as one listing (no
    /// variants, or a single one). An empty array means every variant is already on
    /// Mercari (or out of stock), so nothing should post.
    static func targets(
        product: [String: Any],
        baseTitle: String,
        basePrice: Double,
        pathFromURL: (String) -> String? = { _ in nil }
    ) -> [Target]? {
        let variants = (product["variants"] as? [[String: Any]]) ?? []
        guard variants.count >= 2 else { return nil }
        let perVariantQuantity = product["quantityVariesByVariant"] as? Bool == true
        let assets = imageAssets(product["imageAssets"])

        var out: [Target] = []
        for variant in variants {
            guard let id = variant["id"] as? String, !id.isEmpty else { continue }
            if variant["active"] as? Bool == false { continue }
            if isOnMercari(variant) { continue }
            if perVariantQuantity, (number(variant["quantity"]) ?? 1) <= 0 { continue }

            let values = (variant["optionValues"] as? [String: String]) ?? [:]
            let suffix = values.sorted { $0.key < $1.key }.map(\.value).joined(separator: " ")
            let title = String((suffix.isEmpty ? baseTitle : "\(baseTitle) - \(suffix)").prefix(80))
            let price = number(variant["price"]).flatMap { $0 > 0 ? $0 : nil } ?? basePrice
            out.append(Target(variantId: id, title: title, price: price,
                              photoPaths: photoPaths(values: values, assets: assets, pathFromURL: pathFromURL),
                              size: sizeValue(values)))
        }
        return out
    }

    /// The size option's value: an option whose name says "size".
    static func sizeValue(_ values: [String: String]) -> String? {
        values.first { $0.key.lowercased().contains("size") }?.value
    }

    /// A variant already posted (or being posted) to Mercari is never posted again.
    static func isOnMercari(_ variant: [String: Any]) -> Bool {
        let status = (variant["crossPostStatus"] as? [String: Any])?["mercari"] as? String
        if CrossPostPlan.countsAsPosted(status) { return true }
        let id = (variant["crossPostListingIds"] as? [String: Any])?["mercari"] as? String
        return !(id ?? "").isEmpty
    }

    /// Shared (untagged) photos, then this variant's tagged ones — the same rule as
    /// VariantLogic.resolvedMercariPhotoURLs. nil when the product has no tagged photos,
    /// so the job keeps the listing's own photo order.
    private static func photoPaths(values: [String: String], assets: [ProductImageAsset],
                                   pathFromURL: (String) -> String?) -> [String]? {
        guard assets.contains(where: { !($0.variantTags ?? []).isEmpty }) else { return nil }
        let shared = assets.filter { ($0.variantTags ?? []).isEmpty }
        let own = assets.filter { asset in
            guard let tags = asset.variantTags, !tags.isEmpty else { return false }
            return tags.allSatisfy { values[$0.optionName] == $0.value }
        }
        var seen = Set<String>()
        let paths = (shared + own).compactMap { asset -> String? in
            guard seen.insert(asset.url).inserted else { return nil }
            return pathFromURL(asset.url)
        }
        return paths.isEmpty ? nil : paths
    }

    private static func imageAssets(_ raw: Any?) -> [ProductImageAsset] {
        guard let raw = raw as? [[String: Any]],
              let data = try? JSONSerialization.data(withJSONObject: raw) else { return [] }
        return (try? JSONDecoder().decode([ProductImageAsset].self, from: data)) ?? []
    }

    private static func number(_ value: Any?) -> Double? {
        if let num = value as? Double { return num }
        if let num = value as? Int { return Double(num) }
        if let num = value as? NSNumber { return num.doubleValue }
        return nil
    }
}

extension CrossPostJob {
    /// This job for one variant: its title, price and photos, recorded on the variant.
    func forVariant(_ target: MercariVariantSplit.Target, productId: String) -> CrossPostJob {
        CrossPostJob(
            platform: platform,
            title: target.title,
            description: description,
            price: target.price,
            photoFirebasePaths: target.photoPaths ?? photoFirebasePaths,
            buyerPaysShipping: buyerPaysShipping,
            condition: condition,
            suggestedCategory: suggestedCategory,
            suggestedBrand: suggestedBrand,
            weightLbs: weightLbs,
            lengthIn: lengthIn,
            widthIn: widthIn,
            heightIn: heightIn,
            variantProductId: productId,
            variantId: target.variantId,
            smartPricing: smartPricing
        ).withMercariSize(target.size)
    }

    /// A copy with `mercariSize` set (it is not an init parameter).
    func withMercariSize(_ size: String?) -> CrossPostJob {
        var job = self
        job.mercariSize = size
        return job
    }
}

extension UploadManager {
    /// Every Mercari job for a product with sizes becomes one job per variant still to
    /// post; other jobs pass through. A product that can't be read posts as before.
    static func expandingMercariVariants(_ jobs: [CrossPostJob]) async -> [CrossPostJob] {
        var out: [CrossPostJob] = []
        for job in jobs {
            guard job.platform == "mercari", job.variantId == nil, let productId = job.listingId,
                  let product = try? await ProductRepository.shared.fetchProduct(productId: productId),
                  let targets = MercariVariantSplit.targets(
                    product: product, baseTitle: job.title, basePrice: job.price,
                    pathFromURL: { StorageService.shared.path(fromPublicURL: $0) ?? ($0.hasPrefix("http") ? nil : $0) }
                  )
            else {
                out.append(job)
                continue
            }
            out.append(contentsOf: targets.map { job.forVariant($0, productId: productId) })
        }
        return out
    }
}
