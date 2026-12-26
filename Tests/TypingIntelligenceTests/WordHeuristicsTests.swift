import XCTest
@testable import TypingIntelligence

final class WordHeuristicsTests: XCTestCase {
    func testPeriodStaysInsideVersionsAndInitials() {
        XCTAssertTrue(WordHeuristics.periodContinuesWord("v1"))
        XCTAssertTrue(WordHeuristics.periodContinuesWord("3"))
        XCTAssertTrue(WordHeuristics.periodContinuesWord("e"))
        XCTAssertTrue(WordHeuristics.periodContinuesWord("e.g"))
        XCTAssertFalse(WordHeuristics.periodContinuesWord("hello"))
        XCTAssertFalse(WordHeuristics.periodContinuesWord("i"))
        XCTAssertFalse(WordHeuristics.periodContinuesWord(""))
    }

    func testCodeLikeTokensAreDetected() {
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("camelCase"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("NSSpellChecker"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("snake_case"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("utf8"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("foo/bar"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("user@host"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("API"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("HTTP"))
        XCTAssertTrue(WordHeuristics.looksLikeCodeOrIdentifier("IAM"))
        XCTAssertFalse(WordHeuristics.looksLikeCodeOrIdentifier("something"))
        XCTAssertFalse(WordHeuristics.looksLikeCodeOrIdentifier("This"))
        XCTAssertFalse(WordHeuristics.looksLikeCodeOrIdentifier("THis"))
        XCTAssertFalse(WordHeuristics.looksLikeCodeOrIdentifier("well-known"))
    }

    func testDoubleCapsFixLeavesAcronymsAlone() {
        XCTAssertEqual(WordHeuristics.doubleCapsReplacement(for: "THis"), "This")
        XCTAssertEqual(WordHeuristics.doubleCapsReplacement(for: "THe"), "The")
        XCTAssertEqual(WordHeuristics.doubleCapsReplacement(for: "WOrd"), "Word")
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "API"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "HTTP"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "IAM"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "IDs"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "APIs"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "This"))
        XCTAssertNil(WordHeuristics.doubleCapsReplacement(for: "TH"))
    }

    func testStandaloneIContractions() {
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i"), "I")
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i'm"), "I'm")
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i've"), "I've")
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i'll"), "I'll")
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i'd"), "I'd")
        XCTAssertEqual(WordHeuristics.standaloneIReplacement(for: "i’m"), "I’m")
        XCTAssertNil(WordHeuristics.standaloneIReplacement(for: "in"))
        XCTAssertNil(WordHeuristics.standaloneIReplacement(for: "I"))
    }

    func testSplitTrailingWordAndMidWordPrefix() {
        XCTAssertEqual(WordHeuristics.splitTrailingWord(in: "hello dellta")?.word, "dellta")
        XCTAssertEqual(WordHeuristics.splitTrailingWord(in: "hello dellta")?.prefix, "hello ")
        XCTAssertEqual(WordHeuristics.splitTrailingWord(in: "don't")?.word, "don't")
        XCTAssertEqual(WordHeuristics.splitTrailingWord(in: "well-known")?.word, "well-known")
        XCTAssertEqual(WordHeuristics.splitTrailingWord(in: "e.g")?.word, "e.g")
        XCTAssertNil(WordHeuristics.splitTrailingWord(in: "hello "))
        XCTAssertNil(WordHeuristics.splitTrailingWord(in: "Hello."))
        XCTAssertNil(WordHeuristics.splitTrailingWord(in: ""))

        XCTAssertTrue(WordHeuristics.prefixEndsInsideWord("del"))
        XCTAssertTrue(WordHeuristics.prefixEndsInsideWord("hello wor"))
        XCTAssertFalse(WordHeuristics.prefixEndsInsideWord("hello "))
        XCTAssertFalse(WordHeuristics.prefixEndsInsideWord("Hello. "))
        XCTAssertFalse(WordHeuristics.prefixEndsInsideWord(""))
    }
}
