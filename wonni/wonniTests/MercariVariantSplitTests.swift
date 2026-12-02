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
        // Variation photos first, then product photos (VariationPhotos.defaultOrder).
        XCTAssertEqual(targets?.first?.photoPaths, ["m-only", "shared"])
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

// MARK: - Variation photos (VariationPhotos)

final class VariationPhotosTests: XCTestCase {

    private func tags(_ pairs: [(String, String)]) -> [[String: String]] {
        pairs.map { ["optionName": $0.0, "value": $0.1] }
    }

    /// Member · Size, Minji / Hanni × S / M; P1-P2 product, A1 Minji, B1 Hanni, BS Hanni/S.
    private func product(order: [String: Any]? = nil) -> [String: Any] {
        var p: [String: Any] = [
            "options": [["id": "o1", "name": "Member", "values": ["Minji", "Hanni"]],
                        ["id": "o2", "name": "Size", "values": ["S", "M"]]],
            "variants": [
                ["id": "ms", "optionValues": ["Member": "Minji", "Size": "S"], "active": true, "ebayOfferId": "keep"],
                ["id": "mm", "optionValues": ["Member": "Minji", "Size": "M"], "active": true],
                ["id": "hs", "optionValues": ["Member": "Hanni", "Size": "S"], "active": true, "price": 30.0],
                ["id": "hm", "optionValues": ["Member": "Hanni", "Size": "M"], "active": true],
            ],
            "imageAssets": [
                ["id": "P1", "url": "p1", "width": 1200],
                ["id": "A1", "url": "a1", "variantTags": tags([("Member", "Minji")])],
                ["id": "B1", "url": "b1", "variantTags": tags([("Member", "Hanni")])],
                ["id": "BS", "url": "bs", "variantTags": tags([("Member", "Hanni"), ("Size", "S")])],
                ["id": "P2", "url": "p2"],
            ],
        ]
        if let order { p["variantPhotoOrder"] = order }
        return p
    }

    func testBlocksAreGenericOverOptionNames() {
        let model = VariationPhotos(product: product())
        XCTAssertEqual(model.primary, "Member")
        XCTAssertEqual(model.secondary, "Size")
        XCTAssertEqual(model.productPhotos.map(\.id), ["P1", "P2"])
        XCTAssertEqual(model.variationPhotos("Hanni").map(\.id), ["B1"])
        XCTAssertEqual(model.subPhotos(["Member": "Hanni", "Size": "S"]).map(\.id), ["BS"])
        XCTAssertEqual(model.subPhotos(["Member": "Minji", "Size": "S"]).map(\.id), [])
    }

    func testDefaultListingOrderIsSubThenVariationThenProduct() {
        let model = VariationPhotos(product: product())
        let urls = model.listingPhotos(variantId: "hs", values: ["Member": "Hanni", "Size": "S"]).map(\.url)
        XCTAssertEqual(urls, ["bs", "b1", "p1", "p2"])
    }

    func testCustomOrderAndDroppedBlocks() {
        let model = VariationPhotos(product: product(order: ["hs": ["product", "sub"]]))
        XCTAssertEqual(model.listingPhotos(variantId: "hs", values: ["Member": "Hanni", "Size": "S"]).map(\.url),
                       ["p1", "p2", "bs"])
        XCTAssertEqual(model.blocks(variantId: "hm"), VariationPhotos.defaultOrder)
    }

    /// v12.5: one Mercari photo order for the whole product (Manage variations › Mercari
    /// photos); the old per-size `variantPhotoOrder` is no longer read.
    func testMercariSplitUsesTheProductsMercariOrder() {
        var doc = product(order: ["hm": ["var"]])
        doc[VariationsEditor.mercariOrderField] = ["p2", "var", "sub"]
        doc[VariationsEditor.mercariExcludedField] = ["p1"]
        let targets = MercariVariantSplit.targets(product: doc, baseTitle: "Tee", basePrice: 20, pathFromURL: { $0 })
        let byId = Dictionary(uniqueKeysWithValues: (targets ?? []).map { ($0.variantId, $0.photoPaths ?? []) })
        XCTAssertEqual(byId["hs"], ["p2", "b1", "bs"])
        XCTAssertEqual(byId["hm"], ["p2", "b1"])
        XCTAssertEqual(byId["ms"], ["p2", "a1"])
    }

