/// Pure evaluation of Accessibility field state after a caret move.
///
/// Unknown reads never guess sentence-start. Electron and Chromium often fail
/// to expose `AXValue` or `AXSelectedTextRange`; treating that as a fresh field
/// would capitalise mid-sentence words.
public enum CaretContext {
    public struct Evaluation: Equatable, Sendable {
        /// `true` when the next word should be capitalised.
        public let expectingSentenceStart: Bool
        /// `true` when the caret sits inside an existing word.
        public let caretIsInsideWord: Bool

        public init(expectingSentenceStart: Bool, caretIsInsideWord: Bool) {
            self.expectingSentenceStart = expectingSentenceStart
            self.caretIsInsideWord = caretIsInsideWord
        }
    }

    /// AX could not confirm the field contents or caret.
    public static let unknown = Evaluation(
        expectingSentenceStart: false,
        caretIsInsideWord: false
    )

    /// Decide sentence-start and mid-word state from an optional AX snapshot.
    ///
    /// - Returns `unknown` when `value` or `caretUTF16` is missing.
    /// - Returns sentence-start when AX confirmed an empty field or caret `0`.
    /// - Otherwise uses the UTF-16 prefix before the caret.
    public static func evaluate(value: String?, caretUTF16: Int?) -> Evaluation {
        guard let value, let caretUTF16 else { return unknown }

        if value.isEmpty || caretUTF16 <= 0 {
            return Evaluation(expectingSentenceStart: true, caretIsInsideWord: false)
        }

        let prefix = utf16Prefix(of: value, caretUTF16: caretUTF16)
        return Evaluation(
            expectingSentenceStart: SentenceContext.isSentenceStart(beforeCaret: prefix),
            caretIsInsideWord: WordHeuristics.prefixEndsInsideWord(prefix)
        )
    }

    /// Text before a UTF-16 caret offset, matching Accessibility range locations.
    public static func utf16Prefix(of value: String, caretUTF16: Int) -> String {
        let units = Array(value.utf16)
        let clamped = min(max(caretUTF16, 0), units.count)
        return String(decoding: units.prefix(clamped), as: UTF16.self)
    }
}
