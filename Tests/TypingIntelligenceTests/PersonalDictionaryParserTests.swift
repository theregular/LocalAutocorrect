import XCTest
@testable import TypingIntelligence

final class PersonalDictionaryParserTests: XCTestCase {
    func testParseTrimsEmptySegmentsAndKeepsTypedCasing() {
        XCTAssertEqual(
            PersonalDictionaryParser.parse("  pensi, zid,  Qwen , certd  "),
            ["pensi", "zid", "Qwen", "certd"]
        )
        XCTAssertEqual(
            PersonalDictionaryParser.parse("pensi,,  ,zid"),
            ["pensi", "zid"]
        )
        XCTAssertEqual(PersonalDictionaryParser.parse("   ,  \n , "), [])
        XCTAssertEqual(PersonalDictionaryParser.parse(""), [])
    }

    func testParseSplitsNewlinesFromPastedLists() {
        XCTAssertEqual(
            PersonalDictionaryParser.parse("pensi\nzid, Qwen\r\ncertd"),
            ["pensi", "zid", "Qwen", "certd"]
        )
    }

    func testParseDeduplicatesCaseInsensitivelyAndKeepsFirstCasing() {
        XCTAssertEqual(
            PersonalDictionaryParser.parse("Qwen, qwen, QWEN, pensi, Pensi"),
            ["Qwen", "pensi"]
        )
    }

    func testMergingUpdatesCasingWithoutCreatingDuplicates() {
        let merged = PersonalDictionaryParser.merging(
            ["Qwen", "certd", "zid"],
            into: ["pensi", "qwen", "zid"]
        )
        XCTAssertEqual(merged, ["certd", "pensi", "Qwen", "zid"])
        XCTAssertEqual(
            merged.filter { $0.caseInsensitiveCompare("qwen") == .orderedSame },
            ["Qwen"]
        )
    }

    func testMergingPreservesExistingCasingWhenIncomingWordIsNew() {
        XCTAssertEqual(
            PersonalDictionaryParser.merging(["certd"], into: ["Qwen", "pensi"]),
            ["certd", "pensi", "Qwen"]
        )
    }

    func testRemovingDropsAWordCaseInsensitively() {
        XCTAssertEqual(
            PersonalDictionaryParser.removing("QWEN", from: ["pensi", "Qwen", "zid"]),
            ["pensi", "zid"]
        )
        XCTAssertEqual(
            PersonalDictionaryParser.removing("missing", from: ["pensi", "zid"]),
            ["pensi", "zid"]
        )
        XCTAssertEqual(PersonalDictionaryParser.removing("  ", from: ["pensi"]), ["pensi"])
    }

    func testContainsIsCaseInsensitive() {
        XCTAssertTrue(PersonalDictionaryParser.contains("qwen", in: ["Qwen", "pensi"]))
        XCTAssertFalse(PersonalDictionaryParser.contains("certd", in: ["Qwen", "pensi"]))
        XCTAssertFalse(PersonalDictionaryParser.contains("  ", in: ["Qwen"]))
    }
}
