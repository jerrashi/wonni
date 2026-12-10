import XCTest
@testable import wonni

final class PostToPlanTests: XCTestCase {

    private func product(_ variants: [[String: Any]]) -> [String: Any] {
        ["options": [["name": "Color"], ["name": "Size"]], "variants": variants]
    }

    func testSizeRowsLabelInOptionOrderAndSkipInactive() {
        let rows = PostToPlan.sizeRows(product: product([
            ["id": "a", "optionValues": ["Size": "M", "Color": "Black"], "price": 62,
             "crossPostListingIds": ["mercari": "m123456789"]],
            ["id": "b", "optionValues": ["Size": "L", "Color": "Black"], "active": false],
            ["id": "c", "optionValues": ["Size": "S", "Color": "Cream"], "price": 0],
        ]))
        XCTAssertEqual(rows.map(\.label), ["Black / M", "Cream / S"])
        XCTAssertEqual(rows[0].price, 62)
        XCTAssertNil(rows[1].price, "0 follows the listing price")
        XCTAssertTrue(rows[0].isOnMercari)
        XCTAssertFalse(rows[1].isOnMercari)
    }

    func testOneVariantIsNoSizes() {
        XCTAssertTrue(PostToPlan.sizeRows(product: product([["id": "a", "optionValues": ["Size": "M"]]])).isEmpty)
    }

    func testListedPlatformsMercariFromSizesAndFailedIsNotListed() {
        let sizes = [PostToSizeRow(variantId: "a", label: "M", price: nil, mercariId: "m1234567", mercariStatus: nil)]
        let listed = PostToPlan.listedPlatforms(
            listingStatus: ["ebay": "posted", "etsy": "failed", "facebook": "deleted"],
            listingMercariId: nil, sizes: sizes
        )
        XCTAssertEqual(listed, ["ebay", "mercari"])
        let none = PostToPlan.listedPlatforms(listingStatus: ["mercari": "posted"], listingMercariId: nil, sizes: [])
        XCTAssertEqual(none, [], "Mercari without any id isn't listed")
    }

    func testMercariTargetsAndCount() {
        let sizes = [
            PostToSizeRow(variantId: "a", label: "S", price: nil, mercariId: "m111111", mercariStatus: "posted"),
            PostToSizeRow(variantId: "b", label: "M", price: nil, mercariId: nil, mercariStatus: nil),
            PostToSizeRow(variantId: "c", label: "L", price: nil, mercariId: "m333333", mercariStatus: "posted"),
        ]
        XCTAssertEqual(PostToPlan.mercariLiveCount(listingMercariId: nil, sizes: sizes), 2)
        XCTAssertEqual(PostToPlan.mercariTargets(listingMercariId: "m999999", sizes: sizes).map(\.mercariId),
                       ["m999999", "m111111", "m333333"])
        XCTAssertEqual(PostToPlan.mercariLiveCount(listingMercariId: "m999999", sizes: []), 1)
    }

    func testMercariStateRequestCarriesOnlyWhatWasGiven() {
        let posted = ProductRepository.mercariStateRequest(productId: "p1", action: .posted, mercariId: "m1", smartPricingLeftOn: false)
        XCTAssertEqual(posted as NSDictionary,
                       ["productId": "p1", "action": "posted", "mercariId": "m1", "smartPricingLeftOn": false] as NSDictionary)
        let unlink = ProductRepository.mercariStateRequest(productId: "p1", action: .unlink, includeSizes: true)
        XCTAssertEqual(unlink as NSDictionary, ["productId": "p1", "action": "unlink", "includeSizes": true] as NSDictionary)
        XCTAssertEqual(ProductRepository.mercariStateRequest(productId: "p1", action: .handled, flags: ["relist"])["flags"] as? [String], ["relist"])
        XCTAssertEqual(ProductRepository.MercariStateAction.pendingTimedOut.rawValue, "pendingTimedOut", "the contract's word")
    }

    func testDeleteOutcomeReadsTheServersAnswer() {
        let kept = ListingRepository.DeleteOutcome.from([
            "deleted": false, "removedFrom": ["etsy"],
            "failed": [["platform": "ebay", "error": "eBay is down"]], "manualRemoval": ["mercari"],
        ])
        XCTAssertFalse(kept.deleted)
        XCTAssertEqual(kept.failed, ["eBay: eBay is down"])
        XCTAssertEqual(kept.manualRemoval, ["mercari"])
        XCTAssertFalse(ListingRepository.DeleteOutcome.from(nil).deleted, "no answer is not a delete")
    }

    func testParseMercariItemId() {
        XCTAssertEqual(PostToPlan.parseMercariItemId("https://www.mercari.com/us/item/m23826311488/?ref=x"), "m23826311488")
        XCTAssertEqual(PostToPlan.parseMercariItemId("  m62941505446 "), "m62941505446")
        XCTAssertNil(PostToPlan.parseMercariItemId("hello"))
    }

    func testRemoveCopy() {
        XCTAssertEqual(PostToPlan.removeConfirmTitle(platform: "mercari", mercariCount: 3, action: .deactivate),
                       "Deactivate 3 Mercari listings?")
        XCTAssertEqual(PostToPlan.removeConfirmTitle(platform: "ebay", mercariCount: 0, action: .delete), "Remove from eBay?")
        XCTAssertEqual(PostToPlan.removeConfirmButton(platform: "mercari", action: .delete), "Delete")
        XCTAssertEqual(PostToPlan.removeConfirmMessage(platform: "ebay", sizeCount: 4), "All 4 sizes")
        XCTAssertNil(PostToPlan.removeConfirmMessage(platform: "ebay", sizeCount: 0))
    }
}