    func testMercariSplitPriceFollowsTheVariation() {
        var doc = product()
        doc["variationPrices"] = ["Minji": 25.0]
        let targets = MercariVariantSplit.targets(product: doc, baseTitle: "Tee", basePrice: 20, pathFromURL: { $0 })
        let byId = Dictionary(uniqueKeysWithValues: (targets ?? []).map { ($0.variantId, $0.price) })
        XCTAssertEqual(byId["ms"], 25)
        XCTAssertEqual(byId["hs"], 30, "own price wins")
        XCTAssertEqual(byId["hm"], 20, "no variation price: the listing price")
    }

    func testSettingVariationPhotosMovesAndReleasesAndKeepsOtherFields() {
        let model = VariationPhotos(product: product())
        let assets = model.settingVariationPhotos("Minji", selected: ["P1", "B1"])["imageAssets"] as? [[String: Any]] ?? []
        let after = VariationPhotos(product: ["options": product()["options"]!, "imageAssets": assets])
        XCTAssertEqual(after.variationPhotos("Minji").map(\.id), ["P1", "B1"])
        XCTAssertEqual(after.productPhotos.map(\.id), ["A1", "P2"])   // A1 unselected → back to Product
        XCTAssertEqual(after.variationPhotos("Hanni").map(\.id), [])
        XCTAssertEqual(assets.first?["width"] as? Int, 1200)            // untouched fields survive
    }

    func testSettingSubPhotos() {
        let model = VariationPhotos(product: product())
        let assets = model.settingSubPhotos(values: ["Member": "Minji", "Size": "M"], selected: ["P2"])["imageAssets"]
        let after = VariationPhotos(product: ["options": product()["options"]!, "imageAssets": assets!])
        XCTAssertEqual(after.subPhotos(["Member": "Minji", "Size": "M"]).map(\.id), ["P2"])
        XCTAssertEqual(after.subPhotos(["Member": "Hanni", "Size": "S"]).map(\.id), ["BS"])
    }

    func testOrderPatchDropsDefaultAndKeepsOthers() {
        let model = VariationPhotos(product: product(order: ["ms": ["product"], "hs": ["sub"]]))
        let map = model.settingOrder(variantId: "hs", blocks: VariationPhotos.defaultOrder)["variantPhotoOrder"] as? [String: [String]]
        XCTAssertEqual(map, ["ms": ["product"]])
    }

    func testRenameTouchesOnlyThatSubVariation() throws {
        let patch = try VariationPhotos(product: product()).renamingSub(variantId: "hs", to: " Small ").get()
        let variants = patch["variants"] as? [[String: Any]] ?? []
        XCTAssertEqual(variants.first { $0["id"] as? String == "hs" }?["optionValues"] as? [String: String],
                       ["Member": "Hanni", "Size": "Small"])
        XCTAssertEqual(variants.first { $0["id"] as? String == "ms" }?["optionValues"] as? [String: String],
                       ["Member": "Minji", "Size": "S"])
        XCTAssertEqual(variants.first { $0["id"] as? String == "ms" }?["ebayOfferId"] as? String, "keep")
        let options = patch["options"] as? [[String: Any]] ?? []
        XCTAssertEqual(options[1]["values"] as? [String], ["S", "Small", "M"])   // Minji still uses S
        let after = VariationPhotos(product: patch)
        XCTAssertEqual(after.subPhotos(["Member": "Hanni", "Size": "Small"]).map(\.id), ["BS"])
    }

    func testRenameRefusesEmptyAndTakenNames() {
        let model = VariationPhotos(product: product())
        XCTAssertEqual(model.renamingSub(variantId: "hs", to: "  ").failure, .emptyName)
        XCTAssertEqual(model.renamingSub(variantId: "hs", to: "M").failure, .nameTaken("M"))
    }

