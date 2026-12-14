//
//  VariationsEditorTests.swift
//  wonniTests
//
//  Manage variations rules (Data/VariationsEditor.swift), checked against the user's two
//  real listings: a merch MENU (Hoodie S/M/L + Keychain with no size) and a GRID
//  (T-shirt, Hanni/Hyein × S/M/L).
//

import XCTest
@testable import wonni

final class VariationsEditorTests: XCTestCase {

    private func variant(_ id: String, _ values: [String: String], price: Double? = nil, quantity: Int = 3,
                         extra: [String: Any] = [:]) -> [String: Any] {
        var raw: [String: Any] = ["id": id, "active": true, "optionValues": values, "quantity": quantity, "sku": id]
        if let price { raw["price"] = price }
        return raw.merging(extra) { _, new in new }
    }

    private func menu() -> [String: Any] {
        [
            "listingPrice": 30.0,
            "options": [["name": "Item", "values": ["Hoodie", "Keychain"]], ["name": "Size", "values": ["S", "M", "L"]]],
            "variants": [
                variant("hs", ["Item": "Hoodie", "Size": "S"], extra: ["ebayOfferId": "OFF-1"]),
                variant("hm", ["Item": "Hoodie", "Size": "M"]),
                variant("hl", ["Item": "Hoodie", "Size": "L"], price: 58),
                variant("k", ["Item": "Keychain"], quantity: 5)
            ],
            "variationPrices": ["Hoodie": 55.0]
        ]
    }

    private func grid() -> [String: Any] {
        let variants = ["Hanni", "Hyein"].flatMap { member in
            ["S", "M", "L"].map { size in variant("\(member)\(size)", ["Member": member, "Size": size], quantity: 2) }
        }
        return [
            "listingPrice": 30.0,
            "quantityVariesByVariant": true,
            "options": [["name": "Member", "values": ["Hanni", "Hyein"]], ["name": "Size", "values": ["S", "M", "L"]]],
            "variants": variants
        ]
    }

    private func failure(_ result: Result<[String: Any], VariationsEditor.EditError>) -> VariationsEditor.EditError? {
        if case .failure(let error) = result { return error }
        return nil
    }

    private func merged(_ product: [String: Any], _ patch: [String: Any]) -> [String: Any] {
        product.merging(patch) { _, new in new }
    }

    // MARK: Shape

    func testShape() {
        XCTAssertEqual(VariationsEditor(product: menu()).shape, .menu)
        XCTAssertEqual(VariationsEditor(product: grid()).shape, .grid)
    }

    func testRowsGroupSizesUnderTheirVariation() {
        let rows = VariationsEditor(product: menu()).rows()
        XCTAssertEqual(rows.map(\.value), ["Hoodie", "Keychain"])
        XCTAssertEqual(rows[0].subs.map(\.name), ["S", "M", "L"])
        XCTAssertEqual(rows[0].price, 55)
        XCTAssertEqual(rows[0].quantity, 9, "sizes vary: the variation shows their total")
        XCTAssertEqual(rows[1].variantId, "k")
        XCTAssertEqual(rows[1].quantity, 5)
    }

    // MARK: Price

    func testPriceChainOwnThenVariationThenListing() {
        let editor = VariationsEditor(product: menu())
        let variants = VariationPhotos.variants(menu())
        XCTAssertEqual(variants.map { editor.price(of: $0) }, [55, 55, 58, 30])
    }

    func testSubPricesOffIgnoresAnOwnPrice() {
        var product = menu()
        product["priceVariesBySubVariation"] = false
        let editor = VariationsEditor(product: product)
        XCTAssertEqual(editor.price(of: VariationPhotos.variants(product)[2]), 55)
    }

    func testSettingASizesPriceToItsVariationsMeansFollow() {
        let editor = VariationsEditor(product: menu())
        let patch = editor.settingSubPrice(variantId: "hl", 55)
        let saved = (patch["variants"] as? [[String: Any]])?[2]
        XCTAssertTrue(saved?["price"] is NSNull)
    }

    func testAVariationWithNoSizesDropsItsOwnPriceForTheVariationPrice() {
        var product = menu()
        var variants = VariationPhotos.variants(product)
        variants[3]["price"] = 9.0
        product["variants"] = variants
        let patch = VariationsEditor(product: product).settingVariationPrice("Keychain", 12)
        XCTAssertEqual((patch["variationPrices"] as? [String: Any])?["Keychain"] as? Double, 12)
        XCTAssertTrue((patch["variants"] as? [[String: Any]])?[3]["price"] is NSNull)
    }

