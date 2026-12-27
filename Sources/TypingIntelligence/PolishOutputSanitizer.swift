import Foundation

/// Cleans model output and rejects results that would clobber the original text.
public enum PolishOutputSanitizer {
    /// Return cleaned text, or `nil` when the original should be left untouched.
    public static func sanitize(original: String, output: String) -> String? {
        var text = stripThinkTags(output)
        text = stripOuterFences(text, original: original)
        text = stripOuterQuotes(text, original: original)
        text = restoreSurroundingNewlines(original: original, output: text)

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard !isWildlyDivergent(original: original, output: text) else { return nil }
        return text
    }

    /// Remove Qwen-style `<think>…</think>` reasoning blocks, including an unclosed tag.
    public static func stripThinkTags(_ output: String) -> String {
        var text = output
        let pattern = #"<think>[\s\S]*?</think>"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            text = regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
        }
        if let open = text.range(of: "<think>", options: [.caseInsensitive]) {
            text = String(text[..<open.lowerBound])
        }
        text = text.replacingOccurrences(
            of: "</think>",
            with: "",
            options: [.caseInsensitive]
        )
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func stripOuterFences(_ output: String, original: String) -> String {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let originalTrimmed = original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```"), !originalTrimmed.hasPrefix("```") else {
            return output.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var lines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.count >= 2 else { return trimmed }
        lines.removeFirst()
        if let last = lines.last, last.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
            lines.removeLast()
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func stripOuterQuotes(_ output: String, original: String) -> String {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let originalTrimmed = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let pairs: [(Character, Character)] = [
            ("\"", "\""),
            ("'", "'"),
            ("“", "”"),
            ("‘", "’"),
        ]
        for (open, close) in pairs {
            guard trimmed.count >= 2,
                  trimmed.first == open,
                  trimmed.last == close
            else {
                continue
            }
            let originalWrapped = originalTrimmed.first == open && originalTrimmed.last == close
            if originalWrapped { return trimmed }
            return String(trimmed.dropFirst().dropLast())
        }
        return trimmed
    }

    static func restoreSurroundingNewlines(original: String, output: String) -> String {
        var text = output
        if original.hasPrefix("\n"), !text.hasPrefix("\n") {
            text = "\n" + text
        }
        if original.hasSuffix("\n"), !text.hasSuffix("\n") {
            text += "\n"
        }
        return text
    }

    /// Reject empty, exploded, collapsed, or semantically unrelated rewrites.
    static func isWildlyDivergent(original: String, output: String) -> Bool {
        let originalTrimmed = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let outputTrimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if originalTrimmed.isEmpty || outputTrimmed.isEmpty { return true }

        let originalCount = originalTrimmed.count
        let outputCount = outputTrimmed.count
        if outputCount > max(originalCount * 2 + 40, originalCount + 160) {
            return true
        }
        if originalCount >= 24, outputCount * 3 < originalCount {
            return true
        }

        let originalWords = wordSet(originalTrimmed)
        let outputWords = wordSet(outputTrimmed)
        if originalWords.count >= 6 {
            let overlap = originalWords.intersection(outputWords).count
            if Double(overlap) / Double(originalWords.count) < 0.35 {
                return true
            }
        }
        return false
    }

    private static func wordSet(_ text: String) -> Set<String> {
        let parts = text.lowercased().split { !$0.isLetter && !$0.isNumber }
        return Set(parts.map(String.init).filter { $0.count > 1 })
    }
}
