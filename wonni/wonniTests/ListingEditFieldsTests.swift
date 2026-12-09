import XCTest
@testable import wonni

/// One Edit screen (2026-12-10): drafts and posted items fill the same `DraftEditFields`.
final class ListingEditFieldsTests: XCTestCase {
    func testAPostedListingFillsTheSameFormAsADraft() {
        var listing = UserListing(
            id: "L1", userId: "u1", catalogItemId: "c1",
            customTitle: "Minji OMG photocard", customDescription: "Sleeved.",
            price: 18, quantity: 3, condition: .good,
            shippingInfo: ShippingInfo(
                buyerPaysShipping: false, handlingFee: 1.5, estimatedShippingDays: 4,
                weightLbs: 0.25, packageDimensions: PackageDimensions(lengthIn: 7, widthIn: 5, heightIn: 1),
                handlingTimeDays: 2
            )
        )
        listing.brand = "ADOR"
        listing.category = "Photocards"
        listing.tags = ["kpop", "newjeans"]
        listing.personalNote = "Binder 2"
        listing.mercariSmartPricing = true

        let f = DraftEditFields(listing: listing, paid: 6)
        XCTAssertEqual(f.title, "Minji OMG photocard")
        XCTAssertEqual(f.price, 18)
        XCTAssertEqual(f.paid, 6)
        XCTAssertEqual(f.quantity, 3)
        XCTAssertEqual(f.condition, .good)
        XCTAssertFalse(f.buyerPaysShipping)
        XCTAssertEqual(f.handlingFee, "1.50")
        XCTAssertEqual(f.estimatedDays, "4")
        XCTAssertEqual(f.handlingTimeDays, 2)
        XCTAssertEqual(f.weightLbs, 0.25)
        XCTAssertEqual(f.packageDimensions?.lengthIn, 7)
        XCTAssertEqual(f.tags, ["kpop", "newjeans"])
        XCTAssertEqual(f.personalNote, "Binder 2")
        XCTAssertEqual(f.trimmedBrand, "ADOR")
        XCTAssertEqual(f.trimmedCategory, "Photocards")
        XCTAssertEqual(f.mercariSmartPricing, true)
    }

    func testOpeningAndChangingNothingIsNotAnEdit() {
        let listing = UserListing(id: "L1", userId: "u1", catalogItemId: "c1", customTitle: "T", price: 5)
        XCTAssertEqual(DraftEditFields(listing: listing, paid: nil), DraftEditFields(listing: listing, paid: nil))
    }

    func testBlankBrandAndPartialBoxReadAsUnset() {
        var f = DraftEditFields()
        f.brand = "  "
        f.lengthText = "7"; f.widthText = "5"
        XCTAssertNil(f.trimmedBrand)
        XCTAssertNil(f.packageDimensions, "a box needs all three sides")
    }

    func testDraftBrandAndCategoryRoundTrip() {
        let item = Item(firestoreListingId: "p1")
        item.aiSuggestedBrand = "Nintendo"
        var f = DraftEditFields(item: item)
        XCTAssertEqual(f.brand, "Nintendo")
        f.category = "Video Games"
        f.apply(to: item)
        XCTAssertEqual(item.aiSuggestedBrand, "Nintendo")
        XCTAssertEqual(item.aiSuggestedCategory, "Video Games")
    }

    func testAPendingEditFromBeforeMoreDetailsKeepsTheDraftsBrand() throws {
        var f = DraftEditFields()
        f.title = "x"
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(f)) as! [String: Any]
        json.removeValue(forKey: "brand")
        json.removeValue(forKey: "category")
        let decoded = try JSONDecoder().decode(DraftEditFields.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.brand)

        let item = Item(firestoreListingId: "p1")
        item.aiSuggestedBrand = "Sony"
        decoded.apply(to: item)
        XCTAssertEqual(item.aiSuggestedBrand, "Sony", "nil means the old screen never showed it")
    }

    func testEditPatchCarriesTagsAndNote() {
        var listing = UserListing(id: "L1", userId: "u1", catalogItemId: "c1")
        listing.tags = ["kpop"]
        listing.personalNote = "Binder 2"
        let patch = ProductRepository.editPatch(from: listing) { $0 }
        XCTAssertEqual(patch["tags"] as? [String], ["kpop"])
        XCTAssertEqual(patch["personalNote"] as? String, "Binder 2")
    }
}