    // MARK: Quantity

    func testPoolingSetsEverySizeToItsVariationsTotal() {
        var product = grid()
        var variants = VariationPhotos.variants(product)
        variants[0]["quantity"] = 1
        product["variants"] = variants
        let patch = VariationsEditor(product: product).setting(.subQuantity, false)
        XCTAssertEqual(patch["quantityVariesBySubVariation"] as? Bool, false)
        let quantities = (patch["variants"] as? [[String: Any]])?.map { $0["quantity"] as? Int }
        XCTAssertEqual(quantities, [5, 5, 5, 6, 6, 6])
        let pooled = VariationsEditor(product: merged(product, patch))
        XCTAssertTrue(pooled.pooled)
        XCTAssertEqual(pooled.rows().map(\.quantity), [5, 6], "pooled: the variation shows the one number")
    }

    func testPooledVariationQuantityMovesEverySize() {
        var product = grid()
        product["quantityVariesBySubVariation"] = false
        let patch = VariationsEditor(product: product).settingVariationQuantity("Hyein", 4)
        XCTAssertEqual((patch["variants"] as? [[String: Any]])?.map { $0["quantity"] as? Int }, [2, 2, 2, 4, 4, 4])
    }

    // MARK: Structure

    func testRenamingAVariationMovesItsPriceAndPhotos() throws {
        var product = menu()
        product["imageAssets"] = [["id": "p", "url": "u", "variantTags": [["optionName": "Item", "value": "Hoodie"]]]]
        let patch = try VariationsEditor(product: product).renamingVariation("Hoodie", to: "Sweatshirt").get()
        let next = VariationsEditor(product: merged(product, patch))
        XCTAssertEqual(next.rows().map(\.value), ["Sweatshirt", "Keychain"])
        XCTAssertEqual(next.variationPrices["Sweatshirt"], 55)
        XCTAssertEqual(next.rows()[0].photos.map(\.id), ["p"])
        XCTAssertEqual((VariationPhotos.variants(merged(product, patch))[0]["ebayOfferId"] as? String), "OFF-1",
                       "fields the editor doesn't know survive")
    }

    func testRenameRefusesATakenName() {
        XCTAssertEqual(failure(VariationsEditor(product: menu()).renamingVariation("Hoodie", to: "Keychain")),
                       .nameTaken("Keychain"))
    }

    func testAddingASizeToOneVariationOnly() throws {
        let patch = try VariationsEditor(product: menu()).addingSub(to: "Hoodie", name: "XL", productId: "P").get()
        let next = VariationsEditor(product: merged(menu(), patch))
        XCTAssertEqual(next.rows()[0].subs.map(\.name), ["S", "M", "L", "XL"])
        XCTAssertTrue(next.rows()[1].subs.isEmpty, "Keychain keeps no size")
    }

    func testTheFirstSizeOfALoneVariationKeepsItsVariant() throws {
        let patch = try VariationsEditor(product: menu()).addingSub(to: "Keychain", name: "Mini", productId: "P").get()
        let next = VariationsEditor(product: merged(menu(), patch))
        XCTAssertEqual(next.rows()[1].subs.map(\.variantId), ["k"])
        XCTAssertEqual(VariationPhotos.variants(merged(menu(), patch)).count, 4)
    }

    func testTheFirstSubVariationAnywhereStartsTheOption() throws {
        let flat: [String: Any] = [
            "listingPrice": 30.0,
            "options": [["name": "Member", "values": ["Hanni", "Hyein"]]],
            "variants": [variant("h", ["Member": "Hanni"], extra: ["ebayOfferId": "OFF-1"]), variant("y", ["Member": "Hyein"])]
        ]
        XCTAssertEqual(failure(VariationsEditor(product: flat).addingSub(to: "Hanni", name: "S", productId: "P")), .noSubOption)
        XCTAssertEqual(failure(VariationsEditor(product: flat).addingSub(to: "Hanni", name: "S", productId: "P", typeName: "member")),
                       .nameTaken("member"))
        let patch = try VariationsEditor(product: flat).addingSub(to: "Hanni", name: "S", productId: "P", typeName: " Size ").get()
        let next = VariationsEditor(product: merged(flat, patch))
        XCTAssertEqual(next.secondary, "Size")
        XCTAssertEqual(VariationPhotos.options(merged(flat, patch)).map(\.values), [["Hanni", "Hyein"], ["S"]])
        XCTAssertEqual(next.rows()[0].subs.map(\.variantId), ["h"], "keeps its SKU and eBay offer")
        XCTAssertTrue(next.rows()[1].subs.isEmpty)
        let more = try next.addingSub(to: "Hyein", name: "M", productId: "P", typeName: "Color").get()
        XCTAssertEqual(VariationPhotos.options(merged(merged(flat, patch), more)).map(\.name), ["Member", "Size"])
    }

