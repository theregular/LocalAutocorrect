import XCTest
@testable import TypingIntelligence

final class SentenceContextTests: XCTestCase {
    func testEmptyContextIsNotTreatedAsSentenceStart() {
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: ""))
    }

    func testPeriodBangQuestionAndNewlineStartSentences() {
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Hello. "))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Wait! "))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Really? "))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Hello.\n"))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "\n"))
    }

    func testMidSentenceIsNotAStart() {
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "Hello "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "Hello"))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "Hello."))
    }

    func testAbbreviationsDecimalsAndVersionsAreNotSentenceEnds() {
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "e.g. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "i.e. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "etc. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "Dr. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "v1.2 "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "3.14 "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "U.S. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "A. "))
    }

    func testURLsAreNotSentenceEnds() {
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "https://example.com. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(recentText: "see www.example.com. "))
    }

    func testOpeningQuotesAndBracketsAfterTerminatorStartSentences() {
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. \""))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. ("))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. “"))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. '"))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. ‘"))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. ["))
        XCTAssertTrue(SentenceContext.isSentenceStart(recentText: "Done. \" "))
    }

    func testCaretPrefixDetectsFreshFieldAndNewLine() {
        XCTAssertTrue(SentenceContext.isSentenceStart(beforeCaret: ""))
        XCTAssertTrue(SentenceContext.isSentenceStart(beforeCaret: "Hello.\n"))
        XCTAssertTrue(SentenceContext.isSentenceStart(beforeCaret: "Hello. "))
        XCTAssertFalse(SentenceContext.isSentenceStart(beforeCaret: "Hello "))
        XCTAssertFalse(SentenceContext.isSentenceStart(beforeCaret: "Hello"))
    }
}
