import XCTest
@testable import TypingIntelligence

final class TypingEngineTests: XCTestCase {
    private func makeEngine(
        settings: TypingSettings = .default,
        corrections: [String: String] = [:]
    ) -> (TypingEngine, MockSpellChecker) {
        let checker = MockSpellChecker(corrections: corrections)
        let engine = TypingEngine(settings: settings, spellChecker: checker)
        engine.reset(expectingSentenceStart: false)
        return (engine, checker)
    }

    func testBufferTracksForwardTypingAndResetsOnCaretMove() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "hello")
        XCTAssertEqual(engine.currentWord, "hello")
        XCTAssertEqual(engine.handle(.reset), .passThrough)
        XCTAssertEqual(engine.currentWord, "")
        XCTAssertEqual(engine.recentText, "")
    }

    func testSpaceCompletesWordWithoutRewriteWhenAlreadyCorrect() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "hello")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.currentWord, "")
        XCTAssertEqual(engine.recentText, "hello ")
    }

    func testStandaloneIAndContractionsAreCapitalised() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "i")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 1, insert: "I "))
        )

        engine.reset()
        TypingHarness.type(engine, "i'm")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "I'm "))
        )

        engine.reset()
        TypingHarness.type(engine, "i've")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 4, insert: "I've "))
        )

        engine.reset()
        TypingHarness.type(engine, "i'll")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 4, insert: "I'll "))
        )

        engine.reset()
        TypingHarness.type(engine, "i'd")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "I'd "))
        )
    }

    func testSentenceStartCapitalisation() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "Hello. ")
        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testDoesNotCapitaliseAfterAbbreviationOrDecimal() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "e.g. ")
        TypingHarness.type(engine, "this")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "v1.2 ")
        TypingHarness.type(engine, "build")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "3.14 ")
        TypingHarness.type(engine, "approx")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testNewlineStartsANewSentence() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "Hello.\n")
        TypingHarness.type(engine, "next")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 4, insert: "Next "))
        )
    }

    func testDoubleCapsAreFixed() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "THis")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 4, insert: "This "))
        )
    }

    func testAcronymsAreNotRewritten() {
        let (engine, _) = makeEngine(corrections: ["api": "API"])
        TypingHarness.type(engine, "API")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "HTTP")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testSpellCorrectionOnWordBoundary() {
        let (engine, _) = makeEngine(corrections: [
            "soimething": "something",
            "teh": "the",
        ])
        TypingHarness.type(engine, "soimething")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 10, insert: "something "))
        )

        engine.reset()
        TypingHarness.type(engine, "teh")
        XCTAssertEqual(
            engine.handle(.character(",")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "the,"))
        )
    }

    func testSpellCorrectionCombinesWithSentenceCapitalisation() {
        let (engine, _) = makeEngine(corrections: ["teh": "the"])
        TypingHarness.type(engine, "Hello. ")
        TypingHarness.type(engine, "teh")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "The "))
        )
    }

    func testDeveloperTokensAreNotSpellCorrected() {
        let (engine, checker) = makeEngine(corrections: [
            "camelcase": "camelCase",
            "snake_case": "snake case",
            "utf8": "utf",
        ])
        _ = checker

        TypingHarness.type(engine, "camelCase")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "snake_case")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "utf8")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)

        engine.reset()
        TypingHarness.type(engine, "https://example.com")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testImmediateBackspaceUndoesCorrectionWithoutIgnoringWord() {
        let (engine, checker) = makeEngine(corrections: ["zid": "zip"])
        TypingHarness.type(engine, "zid")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "zip "))
        )

        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 4, insert: "zid "))
        )
        XCTAssertFalse(engine.ignoreList.contains("zid"))
        XCTAssertEqual(checker.learned, [])

        TypingHarness.type(engine, "zid")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "zip "))
        )
    }

    func testBackspaceWithoutPendingCorrectionEditsTheBuffer() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "hell")
        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertEqual(engine.currentWord, "hel")
    }

    func testResetClearsPendingUndo() {
        let (engine, _) = makeEngine(corrections: ["teh": "the"])
        TypingHarness.type(engine, "teh")
        _ = engine.handle(.character(" "))
        _ = engine.handle(.reset)
        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertFalse(engine.ignoreList.contains("teh"))
    }

    func testDisabledSpellingLeavesTyposAlone() {
        var settings = TypingSettings.default
        settings.autoCorrectSpelling = false
        let (engine, _) = makeEngine(settings: settings, corrections: ["teh": "the"])
        TypingHarness.type(engine, "teh")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testDisabledSentenceCapsLeavesLowercaseStart() {
        var settings = TypingSettings.default
        settings.autoCapitaliseSentences = false
        let (engine, _) = makeEngine(settings: settings)
        TypingHarness.type(engine, "Hello. ")
        TypingHarness.type(engine, "world")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testApostropheStaysInsideContractions() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "don't")
        XCTAssertEqual(engine.currentWord, "don't")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testUnknownContextAfterResetDoesNotCapitalise() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "world")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testStandaloneIKeepsWorkingAfterUndoAndAcrossPunctuation() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "i")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 1, insert: "I "))
        )
        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 2, insert: "i "))
        )
        XCTAssertFalse(engine.ignoreList.contains("i"))

        TypingHarness.type(engine, "i")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 1, insert: "I "))
        )

        engine.reset(expectingSentenceStart: false)
        TypingHarness.type(engine, "ok, i")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 1, insert: "I "))
        )

        for _ in 0..<6 {
            TypingHarness.type(engine, "i")
            XCTAssertEqual(
                engine.handle(.character(" ")),
                .rewrite(TextRewrite(deleteCount: 1, insert: "I "))
            )
        }
    }

    func testStandaloneIBeforePeriodBecomesCapitalI() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "i")
        XCTAssertEqual(
            engine.handle(.character(".")),
            .rewrite(TextRewrite(deleteCount: 1, insert: "I."))
        )
    }

    func testSpellCorrectionOnPeriodAndCommaBoundaries() {
        let (engine, _) = makeEngine(corrections: ["soimething": "something"])
        TypingHarness.type(engine, "soimething")
        XCTAssertEqual(
            engine.handle(.character(".")),
            .rewrite(TextRewrite(deleteCount: 10, insert: "something."))
        )

        engine.reset(expectingSentenceStart: false)
        TypingHarness.type(engine, "soimething")
        XCTAssertEqual(
            engine.handle(.character(",")),
            .rewrite(TextRewrite(deleteCount: 10, insert: "something,"))
        )
    }

    func testReturnSetsSentenceStartForTheNextWord() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "hello")
        XCTAssertEqual(engine.handle(.character("\n")), .passThrough)
        TypingHarness.type(engine, "and")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "And "))
        )
    }

    func testFreshFieldStartCapitalisesTheFirstWord() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: true)
        TypingHarness.type(engine, "and")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "And "))
        )
    }

    func testUserManagedIgnoreListLeavesWordUnchanged() {
        let (engine, _) = makeEngine(corrections: ["zid": "zip"])
        engine.ignoreList.insert("zid")
        TypingHarness.type(engine, "zid")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
    }

    func testMergedPersonalDictionaryStillMatchesDifferentCasing() {
        let (engine, _) = makeEngine(corrections: ["qwen": "when", "pensi": "pencil"])
        engine.ignoreList.replaceAll(
            PersonalDictionaryParser.merging(["Qwen", "pensi"], into: [])
        )
        TypingHarness.type(engine, "qwen")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        TypingHarness.type(engine, "PENSI")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.ignoreList.allWords, ["pensi", "qwen"])
    }

    func testUndoThenBackspaceRestoresWordSoTailIsNotSpellcheckedAlone() {
        let (engine, _) = makeEngine(corrections: [
            "dellta": "delta",
            "ta": "at",
        ])

        TypingHarness.type(engine, "dellta")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 6, insert: "delta "))
        )
        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 6, insert: "dellta "))
        )

        // Space, then l/t/a — leaves `del` on screen and in `currentWord`.
        for _ in 0..<4 {
            XCTAssertEqual(engine.handle(.backspace), .passThrough)
        }
        XCTAssertEqual(engine.currentWord, "del")

        TypingHarness.type(engine, "ta")
        XCTAssertEqual(engine.currentWord, "delta")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.recentText, "delta ")
    }

    func testBackspaceAcrossSpaceReentersPreviousWordForEditing() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "hello world ")
        XCTAssertEqual(engine.recentText, "hello world ")
        XCTAssertEqual(engine.currentWord, "")

        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertEqual(engine.currentWord, "world")
        XCTAssertEqual(engine.recentText, "hello ")

        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertEqual(engine.currentWord, "worl")
        TypingHarness.type(engine, "d")
        XCTAssertEqual(engine.currentWord, "world")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.recentText, "hello world ")
    }

    func testBackspaceIntoSentenceStartWordPreservesCapitalisation() {
        let (engine, _) = makeEngine()
        TypingHarness.type(engine, "Hello. ")
        TypingHarness.type(engine, "World ")
        XCTAssertEqual(engine.recentText, "Hello. World ")

        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertEqual(engine.currentWord, "World")
        XCTAssertEqual(engine.recentText, "Hello. ")
        XCTAssertTrue(engine.expectingSentenceStart)

        for _ in 0..<5 {
            XCTAssertEqual(engine.handle(.backspace), .passThrough)
        }
        XCTAssertEqual(engine.currentWord, "")
        XCTAssertEqual(engine.recentText, "Hello. ")
        XCTAssertTrue(engine.expectingSentenceStart)

        TypingHarness.type(engine, "next")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 4, insert: "Next "))
        )
    }

    func testMidWordResetSkipsAutocorrectOnlyUntilNextBoundary() {
        let (engine, _) = makeEngine(corrections: [
            "ta": "at",
            "teh": "the",
        ])
        engine.reset(expectingSentenceStart: false, skipAutocorrectUntilWordBoundary: true)

        TypingHarness.type(engine, "ta")
        XCTAssertEqual(engine.currentWord, "ta")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.recentText, "ta ")

        TypingHarness.type(engine, "teh")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "the "))
        )
    }

    func testResetAfterWhitespaceStillSpellchecksTheNextWord() {
        let (engine, _) = makeEngine(corrections: ["teh": "the"])
        engine.reset(expectingSentenceStart: false, skipAutocorrectUntilWordBoundary: false)
        TypingHarness.type(engine, "teh")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 3, insert: "the "))
        )
    }

    func testEmptyBackspaceThenRetypedFirstWordCapitalises() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: false)
        XCTAssertEqual(engine.handle(.backspace), .passThrough)
        XCTAssertTrue(engine.expectingSentenceStart)

        TypingHarness.type(engine, "hello")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "Hello "))
        )
        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 6, insert: "hello "))
        )

        for _ in 0..<6 {
            XCTAssertEqual(engine.handle(.backspace), .passThrough)
        }
        XCTAssertEqual(engine.currentWord, "")
        XCTAssertEqual(engine.recentText, "")
        XCTAssertTrue(engine.expectingSentenceStart)

        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testFreshFieldUndoAndDeleteFirstWordThenCapitalisesNext() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: true)

        TypingHarness.type(engine, "hello")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "Hello "))
        )
        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 6, insert: "hello "))
        )

        for _ in 0..<6 {
            XCTAssertEqual(engine.handle(.backspace), .passThrough)
        }
        XCTAssertEqual(engine.currentWord, "")
        XCTAssertEqual(engine.recentText, "")
        XCTAssertTrue(engine.expectingSentenceStart)

        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testUndoAndDeleteAfterPeriodStillCapitalisesNextWord() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: false)
        TypingHarness.type(engine, ". ")
        TypingHarness.type(engine, "hello")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "Hello "))
        )
        XCTAssertEqual(
            engine.handle(.backspace),
            .rewrite(TextRewrite(deleteCount: 6, insert: "hello "))
        )

        for _ in 0..<6 {
            XCTAssertEqual(engine.handle(.backspace), .passThrough)
        }
        XCTAssertEqual(engine.recentText, ". ")
        XCTAssertTrue(engine.expectingSentenceStart)

        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testSeededPeriodWithoutSpaceCapitalisesAfterFollowingSpace() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: false, recentText: "hello.")
        XCTAssertEqual(engine.recentText, "hello.")
        XCTAssertEqual(engine.handle(.character(" ")), .passThrough)
        XCTAssertEqual(engine.recentText, "hello. ")

        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testSeededPeriodWithSpaceCapitalisesNextWord() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: true, recentText: "hello. ")
        TypingHarness.type(engine, "world")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "World "))
        )
    }

    func testOpeningQuoteAfterPeriodCapitalisesQuotedWord() {
        let (engine, _) = makeEngine()
        engine.reset(expectingSentenceStart: false)
        TypingHarness.type(engine, "foo. \"hello")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "Hello "))
        )

        engine.reset(expectingSentenceStart: false)
        TypingHarness.type(engine, "foo. (hello")
        XCTAssertEqual(
            engine.handle(.character(" ")),
            .rewrite(TextRewrite(deleteCount: 5, insert: "Hello "))
        )
    }
}
