/// Decides whether the next typed word begins a sentence.
public enum SentenceContext {
    /// Opening quotes and brackets that may follow sentence-ending punctuation.
    private static let openingQuotesAndBrackets: Set<Character> = [
        "\"", "“", "'", "‘", "(", "[",
    ]

    /// Common abbreviations whose trailing period is not a sentence end.
    public static let abbreviations: Set<String> = [
        "e.g", "i.e", "etc", "vs", "viz", "cf",
        "mr", "mrs", "ms", "dr", "prof", "sr", "jr", "st",
        "ave", "blvd", "rd",
        "inc", "ltd", "co", "corp",
        "fig", "al", "approx", "dept", "est", "min", "max", "no", "vol", "rev",
        "gen", "col", "sgt", "capt", "lt",
        "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec",
        "u.s", "u.k", "u.n", "e.u",
        "a.m", "p.m", "am", "pm",
        "mt", "ft", "in", "oz", "lb", "kg",
    ]

    /// `recentText` is the text typed since the last buffer reset, not including the current word.
    ///
    /// Empty `recentText` is not treated as a sentence start here. The engine tracks
    /// fresh-field / Return / Accessibility caret state separately.
    public static func isSentenceStart(recentText: String) -> Bool {
        if recentText.isEmpty { return false }

        if let last = recentText.last, last == "\n" || last == "\r" {
            return true
        }

        var trimmed = recentText
        var sawHorizontalWhitespace = false
        // `foo. "hello` / `foo. (hello`: opening quotes and brackets sit after
        // the terminator, so strip them before looking for whitespace + `.!?`.
        while true {
            var stripped = false
            while let last = trimmed.last, last == " " || last == "\t" {
                sawHorizontalWhitespace = true
                trimmed.removeLast()
                stripped = true
            }
            while let last = trimmed.last, openingQuotesAndBrackets.contains(last) {
                trimmed.removeLast()
                stripped = true
            }
            if !stripped { break }
        }
        guard sawHorizontalWhitespace, let terminator = trimmed.last else { return false }
        guard terminator == "." || terminator == "!" || terminator == "?" else { return false }

        if terminator == "!" || terminator == "?" {
            return true
        }

        trimmed.removeLast() // drop the period
        let token = trailingToken(in: trimmed)
        if token.isEmpty { return true }
        if isAbbreviation(token) { return false }
        if token.contains(where: \.isNumber) { return false }
        if looksLikeURLOrPath(trimmed) { return false }
        return true
    }

    static func trailingToken(in text: String) -> String {
        var token = ""
        for character in text.reversed() {
            if character.isLetter || character.isNumber || character == "." || character == "'" || character == "’" {
                token.insert(character, at: token.startIndex)
            } else {
                break
            }
        }
        return token
    }

    static func isAbbreviation(_ token: String) -> Bool {
        let lowered = token.lowercased()
        if abbreviations.contains(lowered) { return true }

        // Single-letter initials: `A.` `J.`
        if token.count == 1, token.first?.isLetter == true { return true }

        // Dotted initials: `U.S` `e.g` `Ph.D` handled loosely as letter-dot-letter.
        let parts = lowered.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count >= 2, parts.allSatisfy({ $0.count == 1 && $0.first?.isLetter == true }) {
            return true
        }

        return false
    }

    static func looksLikeURLOrPath(_ text: String) -> Bool {
        let tail = trailingToken(in: text).isEmpty ? text : String(text.suffix(64))
        if tail.contains("://") { return true }
        if tail.contains("/") || tail.contains("\\") { return true }
        if tail.contains("@") { return true }
        if tail.contains("www.") { return true }
        return false
    }

    /// Decide sentence-start from the text immediately before the caret.
    ///
    /// Used when Accessibility can read the focused field after a click or app switch.
    public static func isSentenceStart(beforeCaret prefix: String) -> Bool {
        if prefix.isEmpty { return true }
        if let last = prefix.last, last == "\n" || last == "\r" { return true }

        var trimmedTrailing = prefix
        while let last = trimmedTrailing.last, last == " " || last == "\t" {
            trimmedTrailing.removeLast()
        }
        if trimmedTrailing.isEmpty { return true }
        if let last = trimmedTrailing.last, last == "\n" || last == "\r" { return true }

        // Reuse the typed-buffer rules, which expect trailing whitespace after `.!?`.
        if prefix.last == " " || prefix.last == "\t" {
            return isSentenceStart(recentText: prefix)
        }
        return false
    }
}
