/// Input events the host translates from keyboard / pointer activity.
public enum TypingInput: Equatable, Sendable {
    /// A printable character that may extend or complete the current word.
    case character(Character)
    /// Delete the character immediately before the caret.
    case backspace
    /// Caret moved, a shortcut fired, the app changed, or Secure Input engaged.
    case reset
}

/// Host-facing result of feeding one input into the engine.
public enum TypingDecision: Equatable, Sendable {
    /// Deliver the original event. Engine state is already updated.
    case passThrough
    /// Swallow the original event and apply `rewrite` to the focused field.
    case rewrite(TextRewrite)
}

/// A delete-then-insert edit, expressed in user-perceived characters.
public struct TextRewrite: Equatable, Sendable {
    /// How many characters immediately before the caret should be deleted.
    public let deleteCount: Int
    /// Text to insert after the deletion.
    public let insert: String

    public init(deleteCount: Int, insert: String) {
        self.deleteCount = deleteCount
        self.insert = insert
    }
}

/// Pure, unit-testable typing intelligence: buffer, capitalisation, spelling, undo.
///
/// The host is responsible for turning `TypingDecision.rewrite` into synthetic
/// key events. This type never talks to AppKit, CGEvent, or the network.
public final class TypingEngine {
    public var settings: TypingSettings
    public let ignoreList: SessionIgnoreList

    public private(set) var currentWord: String = ""
    public private(set) var recentText: String = ""
    /// `true` when the next word should be treated as the start of a sentence.
    public private(set) var expectingSentenceStart: Bool = true

    private let spellChecker: SpellChecking
    private var pendingUndo: PendingCorrection?
    private let recentTextLimit = 160
    /// Sentence-start state at the last reset, used when Backspace re-enters the first buffered word.
    private var bufferStartedAtSentenceStart = true
    /// After a caret jump into the middle of a word, leave that partial word uncorrected.
    private var skipAutocorrectUntilWordBoundary = false

    private struct PendingCorrection: Equatable {
        let original: String
        let replacement: String
        let boundary: String
    }

    public init(
        settings: TypingSettings = .default,
        spellChecker: SpellChecking,
        ignoreList: SessionIgnoreList = SessionIgnoreList()
    ) {
        self.settings = settings
        self.spellChecker = spellChecker
        self.ignoreList = ignoreList
    }

    /// Drop rolling context.
    ///
    /// - Parameter expectingSentenceStart: Pass `true` after Return, a fresh field,
    ///   or when Accessibility reports the caret at the start of the field or line.
    ///   Pass `false` when the caret landed in the middle of existing text.
    /// - Parameter skipAutocorrectUntilWordBoundary: Pass `true` when Accessibility
    ///   shows a word character immediately before the caret. The engine then leaves
    ///   the current partial word unchanged until the next word boundary.
    /// - Parameter recentText: Text immediately before the caret, typically the
    ///   Accessibility `beforeCaret` prefix. Capped to `recentTextLimit`.
    public func reset(
        expectingSentenceStart: Bool = false,
        skipAutocorrectUntilWordBoundary: Bool = false,
        recentText: String = ""
    ) {
        currentWord = ""
        self.recentText = String(recentText.suffix(recentTextLimit))
        pendingUndo = nil
        self.expectingSentenceStart = expectingSentenceStart
        self.bufferStartedAtSentenceStart = expectingSentenceStart
        self.skipAutocorrectUntilWordBoundary = skipAutocorrectUntilWordBoundary
    }

    public func handle(_ input: TypingInput) -> TypingDecision {
        switch input {
        case .reset:
            reset(expectingSentenceStart: false)
            return .passThrough
        case .backspace:
            return handleBackspace()
        case .character(let character):
            return handleCharacter(character)
        }
    }

    // MARK: - Input

    private func handleBackspace() -> TypingDecision {
        if let pending = pendingUndo {
            pendingUndo = nil
            // Revert this one correction only. The ignore list is user-managed
            // and is never updated automatically from Backspace.

            let correctedVisible = pending.replacement + pending.boundary
            let restored = pending.original + pending.boundary
            currentWord = ""
            replaceSuffix(correctedVisible, with: restored)
            expectingSentenceStart = pending.boundary == "\n" || pending.boundary == "\r"

            return .rewrite(
                TextRewrite(deleteCount: correctedVisible.count, insert: restored)
            )
        }

        if !currentWord.isEmpty {
            currentWord.removeLast()
        } else if !recentText.isEmpty {
            recentText.removeLast()
            restoreTrailingWordFromRecentText()
        } else {
            expectingSentenceStart = true
            bufferStartedAtSentenceStart = true
        }
        return .passThrough
    }