    func testDeleteMovesOwnPhotosToVariationAndDropsOrder() throws {
        let patch = try VariationPhotos(product: product(order: ["hs": ["sub"]])).deletingSub(variantId: "hs").get()
        XCTAssertEqual((patch["variants"] as? [[String: Any]])?.compactMap { $0["id"] as? String }, ["ms", "mm", "hm"])
        XCTAssertEqual((patch["options"] as? [[String: Any]])?[1]["values"] as? [String], ["S", "M"])
        XCTAssertEqual(patch["variantPhotoOrder"] as? [String: [String]], [:])
        let after = VariationPhotos(product: patch)
        XCTAssertEqual(after.variationPhotos("Hanni").map(\.id), ["B1", "BS"])
    }

    func testVariationOrderIsTheDefaultForItsSizes() {
        let model = VariationPhotos(product: product(order: [VariationPhotos.variationKey("Hanni"): ["product", "var"],
                                                             "hm": ["sub"]]))
        XCTAssertEqual(model.listingPhotos(variantId: "hs", values: ["Member": "Hanni", "Size": "S"]).map(\.url),
                       ["p1", "p2", "b1"])
        XCTAssertEqual(model.blocks(variantId: "hm", variation: "Hanni"), [.sub])
        XCTAssertEqual(model.blocks(variantId: "ms", variation: "Minji"), VariationPhotos.defaultOrder)
    }

    func testOneOptionOrderHasNoSubBlockAndKeysByVariant() {
        let p: [String: Any] = [
            "options": [["id": "o", "name": "Size", "values": ["M", "L"]]],
            "variants": [["id": "a", "optionValues": ["Size": "M"]], ["id": "b", "optionValues": ["Size": "L"]]],
            "variantPhotoOrder": ["a": ["product", "var"]],
        ]
        let model = VariationPhotos(product: p)
        XCTAssertEqual(model.allBlocks, [.variation, .product])
        let groups = model.groups()
        XCTAssertEqual(model.variationBlocks(groups[0]), [.product, .variation])
        XCTAssertEqual(model.variationOrderKey(groups[1]), "b")
        XCTAssertEqual(model.variationBlocks(groups[1]), [.variation, .product])
    }

    func testAddingPhotosAppendsToEveryPhotoListTagged() {
        var p = product()
        p["images"] = ["p1", "a1", "b1", "bs", "p2"]
        let patch = VariationPhotos(product: p).addingPhotos(urls: ["new"], tags: ["Member": "Minji", "Size": "M"])
        XCTAssertEqual(patch["images"] as? [String], ["p1", "a1", "b1", "bs", "p2", "new"])
        XCTAssertEqual(patch["listingImages"] as? [String], ["p1", "a1", "b1", "bs", "p2", "new"])
        let after = VariationPhotos(product: ["options": p["options"]!, "imageAssets": patch["imageAssets"]!])
        XCTAssertEqual(after.subPhotos(["Member": "Minji", "Size": "M"]).map(\.url), ["new"])
        XCTAssertEqual(after.photos.count, 6)
    }

    func testReleasingPhotoMakesItAProductPhoto() {
        let patch = VariationPhotos(product: product()).releasingPhoto(id: "B1")
        let after = VariationPhotos(product: ["options": product()["options"]!, "imageAssets": patch["imageAssets"]!])
        XCTAssertEqual(after.productPhotos.map(\.id), ["P1", "B1", "P2"])
    }

    func testGroupsFollowOptionOrder() {
        let groups = VariationPhotos(product: product()).groups()
        XCTAssertEqual(groups.map(\.value), ["Minji", "Hanni"])
        XCTAssertEqual(groups[1].subs.map(\.name), ["S", "M"])
        XCTAssertEqual(groups[1].subs[0].price, 30)
    }

    func testOneOptionProductHasVariationRowsOnly() {
        let p: [String: Any] = [
            "options": [["id": "o", "name": "Size", "values": ["M", "L"]]],
            "variants": [["id": "a", "optionValues": ["Size": "M"]], ["id": "b", "optionValues": ["Size": "L"]]],
        ]
        let groups = VariationPhotos(product: p).groups()
        XCTAssertEqual(groups.map(\.variantId), ["a", "b"])
        XCTAssertTrue(groups.allSatisfy { $0.subs.isEmpty })
    }
}

private extension Result {
    var failure: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
