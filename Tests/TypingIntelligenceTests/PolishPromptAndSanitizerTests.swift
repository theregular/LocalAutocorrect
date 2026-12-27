import XCTest
@testable import TypingIntelligence

final class PolishPromptAndSanitizerTests: XCTestCase {
    func testPromptInstructsMechanicsOnlyAndIncludesOriginalText() {
        let prompt = PolishPromptBuilder.prompt(for: "teh cat sat")
        XCTAssertTrue(prompt.contains("spelling"))
        XCTAssertTrue(prompt.contains("capitalisation"))
        XCTAssertTrue(prompt.contains("punctuation"))
        XCTAssertTrue(prompt.contains("grammar"))
        XCTAssertTrue(prompt.contains("exact meaning"))
        XCTAssertTrue(prompt.contains("tone"))
        XCTAssertTrue(prompt.contains("line breaks"))
        XCTAssertTrue(prompt.contains("ONLY the corrected text"))
        XCTAssertTrue(prompt.contains("teh cat sat"))
        XCTAssertTrue(PolishPromptBuilder.systemInstructions.contains("no commentary"))
        XCTAssertTrue(PolishPromptBuilder.userMessage(for: "hello").contains("hello"))
    }

    func testThinkTagsAreStripped() {
        let raw = "<think>plan the rewrite</think>\nThe cat sat."
        XCTAssertEqual(PolishOutputSanitizer.stripThinkTags(raw), "The cat sat.")

        let cleaned = PolishOutputSanitizer.sanitize(
            original: "the cat sat.",
            output: "<THINK>internal notes</THINK>The cat sat."
        )
        XCTAssertEqual(cleaned, "The cat sat.")
    }

    func testUnclosedThinkTagDropsTrailingReasoning() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "hello there",
            output: "Hello there.<think>still thinking"
        )
        XCTAssertEqual(cleaned, "Hello there.")
    }

    func testOuterQuotesAreRemovedWhenOriginalWasUnquoted() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "hello there",
            output: "\"Hello there.\""
        )
        XCTAssertEqual(cleaned, "Hello there.")
    }

    func testOuterQuotesAreKeptWhenOriginalWasQuoted() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "\"hello there\"",
            output: "\"Hello there.\""
        )
        XCTAssertEqual(cleaned, "\"Hello there.\"")
    }

    func testCodeFencesAreRemovedWhenOriginalHadNone() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "hello there",
            output: "```\nHello there.\n```"
        )
        XCTAssertEqual(cleaned, "Hello there.")
    }

    func testCodeFencesAreKeptWhenOriginalWasFenced() {
        let original = "```\nhello there\n```"
        let cleaned = PolishOutputSanitizer.sanitize(
            original: original,
            output: "```\nHello there.\n```"
        )
        XCTAssertEqual(cleaned, "```\nHello there.\n```")
    }

    func testEmptyOutputIsRejected() {
        XCTAssertNil(PolishOutputSanitizer.sanitize(original: "hello", output: "   "))
        XCTAssertNil(PolishOutputSanitizer.sanitize(original: "hello", output: "<think>only reasoning</think>"))
    }

    func testWildlyDivergentOutputIsRejected() {
        let original = "Please send the report by Friday afternoon."
        let rewritten = "Once upon a time in a distant galaxy, robots learned to cook pasta and sing opera for the moon."
        XCTAssertNil(PolishOutputSanitizer.sanitize(original: original, output: rewritten))
    }

    func testReasonableCorrectionIsAccepted() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "please send the the report by friday",
            output: "Please send the report by Friday."
        )
        XCTAssertEqual(cleaned, "Please send the report by Friday.")
    }

    func testLineBreaksInOriginalArePreservedWhenModelDropsTrailingNewline() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "hello there\n",
            output: "Hello there."
        )
        XCTAssertEqual(cleaned, "Hello there.\n")
    }
}
