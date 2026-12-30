import XCTest
import FirebaseFunctions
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

    // MARK: Draft save → productUpdate (step 2)

    func testADraftSavesTheFormsFieldsWithClearedOnesAsNull() {
        let item = Item(firestoreListingId: "p1")
        var f = DraftEditFields(item: item)
        f.title = "Brawl CIB"
        f.priceText = "18"
        f.paidText = "6"
        f.condition = .likeNew
        f.tagsText = "wii, nintendo"
        f.brand = "Nintendo"
        f.apply(to: item)

        let patch = ProductRepository.draftEditPatch(from: item)
        XCTAssertEqual(patch["title"] as? String, "Brawl CIB")
        XCTAssertEqual(patch["listingPrice"] as? Double, 18)
        XCTAssertEqual(patch["sourcePrice"] as? Double, 6)
        XCTAssertEqual(patch["condition"] as? String, "likenew", "the doc holds the web's spelling")
        XCTAssertEqual(patch["tags"] as? [String], ["wii", "nintendo"])
        XCTAssertEqual(patch["brand"] as? String, "Nintendo")
        XCTAssertTrue(patch["personalNote"] is NSNull, "a cleared field clears on the doc")
        XCTAssertTrue(patch["weightLbs"] is NSNull)
    }

    func testADraftSaveNeverSendsServerOwnedOrPhotoFields() {
        let patch = ProductRepository.draftEditPatch(from: Item(firestoreListingId: "p1"))
        for key in ["isDraft", "userId", "updatedAt", "source", "madeOn", "importedAt", "images"] {
            XCTAssertNil(patch[key], "\(key) is not the Edit screen's to send")
        }
        XCTAssertNil(patch["title"], "no title yet: keep the doc's (the contract takes no null title)")
        XCTAssertTrue(patch["listingPrice"] is NSNull)
        XCTAssertFalse(patch.keys.contains { $0.contains(".") }, "never a dotted path")
    }

    func testAZeroPriceIsSentAsNoPrice() {
        let item = Item(firestoreListingId: "p1")
        item.userEditedPrice = 0
        XCTAssertTrue(ProductRepository.draftEditPatch(from: item)["listingPrice"] is NSNull, "the contract refuses 0")
    }

    func testWhichFailedSavesAreResent() {
        func fn(_ code: FunctionsErrorCode) -> Error { NSError(domain: FunctionsErrorDomain, code: code.rawValue) }
        XCTAssertEqual(DraftSaveFailure(fn(.notFound)), .noProductYet)
        XCTAssertEqual(DraftSaveFailure(fn(.invalidArgument)), .refused)
        XCTAssertEqual(DraftSaveFailure(fn(.unavailable)), .retryLater)
        XCTAssertEqual(DraftSaveFailure(fn(.deadlineExceeded)), .retryLater)
        XCTAssertEqual(DraftSaveFailure(NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)), .retryLater)
    }

    // MARK: Edit Listing save → productUpdate only (step 3)

    private func postedListing() -> UserListing {
        UserListing(
            id: "L1", userId: "u1", catalogItemId: "c1",
            customTitle: "Old", customDescription: "d", price: 10, quantity: 1, condition: .good,
            photoPaths: ["users/u1/L1/0.jpg", "https://example.com/b.jpg"],
            shippingInfo: ShippingInfo(buyerPaysShipping: true, handlingFee: 0, estimatedShippingDays: 3,
                                       weightLbs: 1, packageDimensions: nil, handlingTimeDays: nil)
        )
    }

    func testEditListingSendsTheProductFieldsWithPhotosAsURLs() {
        var f = DraftEditFields(listing: postedListing(), paid: nil)
        f.title = "  Brawl CIB "
        f.condition = .likeNew
        f.buyerPaysShipping = false
        f.handlingFee = "1.5"
        f.weightText = ""
        let patch = ProductRepository.listingEditPatch(
            from: f, photoPaths: ["users/u1/L1/0.jpg", "https://example.com/b.jpg"], sendPaid: false
        ) { "https://cdn/\($0)" }
        XCTAssertEqual(patch["title"] as? String, "Brawl CIB")
        XCTAssertEqual(patch["condition"] as? String, "likenew")
        XCTAssertEqual(patch["images"] as? [String], ["https://cdn/users/u1/L1/0.jpg", "https://example.com/b.jpg"])
        XCTAssertEqual(patch["handlingFee"] as? Double, 1.5)
        XCTAssertTrue(patch["weightLbs"] is NSNull, "a cleared weight clears")
        XCTAssertNil(patch["sourcePrice"], "Paid only when it changed")
        XCTAssertNil(patch["isDraft"])
        XCTAssertNil(patch["crossPostStatus"], "the server owns marketplace state")
    }

    func testEditListingSendsPaidWhenChangedAndNullWhenCleared() {
        var f = DraftEditFields(listing: postedListing(), paid: 4)
        f.paidText = ""
        let patch = ProductRepository.listingEditPatch(from: f, photoPaths: [], sendPaid: true) { $0 }
        XCTAssertTrue(patch["sourcePrice"] is NSNull)
    }

    func testTheProfileListShowsTheEditBeforeTheServerCopyArrives() {
        var f = DraftEditFields(listing: postedListing(), paid: nil)
        f.title = "New title"
        f.priceText = ""
        f.lengthText = "7"; f.widthText = "5"; f.heightText = "1"
        let shown = f.applied(to: postedListing(), photoPaths: ["x"])
        XCTAssertEqual(shown.customTitle, "New title")
        XCTAssertEqual(shown.price, 10, "a blank price doesn't blank the list (the server keeps it too)")
        XCTAssertEqual(shown.coverPhotoPath, "x")
        XCTAssertEqual(shown.shippingInfo?.packageDimensions?.heightIn, 1)
        XCTAssertEqual(shown.id, "L1")
    }

    func testAListingStoredWithTheCanonicalConditionStillDecodes() throws {
        let decode = { (raw: String) in try JSONDecoder().decode([ItemCondition].self, from: Data("[\"\(raw)\"]".utf8))[0] }
        XCTAssertEqual(try decode("likenew"), .likeNew)
        XCTAssertEqual(try decode("forparts"), .forParts)
        XCTAssertEqual(try decode("likeNew"), .likeNew)
        XCTAssertEqual(try decode("something-else"), .good, "never fail the whole listing")
    }

    // MARK: Bulk edit + Mercari compare → productUpdate (2026-12-11)

    func testBulkEditBuildsAProductPatchNotAListingOne() {
        var edit = BulkListingEdit()
        edit.priceAdjustment = 10; edit.isPercentage = true
        edit.titleAppend = "CIB"
        edit.condition = .likeNew
        edit.setPackageDimensions = PackageDimensions(lengthIn: 7, widthIn: 5, heightIn: 1)
        edit.resetHandlingTimeDays = true
        let patch = edit.productPatch(for: postedListing())
        XCTAssertEqual(patch["listingPrice"] as? Double ?? 0, 11, accuracy: 0.001)
        XCTAssertEqual(patch["title"] as? String, "Old CIB")
        XCTAssertEqual(patch["condition"] as? String, "likenew")
        XCTAssertEqual(patch["heightIn"] as? Double, 1)
        XCTAssertTrue(patch["handlingTimeDays"] is NSNull)
        for key in ["price", "customTitle", "shippingInfo", "updatedAt"] {
            XCTAssertNil(patch[key], "\(key) is a listings/{id} name")
        }
    }

    func testBulkEditWithNothingForThisListingSendsNothing() {
        var edit = BulkListingEdit()
        edit.priceAdjustment = 10; edit.isPriceSet = true   // already $10
        XCTAssertTrue(edit.productPatch(for: postedListing()).isEmpty)
    }

    func testMercariCompareSendsOnlyTheTakenFields() {
        let patch = ProductRepository.mercariComparePatch(price: 12, title: "  ", description: nil)
        XCTAssertEqual(patch as NSDictionary, ["listingPrice": 12.0] as NSDictionary)
        XCTAssertTrue(ProductRepository.mercariComparePatch(price: 0, title: nil, description: nil).isEmpty)
    }
}

