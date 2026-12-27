/// Pure evaluation of Accessibility field state after a caret move.
///
/// Unknown reads never guess sentence-start. Electron and Chromium often fail
/// to expose `AXValue` or `AXSelectedTextRange`; treating that as a fresh field
/// would capitalise mid-sentence words.
public enum CaretContext {
    /// Matches `TypingEngine`'s rolling `recentText` cap.
    public static let recentTextPrefixLimit = 160

    public struct Evaluation: Equatable, Sendable {
        /// `true` when the next word should be capitalised.
        public let expectingSentenceStart: Bool
        /// `true` when the caret sits inside an existing word.
        public let caretIsInsideWord: Bool
        /// Last ~160 characters before the caret, or `""` when AX is unknown.
        public let recentTextPrefix: String
        /// `true` when Accessibility confirmed the field value and caret.
        public let isKnown: Bool

        public init(
            expectingSentenceStart: Bool,
            caretIsInsideWord: Bool,
            recentTextPrefix: String = "",
            isKnown: Bool = true
        ) {
            self.expectingSentenceStart = expectingSentenceStart
            self.caretIsInsideWord = caretIsInsideWord
            self.recentTextPrefix = recentTextPrefix
            self.isKnown = isKnown
        }
    }

    /// AX could not confirm the field contents or caret.
    public static let unknown = Evaluation(
        expectingSentenceStart: false,
        caretIsInsideWord: false,
        recentTextPrefix: "",
        isKnown: false
    )

    /// Decide sentence-start and mid-word state from an optional AX snapshot.
    ///
    /// - Returns `unknown` when `value` or `caretUTF16` is missing.
    /// - Returns sentence-start when AX confirmed an empty field or caret `0`.
    /// - Otherwise uses the UTF-16 prefix before the caret.
    public static func evaluate(value: String?, caretUTF16: Int?) -> Evaluation {
        guard let value, let caretUTF16 else { return unknown }

        if value.isEmpty || caretUTF16 <= 0 {
            return Evaluation(
                expectingSentenceStart: true,
                caretIsInsideWord: false,
                recentTextPrefix: "",
                isKnown: true
            )
        }

        let prefix = utf16Prefix(of: value, caretUTF16: caretUTF16)
        return Evaluation(
            expectingSentenceStart: SentenceContext.isSentenceStart(beforeCaret: prefix),
            caretIsInsideWord: WordHeuristics.prefixEndsInsideWord(prefix),
            recentTextPrefix: cappedPrefix(prefix),
            isKnown: true
        )
    }

    /// Evaluate a confirmed prefix obtained from the Text Marker API.
    ///
    /// An empty prefix is a known sentence start. This path is used only after
    /// Accessibility confirmed the text before the caret; missing marker reads
    /// must stay `unknown` and never call this with a guessed empty string.
    public static func evaluate(prefixBeforeCaret: String) -> Evaluation {
        if prefixBeforeCaret.isEmpty {
            return Evaluation(
                expectingSentenceStart: true,
                caretIsInsideWord: false,
                recentTextPrefix: "",
                isKnown: true
            )
        }
        return Evaluation(
            expectingSentenceStart: SentenceContext.isSentenceStart(beforeCaret: prefixBeforeCaret),
            caretIsInsideWord: WordHeuristics.prefixEndsInsideWord(prefixBeforeCaret),
            recentTextPrefix: cappedPrefix(prefixBeforeCaret),
            isKnown: true
        )
    }

    /// Evaluate a clipboard tail when Accessibility cannot read the field.
    public static func evaluate(pastedTail: String) -> Evaluation {
        Evaluation(
            expectingSentenceStart: SentenceContext.isSentenceStart(beforeCaret: pastedTail),
            caretIsInsideWord: WordHeuristics.prefixEndsInsideWord(pastedTail),
            recentTextPrefix: cappedPrefix(pastedTail),
            isKnown: false
        )
    }

    /// Keep only the trailing window the engine can store.
    public static func cappedPrefix(_ prefix: String) -> String {
        String(prefix.suffix(recentTextPrefixLimit))
    }

    /// Text before a UTF-16 caret offset, matching Accessibility range locations.
    public static func utf16Prefix(of value: String, caretUTF16: Int) -> String {
        let units = Array(value.utf16)
        let clamped = min(max(caretUTF16, 0), units.count)
        return String(decoding: units.prefix(clamped), as: UTF16.self)
    }
}