    /// After deleting from `recentText`, pull a trailing word back into `currentWord`.
    ///
    /// Completing a word clears `currentWord`, so the next Backspace would otherwise
    /// nibble `recentText` one character at a time and leave only the newly typed tail
    /// eligible for spellcheck (`dellta ` → undo → Backspace ×4 → `ta` → `at`).
    private func restoreTrailingWordFromRecentText() {
        if let split = WordHeuristics.splitTrailingWord(in: recentText) {
            recentText = split.prefix
            currentWord = split.word
            if recentText.isEmpty {
                expectingSentenceStart = bufferStartedAtSentenceStart
            } else {
                expectingSentenceStart = SentenceContext.isSentenceStart(beforeCaret: recentText)
            }
        } else {
            expectingSentenceStart = SentenceContext.isSentenceStart(beforeCaret: recentText)
        }
    }

    private func handleCharacter(_ character: Character) -> TypingDecision {
        pendingUndo = nil

        if WordHeuristics.isWordCharacter(character, currentWord: currentWord) {
            currentWord.append(character)
            return .passThrough
        }

        return completeWord(boundary: character)
    }

    // MARK: - Word completion

    private func completeWord(boundary: Character) -> TypingDecision {
        let original = currentWord
        let boundaryText = String(boundary)
        let startsNewSentence = boundary == "\n" || boundary == "\r"

        guard !original.isEmpty else {
            skipAutocorrectUntilWordBoundary = false
            appendRecent(boundaryText)
            if startsNewSentence {
                expectingSentenceStart = true
            }
            return .passThrough
        }

        if skipAutocorrectUntilWordBoundary {
            skipAutocorrectUntilWordBoundary = false
            currentWord = ""
            expectingSentenceStart = startsNewSentence
            appendRecent(original + boundaryText)
            return .passThrough
        }

        // First completed word of this buffer: remember whether it was a sentence start
        // so undoing and deleting it can restore capitalisation for the next first word.
        if recentText.isEmpty, expectingSentenceStart {
            bufferStartedAtSentenceStart = true
        }

        let replacement = proposedReplacement(for: original)
        currentWord = ""
        expectingSentenceStart = startsNewSentence

        if replacement != original {
            pendingUndo = PendingCorrection(
                original: original,
                replacement: replacement,
                boundary: boundaryText
            )
            appendRecent(replacement + boundaryText)
            return .rewrite(
                TextRewrite(deleteCount: original.count, insert: replacement + boundaryText)
            )
        }

        appendRecent(original + boundaryText)
        return .passThrough
    }

    /// Apply i-caps, double-caps, spelling, then sentence-start capitalisation.
    func proposedReplacement(for original: String) -> String {
        // Built-in pronoun rules always run, even if a stale ignore entry exists.
        var word = original
        var appliedStandaloneI = false
        if settings.autoCapitaliseStandaloneI,
           let capped = WordHeuristics.standaloneIReplacement(for: word)
        {
            word = capped
            appliedStandaloneI = true
        }

        if ignoreList.contains(original) {
            // User-managed ignore: leave the token alone after pronoun rules.
            return word
        }

        let looksLikeCode = WordHeuristics.looksLikeCodeOrIdentifier(original)

        if settings.fixDoubleCaps, let fixed = WordHeuristics.doubleCapsReplacement(for: word) {
            word = fixed
        }

        if settings.autoCorrectSpelling,
           !appliedStandaloneI,
           !looksLikeCode,
           word.count >= 2,
           !ignoreList.contains(word),
           let suggestion = spellChecker.correction(for: word),
           isSafeSuggestion(suggestion, replacing: word)
        {
            word = suggestion
        }

        return applySentenceCapitalisation(to: word)
    }

    private func applySentenceCapitalisation(to word: String) -> String {
        guard settings.autoCapitaliseSentences else { return word }
        guard isAtSentenceStart else { return word }
        guard !WordHeuristics.looksLikeCodeOrIdentifier(word) else { return word }
        guard let first = word.first, first.isLowercase else { return word }
        return WordHeuristics.capitalisingFirstLetter(of: word)
    }

    private var isAtSentenceStart: Bool {
        expectingSentenceStart || SentenceContext.isSentenceStart(recentText: recentText)
    }

    private func isSafeSuggestion(_ suggestion: String, replacing word: String) -> Bool {
        let trimmed = suggestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard trimmed.caseInsensitiveCompare(word) != .orderedSame else { return false }
        guard !trimmed.contains(where: \.isWhitespace) else { return false }
        guard !WordHeuristics.looksLikeCodeOrIdentifier(trimmed) else { return false }
        return true
    }

    private func appendRecent(_ text: String) {
        recentText.append(text)
        if recentText.count > recentTextLimit {
            recentText = String(recentText.suffix(recentTextLimit))
        }
    }

    private func replaceSuffix(_ suffix: String, with replacement: String) {
        if recentText.hasSuffix(suffix) {
            recentText.removeLast(suffix.count)
            appendRecent(replacement)
        } else {
            recentText = replacement
        }
    }
}
