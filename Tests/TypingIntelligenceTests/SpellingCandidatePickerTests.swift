import XCTest
@testable import TypingIntelligence

final class SpellingCandidatePickerTests: XCTestCase {
    func testFallsBackToCloseGuessWhenCorrectionIsNil() {
        let picked = SpellingCandidatePicker.bestCorrection(
            for: "soimething",
            correction: nil,
            guesses: ["something", "soothing"],
            isMisspelled: true
        )
        XCTAssertEqual(picked, "something")
    }

    func testRejectsWildGuessesForTechnicalTokens() {
        let picked = SpellingCandidatePicker.bestCorrection(
            for: "certd",
            correction: nil,
            guesses: ["certified", "certificate"],
            isMisspelled: true
        )
        XCTAssertNil(picked)
    }

    func testPrefersConfidentCorrectionWhenPresent() {
        let picked = SpellingCandidatePicker.bestCorrection(
            for: "teh",
            correction: "the",
            guesses: ["ten"],
            isMisspelled: true
        )
        XCTAssertEqual(picked, "the")
    }

    func testTranspositionIsACloseMatch() {
        XCTAssertTrue(SpellingCandidatePicker.isCloseMatch("teh", "the"))
        XCTAssertEqual(SpellingCandidatePicker.damerauLevenshtein("teh", "the"), 1)
        XCTAssertEqual(SpellingCandidatePicker.damerauLevenshtein("soimething", "something"), 1)
    }
}
