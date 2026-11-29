//
//  MercariVariantSplitTests.swift
//  wonniTests
//
//  One Mercari listing per size (MercariVariantSplit) and the raw one-variant write
//  that records it (ProductRepository.applyingVariantTransform).
//

import XCTest
@testable import wonni

final class MercariVariantSplitTests: XCTestCase {

    private func variant(_ id: String, size: String, extra: [String: Any] = [:]) -> [String: Any] {
        ["id": id, "optionValues": ["Size": size], "active": true].merging(extra) { _, new in new }
    }

    func testOneListingPerActiveSize() {
        let product: [String: Any] = ["variants": [
            variant("a", size: "M"), variant("b", size: "L", extra: ["price": 30.0]),
            variant("c", size: "XL", extra: ["active": false]),
        ]]
        let targets = MercariVariantSplit.targets(product: product, baseTitle: "Hoodie", basePrice: 25)
        XCTAssertEqual(targets?.map(\.title), ["Hoodie - M", "Hoodie - L"])
        XCTAssertEqual(targets?.map(\.price), [25, 30])
    }

    func testPlainProductPostsAsOne() {
        XCTAssertNil(MercariVariantSplit.targets(product: [:], baseTitle: "Tee", basePrice: 10))
        XCTAssertNil(MercariVariantSplit.targets(product: ["variants": [variant("a", size: "M")]], baseTitle: "Tee", basePrice: 10))
    }

    func testSkipsSizesAlreadyOnMercariAndOutOfStock() {
        let product: [String: Any] = [
            "quantityVariesByVariant": true,
            "variants": [
                variant("a", size: "M", extra: ["crossPostStatus": ["mercari": "posted"], "quantity": 2]),
                variant("b", size: "L", extra: ["crossPostListingIds": ["mercari": "m123"], "quantity": 2]),
                variant("c", size: "XL", extra: ["quantity": 0]),
                variant("d", size: "S", extra: ["quantity": 1]),
            ],
        ]
        XCTAssertEqual(MercariVariantSplit.targets(product: product, baseTitle: "Hoodie", basePrice: 25)?.map(\.variantId), ["d"])
    }

    func testSharedQuantityIgnoresVariantCounts() {
        let product: [String: Any] = ["variants": [variant("a", size: "M", extra: ["quantity": 0]), variant("b", size: "L")]]
        XCTAssertEqual(MercariVariantSplit.targets(product: product, baseTitle: "Hoodie", basePrice: 25)?.count, 2)
    }

    func testTaggedPhotosPerSize() {
        let product: [String: Any] = [
            "variants": [variant("a", size: "M"), variant("b", size: "L")],
            "imageAssets": [
                ["id": "1", "url": "shared"],
                ["id": "2", "url": "m-only", "variantTags": [["optionName": "Size", "value": "M"]]],
            ],
        ]
        let targets = MercariVariantSplit.targets(product: product, baseTitle: "Hoodie", basePrice: 25, pathFromURL: { $0 })
        XCTAssertEqual(targets?.first?.photoPaths, ["shared", "m-only"])
        XCTAssertEqual(targets?.last?.photoPaths, ["shared"])
    }

    // MARK: applyingVariantTransform

    func testRecordingMercariKeepsNonContractFields() throws {
        let raw: [String: Any] = [
            "id": "a", "optionValues": ["Size": "M"], "active": true, "quantity": 1,
            "crossPostListingIds": ["ebay": "1"], "crossPostStatus": ["ebay": "active"],
            "ebayOfferId": "offer-9", "ebayVariantSku": "SKU9",
        ]
        let out = try XCTUnwrap(ProductRepository.applyingVariantTransform(to: raw) { $0.withMercariListing(id: "m55", status: "posted") })
        XCTAssertEqual(out["ebayOfferId"] as? String, "offer-9")
        XCTAssertEqual(out["ebayVariantSku"] as? String, "SKU9")
        XCTAssertEqual((out["crossPostListingIds"] as? [String: Any])?["mercari"] as? String, "m55")
        XCTAssertEqual((out["crossPostListingIds"] as? [String: Any])?["ebay"] as? String, "1")
        XCTAssertEqual((out["crossPostStatus"] as? [String: Any])?["mercari"] as? String, "posted")
    }

    func testWebImportedVariantMissingFieldsStillWritesOnlyTheChange() throws {
        let raw: [String: Any] = ["id": "a", "optionValues": ["Size": "M"], "sourceStock": true]
        let out = try XCTUnwrap(ProductRepository.applyingVariantTransform(to: raw) { $0.withMercariStatus("pending") })
        XCTAssertNil(out["quantity"], "a filled-in default must not be written")
        XCTAssertNil(out["active"])
        XCTAssertEqual(out["sourceStock"] as? Bool, true)
        XCTAssertEqual((out["crossPostStatus"] as? [String: Any])?["mercari"] as? String, "pending")
    }

    func testClearingAFlagRemovesIt() throws {
        let raw: [String: Any] = ["id": "a", "optionValues": [:] as [String: String], "active": true, "quantity": 0,
                                  "crossPostListingIds": [:] as [String: Any], "crossPostStatus": [:] as [String: Any],
                                  "pendingMercariDeactivation": true]
        let out = try XCTUnwrap(ProductRepository.applyingVariantTransform(to: raw) { $0.clearingPendingMercariDeactivation() })
        XCTAssertNil(out["pendingMercariDeactivation"])
    }
}
