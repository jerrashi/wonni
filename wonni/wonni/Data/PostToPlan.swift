//
//  PostToPlan.swift
//  wonni
//
//  The rules behind the "Post to" section (Views/PostToSection.swift, mock
//  https://claude.ai/artifact/RWG2rejvxo7fL2fo4nU1Wh v2, approved 2026-11-30):
//  a platform the listing is on (`platformsListed`) shows its status and a trash can;
//  any other platform shows a toggle. Mercari has no variations, so a listing with
//  sizes is on Mercari as one listing per size, each id stored on its variant
//  (`products/{id}.variants[i].crossPostListingIds.mercari`); a listing without sizes
//  keeps the id on the listing itself. Pure, so it is unit-tested (PostToPlanTests).
//

import Foundation

/// One size (variant) row: the Sizes section and the Mercari ID rows under Post to.
struct PostToSizeRow: Identifiable, Equatable {
    let variantId: String
    let label: String
    /// nil = follows the listing price.
    let price: Double?
    let mercariId: String?
    let mercariStatus: String?
    var id: String { variantId }

    var isOnMercari: Bool {
        !(mercariId ?? "").isEmpty || CrossPostPlan.countsAsPosted(mercariStatus)
    }
}

enum PostToPlan {

    // MARK: Reading

    /// Active variants of a product with at least two of them, in stored order, labelled
    /// by their option values in the product's option order ("Black / M"). Empty when the
    /// product has no sizes.
    static func sizeRows(product: [String: Any]) -> [PostToSizeRow] {
        let variants = (product["variants"] as? [[String: Any]]) ?? []
        guard variants.count >= 2 else { return [] }
        let optionOrder = ((product["options"] as? [[String: Any]]) ?? []).compactMap { $0["name"] as? String }
        return variants.compactMap { variant in
            guard let id = variant["id"] as? String, !id.isEmpty,
                  variant["active"] as? Bool != false else { return nil }
            let values = (variant["optionValues"] as? [String: String]) ?? [:]
            let ids = variant["crossPostListingIds"] as? [String: Any]
            let status = variant["crossPostStatus"] as? [String: Any]
            let mercariId = (ids?["mercari"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            return PostToSizeRow(
                variantId: id,
                label: label(values, order: optionOrder),
                price: number(variant["price"]).flatMap { $0 > 0 ? $0 : nil },
                mercariId: mercariId,
                mercariStatus: status?["mercari"] as? String
            )
        }
    }

    /// "Black / M": values in option order, then any option the product doesn't list.
    static func label(_ values: [String: String], order: [String]) -> String {
        let known = order.compactMap { values[$0] }
        let rest = values.filter { !order.contains($0.key) }.sorted { $0.key < $1.key }.map(\.value)
        let parts = known + rest
        return parts.isEmpty ? "Default" : parts.joined(separator: " / ")
    }

    /// Platforms the listing is on: posted or in progress. "failed" and "deleted" are not,
    /// so they show a toggle again (turning it on retries / re-posts).
    static func listedPlatforms(
        listingStatus: [String: String],
        listingMercariId: String?,
        sizes: [PostToSizeRow]
    ) -> Set<String> {
        var out = Set(listingStatus.filter { CrossPostPlan.countsAsPosted($0.value) }.keys)
        if !(listingMercariId ?? "").isEmpty || sizes.contains(where: \.isOnMercari) {
            out.insert("mercari")
        } else {
            out.remove("mercari")
        }
        return out
    }

    /// How many Mercari listings this listing has: one per size on Mercari, or 1.
    static func mercariLiveCount(listingMercariId: String?, sizes: [PostToSizeRow]) -> Int {
        let perSize = sizes.filter(\.isOnMercari).count
        if perSize > 0 { return perSize }
        return (listingMercariId ?? "").isEmpty ? 0 : 1
    }

    /// The Mercari listings removing this listing from Mercari has to deactivate or delete.
    static func mercariTargets(listingMercariId: String?, sizes: [PostToSizeRow]) -> [MercariRemovalTarget] {
        var out = sizes.compactMap { row in
            row.mercariId.map { MercariRemovalTarget(variantId: row.variantId, label: row.label, mercariId: $0) }
        }
        if let id = listingMercariId, !id.isEmpty, !out.contains(where: { $0.mercariId == id }) {
            out.insert(MercariRemovalTarget(variantId: nil, label: nil, mercariId: id), at: 0)
        }
        return out
    }

    // MARK: Writing

    /// `variants` with the Mercari id of each listed variant set (non-empty) or removed
    /// (nil). Only the Mercari keys change; every other field on every variant stays as
    /// stored (whole-array write — never a dotted `variants.N.x` path). nil when nothing
    /// changed.
    static func variantsSettingMercari(_ variants: [[String: Any]], ids: [String: String?]) -> [[String: Any]]? {
        var changed = false
        let out = variants.map { variant -> [String: Any] in
            guard let id = variant["id"] as? String, let entry = ids[id] else { return variant }
            var next = variant
            var listingIds = (variant["crossPostListingIds"] as? [String: Any]) ?? [:]
            var status = (variant["crossPostStatus"] as? [String: Any]) ?? [:]
            if let mercariId = entry, !mercariId.isEmpty {
                listingIds["mercari"] = mercariId
                status["mercari"] = "posted"
                next["mercariUrl"] = "https://www.mercari.com/us/item/\(mercariId)/"
            } else {
                listingIds.removeValue(forKey: "mercari")
                status.removeValue(forKey: "mercari")
                next.removeValue(forKey: "mercariUrl")
                next.removeValue(forKey: "pendingMercariDeactivation")
                next.removeValue(forKey: "pendingMercariRelist")
            }
            next["crossPostListingIds"] = listingIds
            next["crossPostStatus"] = status
            if !NSDictionary(dictionary: next).isEqual(to: variant) { changed = true }
            return next
        }
        return changed ? out : nil
    }

    /// Every variant's Mercari id removed (the trash can on Mercari removes every size).
    static func variantsClearingMercari(_ variants: [[String: Any]]) -> [[String: Any]]? {
        let ids = variants.compactMap { $0["id"] as? String }
        return variantsSettingMercari(variants, ids: Dictionary(uniqueKeysWithValues: ids.map { ($0, String?.none) }))
    }

    /// A Mercari item id ("m" + digits) from a pasted listing URL or a bare id.
    static func parseMercariItemId(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: #"/item/(m[A-Za-z0-9]+)"#, options: .regularExpression) {
            return String(trimmed[range]).replacingOccurrences(of: "/item/", with: "")
        }
        if let range = trimmed.range(of: #"\bm\d{6,}\b"#, options: .regularExpression) {
            return String(trimmed[range])
        }
        return nil
    }

    // MARK: Copy

    static func displayName(_ platform: String) -> String {
        switch platform {
        case "ebay": return "eBay"
        case "etsy": return "Etsy"
        case "tiktok": return "TikTok Shop"
        case "mercari": return "Mercari"
        case "facebook": return "Facebook Marketplace"
        default: return platform.capitalized
        }
    }

    /// The trash can's confirm title and button: Mercari follows the account's
    /// deactivate/delete setting, everything else is "Remove".
    static func removeConfirmTitle(platform: String, mercariCount: Int, action: MercariSoldOutAction) -> String {
        guard platform == "mercari" else { return "Remove from \(displayName(platform))?" }
        let verb = action == .delete ? "Delete" : "Deactivate"
        return mercariCount > 1 ? "\(verb) \(mercariCount) Mercari listings?" : "\(verb) on Mercari?"
    }

    static func removeConfirmButton(platform: String, action: MercariSoldOutAction) -> String {
        guard platform == "mercari" else { return "Remove" }
        return action == .delete ? "Delete" : "Deactivate"
    }

    /// The confirm's one line: what goes. Sizes all go together.
    static func removeConfirmMessage(platform: String, sizeCount: Int) -> String? {
        if platform == "facebook" { return "Unlinks it here. Remove it on Facebook yourself." }
        guard sizeCount > 1 else { return nil }
        return platform == "mercari" ? "All sizes" : "All \(sizeCount) sizes"
    }

    private static func number(_ value: Any?) -> Double? {
        if let num = value as? Double { return num }
        if let num = value as? Int { return Double(num) }
        if let num = value as? NSNumber { return num.doubleValue }
        return nil
    }
}

/// One Mercari listing to deactivate or delete. `variantId` nil = the listing-level id.
struct MercariRemovalTarget: Equatable, Codable {
    let variantId: String?
    let label: String?
    let mercariId: String
}
