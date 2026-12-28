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
        XCTAssertTrue(prompt.contains(PolishPromptBuilder.textStartMarker))
        XCTAssertTrue(prompt.contains(PolishPromptBuilder.textEndMarker))
        XCTAssertTrue(PolishPromptBuilder.systemInstructions.contains("no commentary"))
        XCTAssertTrue(PolishPromptBuilder.userMessage(for: "hello").contains("hello"))
        XCTAssertFalse(prompt.contains("protected terms"))
        XCTAssertNil(PolishPromptBuilder.protectedTermsInstruction([]))
        XCTAssertEqual(
            PolishPromptBuilder.prompt(for: "teh cat sat"),
            PolishPromptBuilder.prompt(for: "teh cat sat", protectedTerms: [])
        )
        let start = prompt.range(of: PolishPromptBuilder.textStartMarker)
        let end = prompt.range(of: PolishPromptBuilder.textEndMarker)
        XCTAssertNotNil(start)
        XCTAssertNotNil(end)
        if let start, let end {
            XCTAssertTrue(start.upperBound < end.lowerBound)
            XCTAssertTrue(prompt[start.upperBound..<end.lowerBound].contains("teh cat sat"))
        }
    }

    func testPromptIncludesProtectedTermsWhenTheDictionaryIsNonEmpty() {
        let prompt = PolishPromptBuilder.prompt(
            for: "please ping Qwen about pensi",
            protectedTerms: ["pensi", "zid", "certd", "Qwen"]
        )
        XCTAssertTrue(
            prompt.contains(
                "Never alter, respell, or change the capitalisation of these protected terms: pensi, zid, certd, Qwen."
            )
        )
        XCTAssertTrue(prompt.contains("please ping Qwen about pensi"))
        XCTAssertEqual(
            PolishPromptBuilder.protectedTermsInstruction(["Qwen", "qwen", " pensi "]),
            "Never alter, respell, or change the capitalisation of these protected terms: Qwen, pensi."
        )
    }

    func testCorrectionPreambleIsStrippedWhenOriginalDidNotUseIt() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "please send the the report by friday",
            output: "Here is the corrected text:\nPlease send the report by Friday."
        )
        XCTAssertEqual(cleaned, "Please send the report by Friday.")
    }

    func testCorrectionPreambleIsKeptWhenOriginalStartedWithIt() {
        let original = "Here is the corrected text: please send it"
        let cleaned = PolishOutputSanitizer.sanitize(
            original: original,
            output: "Here is the corrected text: Please send it."
        )
        XCTAssertEqual(cleaned, "Here is the corrected text: Please send it.")
    }

    func testEchoedPromptMarkersAreRemoved() {
        let cleaned = PolishOutputSanitizer.sanitize(
            original: "hello there",
            output: "<<<TEXT>>>\nHello there.\n<<<END>>>"
        )
        XCTAssertEqual(cleaned, "Hello there.")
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