    func testDeletingTheLastSizeLeavesTheVariation() throws {
        var product = menu()
        product["variants"] = [variant("hs", ["Item": "Hoodie", "Size": "S"]), variant("k", ["Item": "Keychain"])]
        let patch = try VariationsEditor(product: product).deletingSub(variantId: "hs").get()
        let next = VariationsEditor(product: merged(product, patch))
        XCTAssertEqual(next.rows().map(\.value), ["Hoodie", "Keychain"])
        XCTAssertEqual(next.rows()[0].variantId, "hs")
        XCTAssertEqual(next.shape, .single)
    }

    func testDeletingAVariationTurnsAMenuIntoAGrid() throws {
        let patch = try VariationsEditor(product: menu()).deletingVariation("Keychain").get()
        let next = VariationsEditor(product: merged(menu(), patch))
        XCTAssertEqual(next.rows().map(\.value), ["Hoodie"])
        XCTAssertEqual(next.shape, .grid)
    }

    func testCantDeleteTheLastVariation() {
        var product = menu()
        product["variants"] = [variant("k", ["Item": "Keychain"])]
        XCTAssertEqual(failure(VariationsEditor(product: product).deletingVariation("Keychain")), .lastVariation)
    }

    // MARK: Photos + Mercari order

    private func withPhotos(_ product: [String: Any]) -> [String: Any] {
        var out = product
        let assets: [[String: Any]] = [
            ["id": "P1", "url": "P1"], ["id": "P2", "url": "P2"],
            ["id": "hanni1", "url": "hanni1", "variantTags": [["optionName": "Member", "value": "Hanni"]]],
            ["id": "hanniS", "url": "hanniS", "variantTags": [["optionName": "Member", "value": "Hanni"],
                                                             ["optionName": "Size", "value": "S"]]]
        ]
        out["imageAssets"] = assets
        out["images"] = assets.map { $0["url"] as? String ?? "" }
        out["listingImages"] = out["images"]
        return out
    }

    func testMercariDefaultOrderIsSizeThenVariationThenListingPhotos() {
        let editor = VariationsEditor(product: withPhotos(grid()))
        XCTAssertEqual(editor.mercariOrder(), [.sub, .variation, .photo("P1"), .photo("P2")])
        XCTAssertEqual(editor.mercariPhotos(values: ["Member": "Hanni", "Size": "S"]).map(\.url), ["hanniS", "hanni1", "P1", "P2"])
        XCTAssertEqual(editor.mercariPhotos(values: ["Member": "Hanni", "Size": "M"]).map(\.url), ["hanni1", "P1", "P2"])
    }

    func testMercariOrderAndLeftOutPhotos() {
        var product = withPhotos(grid())
        product[VariationsEditor.mercariOrderField] = ["P2", "var", "sub", "P1", "gone"]
        product[VariationsEditor.mercariExcludedField] = ["P1"]
        let editor = VariationsEditor(product: product)
        XCTAssertEqual(editor.mercariOrder(), [.photo("P2"), .variation, .sub, .photo("P1")], "photos no longer listed drop out")
        XCTAssertEqual(editor.mercariPhotos(values: ["Member": "Hanni", "Size": "S"]).map(\.url), ["P2", "hanni1", "hanniS"])
    }

    func testSubPhotosOffCountAsTheVariations() {
        var product = withPhotos(grid())
        product["photosVaryBySubVariation"] = false
        let editor = VariationsEditor(product: product)
        XCTAssertEqual(editor.mercariPhotos(values: ["Member": "Hanni", "Size": "M"]).map(\.url), ["hanni1", "hanniS", "P1", "P2"])
    }

    func testDeletingPhotosTakesThemOffTheListing() {
        let product = withPhotos(grid())
        let result = VariationsEditor(product: product).deletingPhotos(ids: ["hanni1", "P2"])
        XCTAssertEqual(Set(result.urls), ["hanni1", "P2"])
        XCTAssertEqual(result.patch["images"] as? [String], ["P1", "hanniS"])
        XCTAssertEqual((result.patch["imageAssets"] as? [[String: Any]])?.count, 2)
    }