/// Auto-lower price: same cases as web/src/lib/autoLower.test.js.
final class AutoLowerTests: XCTestCase {
    private let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12))!
    private let jan1 = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 12))!
    private let fields = AutoLowerFields(AutoLowerSchedule(amount: 2, everyDays: 3, minPrice: 27))

    private func product(_ extra: [String: Any] = [:]) -> [String: Any] {
        ["listingPrice": 40, "autoLower": ["amount": 2, "everyDays": 3, "minPrice": 27],
         "autoLowerState": ["nextAt": jan1.timeIntervalSince1970 * 1000, "nextPrice": 38]].merging(extra) { _, new in new }
    }

    func testSummaryMatchesTheWeb() {
        func text(_ f: AutoLowerFields, _ price: Double?, paid: Double? = nil, draft: Bool = false, status: AutoLowerStatus? = nil) -> String {
            AutoLowerText.summary(f, price: price, paid: paid, isDraft: draft, status: status, now: now).text
        }
        XCTAssertEqual(text(fields, 40), "Next drop Jan 2 to $38. Reaches $27 on Jan 20.")
        XCTAssertEqual(text(fields, 40, draft: true), "Drops to $38 3 days after you post it, down to $27 after 21 days.")
        XCTAssertEqual(text(fields, 28.5), "Next drop Jan 2 to $27.")
        XCTAssertEqual(text(fields, 27), "At your minimum price.")
        XCTAssertEqual(text(fields, 28, paid: 30), "Next drop Jan 2 to $27. The minimum is below the $30 you paid.")
        let status = AutoLowerStatus(product: product())
        XCTAssertTrue(text(fields, 40, status: status).hasPrefix("Next drop Jan 1 to $38."), "the planned date holds")
        XCTAssertTrue(text(fields, 41, status: status).hasPrefix("Next drop Jan 2 to $39."), "a new price restarts the wait")
        XCTAssertEqual(status?.tileText, " · $38 on Jan 1")
    }

    func testAnUnfinishedScheduleCannotBeSaved() {
        XCTAssertNotNil(AutoLowerFields().error(price: 40))
        XCTAssertNotNil(fields.error(price: 20))
        XCTAssertNil(fields.error(price: 27), "a finished schedule still saves")
        XCTAssertNil(fields.error(price: nil), "a draft can wait for its price")
    }

    func testProblemsAndOff() {
        XCTAssertNil(AutoLowerStatus(product: product(["autoLower": NSNull()])))
        let status = AutoLowerStatus(product: product([
            "autoLowerState": ["error": "ebay: no"], "mercariPrice": ["items": [["mercariId": "m1", "price": 38]]]
        ]))
        XCTAssertEqual(status?.problems.count, 2)
        XCTAssertEqual(status?.tileText, "")
    }

    func testEditListingSendsPriceAndScheduleOnlyWhenEdited() {
        var original = DraftEditFields()
        original.priceText = "40.00"
        original.autoLower = fields
        var edited = original
        edited.title = "New"
        var patch = ProductRepository.listingEditPatch(from: edited, original: original, photoPaths: [], sendPaid: false) { $0 }
        XCTAssertNil(patch["listingPrice"], "a drop made while Edit was open must not be undone")
        XCTAssertNil(patch["autoLower"])
        edited.priceText = "45"
        edited.autoLower = nil
        patch = ProductRepository.listingEditPatch(from: edited, original: original, photoPaths: [], sendPaid: false) { $0 }
        XCTAssertEqual(patch["listingPrice"] as? Double, 45)
        XCTAssertTrue(patch["autoLower"] is NSNull)
    }

    func testDraftKeepsTheScheduleAndSendsIt() {
        let item = Item(firestoreListingId: "p1")
        XCTAssertTrue(ProductRepository.draftEditPatch(from: item)["autoLower"] is NSNull)
        var form = DraftEditFields(item: item)
        form.autoLower = fields
        form.apply(to: item)
        XCTAssertEqual(DraftEditFields(item: item).autoLower, fields)
        let sent = ProductRepository.draftEditPatch(from: item)["autoLower"] as? [String: Any]
        XCTAssertEqual(sent?["amount"] as? Double, 2)
        XCTAssertEqual(sent?["everyDays"] as? Int, 3)
        XCTAssertEqual(sent?["minPrice"] as? Double, 27)
    }

    func testQueuedMercariPrices() {
        let jobs = MercariPriceJob.jobs(productId: "p1", product: [
            "title": "Tee", "mercariPrice": ["pending": true, "items": [["mercariId": "m1", "price": 38], ["mercariId": "", "price": 5], ["mercariId": "m1/../x", "price": 5]]]
        ])
        XCTAssertEqual(jobs, [MercariPriceJob(productId: "p1", title: "Tee", mercariId: "m1", price: 38, smartPricing: nil)])
        let body = ProductRepository.mercariStateRequest(productId: "p1", action: .priceUpdated, mercariId: "m1", price: 38)
        XCTAssertEqual(body["price"] as? Double, 38)
        XCTAssertEqual(body["action"] as? String, "priceUpdated")
    }
}
