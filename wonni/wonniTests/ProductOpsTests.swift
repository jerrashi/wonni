import XCTest
@testable import wonni

/// Same cases as web/src/lib/productOps.test.js: both apps word the outcome alike.
final class ProductOpsTests: XCTestCase {
    private func response(_ platforms: String = "{}", warnings: String = "[]") throws -> ProductUpdateResponse {
        try ProductUpdateResponse(#"{"productId":"p","changed":[],"platforms":\#(platforms),"warnings":\#(warnings)}"#)
    }

    func testNothingLiveIsJustSaved() throws {
        XCTAssertEqual(ProductOps.summarize(try response()), .init(text: "Saved", isError: false, detail: ""))
    }

    func testNamesEveryUpdatedMarketplace() throws {
        let s = ProductOps.summarize(try response(#"{"etsy":{"state":"updated"},"ebay":{"state":"updated"}}"#))
        XCTAssertEqual(s.text, "Saved · eBay, Etsy updated")
    }

    func testMercariIsTheUsersToDo() throws {
        let s = ProductOps.summarize(try response(#"{"ebay":{"state":"updated"},"mercari":{"state":"needsClient","message":"Update it on Mercari."}}"#))
        XCTAssertEqual(s.text, "Saved · eBay updated · update Mercari yourself")
        XCTAssertFalse(s.isError)
    }

    func testFailureIsAnErrorWithTheReason() throws {
        let s = ProductOps.summarize(try response(#"{"ebay":{"state":"failed","message":"Title too long"},"etsy":{"state":"updated"}}"#))
        XCTAssertEqual(s.text, "Saved · eBay not updated")
        XCTAssertTrue(s.isError)
        XCTAssertTrue(s.detail.contains("eBay: Title too long"))
    }

    func testMissingPhotoWarningWins() throws {
        let s = ProductOps.summarize(try response(
            #"{"ebay":{"state":"skipped","message":"Not updated: photos are missing."}}"#,
            warnings: #"["1 photo isn't uploaded. Add it again, then save."]"#))
        XCTAssertEqual(s.text, "Saved · 1 photo isn't uploaded. Add it again, then save.")
        XCTAssertTrue(s.isError)
    }
}