    func testFlagsDefaultToWhatTheDataAlreadyDoes() {
        let plain = VariationsEditor(product: grid())
        XCTAssertFalse(plain.photosVary)
        XCTAssertFalse(plain.priceVaries)
        XCTAssertTrue(plain.quantityVaries)
        XCTAssertTrue(plain.subQuantityVaries)
        let tagged = VariationsEditor(product: withPhotos(grid()))
        XCTAssertTrue(tagged.photosVary)
        XCTAssertTrue(tagged.subPhotosVary)
        XCTAssertTrue(VariationsEditor(product: menu()).priceVaries)
    }

    // MARK: syncVariants keeps platform pointers

    func testMergingAVariantKeepsFieldsOutsideTheContract() {
        let stored: [String: Any] = ["id": "a", "price": 5.0, "quantity": 1, "ebayOfferId": "OFF",
                                     "crossPostStatus": ["ebay": "active", "custom": "x"]]
        let encoded: [String: Any] = ["id": "a", "quantity": 4, "crossPostStatus": ["ebay": "active"], "active": true,
                                      "optionValues": ["Size": "S"], "crossPostListingIds": [String: Any]()]
        let out = ProductRepository.mergingVariant(stored: stored, encoded: encoded)
        XCTAssertEqual(out["ebayOfferId"] as? String, "OFF")
        XCTAssertEqual(out["quantity"] as? Int, 4)
        XCTAssertNil(out["price"], "a cleared price is removed")
        XCTAssertEqual((out["crossPostStatus"] as? [String: Any])?["custom"] as? String, "x")
    }
}

/// Edit Listing's staged copy (StagedProductEdit): what Save sends, and how a Mercari
/// removal made while editing is taken over so Save never links it back.
final class StagedProductEditTests: XCTestCase {

    private let product: [String: Any] = [
        "title": "Tee", "quantity": 2, "updatedAt": "t1", "ebayOfferId": "o1",
        "crossPostStatus": ["ebay": "active"],
        "variants": [["id": "a", "price": 10, "crossPostListingIds": ["mercari": "m1"], "ebayOfferId": "x"]],
        "variationPrices": ["Hanni": 12],
    ]

    func testNothingChangedSendsNothing() {
        XCTAssertTrue(StagedProductEdit.changedFields(original: product, staged: product).isEmpty)
    }

    func testChangedFieldsAreWholeAndRemovedOnesAreNull() {
        var staged = product
        staged["variants"] = [["id": "a", "price": 11, "crossPostListingIds": ["mercari": "m1"], "ebayOfferId": "x"]]
        staged["variationPrices"] = nil
        staged["priceVariesByVariant"] = true
        let out = StagedProductEdit.changedFields(original: product, staged: staged)
        XCTAssertEqual(Set(out.keys), ["variants", "variationPrices", "priceVariesByVariant"])
        XCTAssertTrue(out["variationPrices"] is NSNull)
        XCTAssertEqual((out["variants"] as? [[String: Any]])?.first?["price"] as? Int, 11)
    }

    func testServerOwnedFieldsAndPointersAreNeverSent() {
        var staged = product
        staged["updatedAt"] = "t2"
        staged["crossPostStatus"] = ["ebay": "active", "mercari": "active"]
        staged["ebayOfferId"] = "o2"
        XCTAssertTrue(StagedProductEdit.changedFields(original: product, staged: staged).isEmpty)
    }

    func testRemovalTakesTheServersMercariIdsOnEveryVariant() {
        var staged = product
        staged["variants"] = [["id": "a", "price": 15, "crossPostListingIds": ["mercari": "m1"], "ebayOfferId": "x"]]
        let server: [String: Any] = ["variants": [["id": "a", "price": 10, "crossPostListingIds": [String: Any](), "crossPostStatus": [String: Any](), "ebayOfferId": "x"]]]
        let after = StagedProductEdit.withPointers(staged, from: server)
        let variant = (after["variants"] as? [[String: Any]])?.first
        XCTAssertEqual(variant?["price"] as? Int, 15, "the staged edit is kept")
        XCTAssertEqual((variant?["crossPostListingIds"] as? [String: Any])?.isEmpty, true, "the Mercari id is gone")
        XCTAssertEqual(variant?["ebayOfferId"] as? String, "x")
    }

    @MainActor
    func testStagedEditsNeverTouchTheOriginal() async throws {
        let stage = StagedProductEdit(productId: "p1", product: product)
        try await stage.update { _ in ["priceVariesByVariant": true] }
        XCTAssertTrue(stage.hasChanges)
        XCTAssertNil(stage.original["priceVariesByVariant"])
        XCTAssertEqual(stage.changedFields["priceVariesByVariant"] as? Bool, true)
    }
}
