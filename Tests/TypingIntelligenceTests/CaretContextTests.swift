import XCTest
@testable import TypingIntelligence

final class CaretContextTests: XCTestCase {
    func testUnknownAXReadsDoNotGuessSentenceStart() {
        XCTAssertEqual(
            CaretContext.evaluate(value: nil, caretUTF16: 0),
            CaretContext.unknown
        )
        XCTAssertEqual(
            CaretContext.evaluate(value: "Hello", caretUTF16: nil),
            CaretContext.unknown
        )
        XCTAssertEqual(
            CaretContext.evaluate(value: nil, caretUTF16: nil),
            CaretContext.unknown
        )
        XCTAssertFalse(CaretContext.unknown.expectingSentenceStart)
        XCTAssertFalse(CaretContext.unknown.caretIsInsideWord)
        XCTAssertFalse(CaretContext.unknown.isKnown)
        XCTAssertEqual(CaretContext.unknown.recentTextPrefix, "")
    }

    func testKnownPrefixIsSeededFromBeforeCaret() {
        let afterPeriod = CaretContext.evaluate(value: "hello.", caretUTF16: 6)
        XCTAssertTrue(afterPeriod.isKnown)
        XCTAssertEqual(afterPeriod.recentTextPrefix, "hello.")
        XCTAssertFalse(afterPeriod.expectingSentenceStart)
    }

    func testPasteTailFallbackUsesBeforeCaretRules() {
        let pasted = CaretContext.evaluate(pastedTail: "hello.")
        XCTAssertFalse(pasted.isKnown)
        XCTAssertEqual(pasted.recentTextPrefix, "hello.")
        XCTAssertFalse(pasted.expectingSentenceStart)
        XCTAssertFalse(pasted.caretIsInsideWord)

        let afterSpace = CaretContext.evaluate(pastedTail: "hello. ")
        XCTAssertTrue(afterSpace.expectingSentenceStart)
    }

    func testConfirmedEmptyFieldOrCaretAtStartIsSentenceStart() {
        let empty = CaretContext.evaluate(value: "", caretUTF16: 0)
        XCTAssertTrue(empty.expectingSentenceStart)
        XCTAssertFalse(empty.caretIsInsideWord)

        let start = CaretContext.evaluate(value: "Hello world", caretUTF16: 0)
        XCTAssertTrue(start.expectingSentenceStart)
        XCTAssertFalse(start.caretIsInsideWord)
    }

    func testSentenceEndingPrefixCapitalisesNextWord() {
        let afterPeriod = CaretContext.evaluate(value: "Hello. Next", caretUTF16: 7)
        XCTAssertTrue(afterPeriod.expectingSentenceStart)
        XCTAssertFalse(afterPeriod.caretIsInsideWord)

        let afterNewline = CaretContext.evaluate(value: "Hello.\n", caretUTF16: 7)
        XCTAssertTrue(afterNewline.expectingSentenceStart)
        XCTAssertFalse(afterNewline.caretIsInsideWord)
    }

    func testMidWordCaretSkipsUntilBoundary() {
        // "Hello world" — caret after "wor"
        let midWord = CaretContext.evaluate(value: "Hello world", caretUTF16: 9)
        XCTAssertFalse(midWord.expectingSentenceStart)
        XCTAssertTrue(midWord.caretIsInsideWord)
    }

    func testMidSentenceWhitespaceDoesNotCapitalise() {
        let afterSpace = CaretContext.evaluate(value: "Hello world", caretUTF16: 6)
        XCTAssertFalse(afterSpace.expectingSentenceStart)
        XCTAssertFalse(afterSpace.caretIsInsideWord)
    }
}
