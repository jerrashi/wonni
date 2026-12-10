import Foundation
import FirebaseFunctions

/// The product operations (functions/contracts/product_ops.js), the same calls the
/// web makes. The app collects input its own way, calls one of these, and shows the
/// shared result envelope the same way the web does (`web/src/lib/productOps.js`
/// `summarizeOutcome`, same wording; change both together).
enum ProductOps {
    /// One line for the save status. `detail` = every reason, for an alert.
    struct Summary: Equatable, Sendable {
        let text: String
        let isError: Bool
        let detail: String
    }

    /// Save edits to products/{id}; the server pushes them to every live marketplace.
    static func update(productId: String, fields: [String: Any]) async throws -> ProductUpdateResponse {
        try await callProductUpdate(productId: productId, fields: fields)
    }

    static func summarize(_ result: ProductUpdateResponse) -> Summary {
        let order = ["ebay", "etsy", "tiktok", "mercari"]
        let platforms = result.platforms.sorted {
            (order.firstIndex(of: $0.key) ?? 99, $0.key) < (order.firstIndex(of: $1.key) ?? 99, $1.key)
        }
        func ids(_ state: PlatformOutcomeState) -> [String] { platforms.filter { $0.value.state == state }.map(\.key) }
        func names(_ ids: [String]) -> String { ids.map { PlatformBrand.shortName($0) }.joined(separator: ", ") }
        let detail = (platforms.compactMap { entry in entry.value.message.map { "\(PlatformBrand.shortName(entry.key)): \($0)" } }
            + result.warnings).joined(separator: "\n")

        if let warning = result.warnings.first {
            return Summary(text: "Saved · \(warning)", isError: true, detail: detail)
        }
        let notUpdated = ids(.failed) + ids(.skipped)
        if !notUpdated.isEmpty {
            return Summary(text: "Saved · \(names(notUpdated)) not updated", isError: true, detail: detail)
        }
        var parts = ["Saved"]
        if !ids(.updated).isEmpty { parts.append("\(names(ids(.updated))) updated") }
        if !ids(.needsClient).isEmpty { parts.append("update \(names(ids(.needsClient))) yourself") }
        return Summary(text: parts.joined(separator: " · "), isError: false, detail: detail)
    }
}

/// Nonisolated so the non-Sendable `HTTPSCallableResult` never crosses an actor
/// boundary (see `callCloudFunction`); only the decoded Sendable response leaves.
func callProductUpdate(productId: String, fields: [String: Any]) async throws -> ProductUpdateResponse {
    let callable = Functions.functions().httpsCallable("productUpdate")
    callable.timeoutInterval = 300 // waits for every marketplace push
    let result = try await callable.call(["productId": productId, "fields": fields])
    let json = try JSONSerialization.data(withJSONObject: result.data)
    return try ProductUpdateResponse(data: json)
}
