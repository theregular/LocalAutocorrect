/// Chooses a safe single-word spelling replacement from AppleSpell output.
///
/// `NSSpellChecker.correction(...)` sometimes returns `nil` even when
/// `checkSpelling` flags the word. In that case the top close guess is used.
public enum SpellingCandidatePicker {
    /// Returns a replacement for `word`, or `nil` when nothing safe is available.
    ///
    /// A rewrite is considered only when AppleSpell flags the token as misspelled.
    /// Both the direct `correction` and later guesses must be close matches.
    public static func bestCorrection(
        for word: String,
        correction: String?,
        guesses: [String],
        isMisspelled: Bool
    ) -> String? {
        guard isMisspelled else { return nil }

        if let correction {
            let trimmed = correction.trimmingCharacters(in: .whitespacesAndNewlines)
            if isAcceptable(trimmed, replacing: word) {
                return trimmed
            }
        }

        for guess in guesses {
            let trimmed = guess.trimmingCharacters(in: .whitespacesAndNewlines)
            if isAcceptable(trimmed, replacing: word) {
                return trimmed
            }
        }
        return nil
    }

    /// AppleSpell's confident `correction(...)` result: a different single word, not code.
    public static func isSafeSingleWord(_ candidate: String, replacing word: String) -> Bool {
        guard !candidate.isEmpty else { return false }
        guard candidate.caseInsensitiveCompare(word) != .orderedSame else { return false }
        guard !candidate.contains(where: \.isWhitespace) else { return false }
        guard !WordHeuristics.looksLikeCodeOrIdentifier(candidate) else { return false }
        return true
    }

    /// A candidate must be a different single word and close to the typed token.
    public static func isAcceptable(_ candidate: String, replacing word: String) -> Bool {
        guard !candidate.isEmpty else { return false }
        guard candidate.caseInsensitiveCompare(word) != .orderedSame else { return false }
        guard !candidate.contains(where: \.isWhitespace) else { return false }
        guard !WordHeuristics.looksLikeCodeOrIdentifier(candidate) else { return false }
        return isCloseMatch(word, candidate)
    }

    /// Transpositions and one- or two-edit typos are accepted; wild rewrites are not.
    public static func isCloseMatch(_ typed: String, _ candidate: String) -> Bool {
        let left = typed.lowercased()
        let right = candidate.lowercased()
        let distance = damerauLevenshtein(left, right)
        let limit = max(left.count, right.count) <= 3 ? 1 : 2
        return distance > 0 && distance <= limit
    }

    /// Optimal string alignment distance: insertions, deletions, substitutions, adjacent swaps.
    public static func damerauLevenshtein(_ a: String, _ b: String) -> Int {
        let s = Array(a)
        let t = Array(b)
        let n = s.count
        let m = t.count
        if n == 0 { return m }
        if m == 0 { return n }

        var previousPrevious = Array(0...m)
        var previous = Array(0...m)
        var current = Array(repeating: 0, count: m + 1)

        for i in 1...n {
            current[0] = i
            for j in 1...m {
                let cost = s[i - 1] == t[j - 1] ? 0 : 1
                current[j] = min(
                    previous[j] + 1,
                    current[j - 1] + 1,
                    previous[j - 1] + cost
                )
                if i > 1, j > 1, s[i - 1] == t[j - 2], s[i - 2] == t[j - 1] {
                    current[j] = min(current[j], previousPrevious[j - 2] + 1)
                }
            }
            previousPrevious = previous
            previous = current
            current = Array(repeating: 0, count: m + 1)
        }
        return previous[m]
    }
}
