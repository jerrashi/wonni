import XCTest
@testable import wonni

/// Five conditions on every screen (user rule 2026-12-10, functions/conditions.js).
final class ConditionChoicesTests: XCTestCase {
    func testChoicesAreTheFive() {
        XCTAssertEqual(ItemCondition.choices, [.new, .likeNew, .good, .fair, .forParts])
    }

    func testLegacyValuesMergeIntoTheirTwin() {
        XCTAssertEqual(ItemCondition.newWithoutTags.merged, .likeNew)
        XCTAssertEqual(ItemCondition.poor.merged, .fair)
        XCTAssertEqual(ItemCondition.forParts.merged, .forParts)
        XCTAssertEqual(ItemCondition.poor.chipLabel, "Fair")
    }

    func testProductsDocGetsTheCanonicalValue() {
        XCTAssertEqual(ProductRepository.webCondition(for: .likeNew), "likenew")
        XCTAssertEqual(ProductRepository.webCondition(for: .newWithoutTags), "likenew")
        XCTAssertEqual(ProductRepository.webCondition(for: .poor), "fair")
        XCTAssertEqual(ProductRepository.webCondition(for: .forParts), "forparts")
    }

    func testCanonicalReadsBackAsAnItemCondition() {
        for raw in ["new", "likenew", "good", "fair", "forparts", "poor"] {
            let mapped = GeminiService.canonicalToItemCondition(raw)
            XCTAssertNotNil(mapped.flatMap(ItemCondition.init(rawValue:)), raw)
        }
        XCTAssertEqual(GeminiService.canonicalToItemCondition("poor"), ItemCondition.fair.rawValue)
    }

    func testUnsetDraftConditionStaysUnset() {
        var fields = DraftEditFields()
        XCTAssertNil(fields.condition)
        fields.condition = .good
        XCTAssertEqual(fields.condition, .good)
    }
}
