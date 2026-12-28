import Foundation

/// Parses and merges user-managed personal dictionary entries.
///
/// Matching is case-insensitive. Stored words keep the exact casing the user typed.
public enum PersonalDictionaryParser {
    /// Split comma- or newline-separated input, trim, drop empties, and
    /// deduplicate case-insensitively while keeping the first typed casing.
    public static func parse(_ input: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",\n\r")
        var seen = Set<String>()
        var words: [String] = []
        for raw in input.components(separatedBy: separators) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if seen.insert(key).inserted {
                words.append(trimmed)
            }
        }
        return words
    }

    /// Merge `words` into `existing`. Incoming casing replaces an earlier
    /// spelling of the same case-insensitive word. Result is sorted case-insensitively.
    public static func merging(_ words: [String], into existing: [String]) -> [String] {
        var ordered: [String] = []
        var indexByKey: [String: Int] = [:]

        func upsert(_ word: String) {
            let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let key = trimmed.lowercased()
            if let index = indexByKey[key] {
                ordered[index] = trimmed
            } else {
                indexByKey[key] = ordered.count
                ordered.append(trimmed)
            }
        }

        for word in existing {
            upsert(word)
        }
        for word in words {
            upsert(word)
        }
        return ordered.sorted { $0.lowercased() < $1.lowercased() }
    }

    /// Remove `word` from `existing` with a case-insensitive match.
    public static func removing(_ word: String, from existing: [String]) -> [String] {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let remaining = existing.filter { candidate in
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return false }
            if key.isEmpty { return true }
            return trimmed.lowercased() != key
        }
        return merging([], into: remaining)
    }

    /// Case-insensitive membership test that ignores surrounding whitespace.
    public static func contains(_ word: String, in existing: [String]) -> Bool {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return false }
        return existing.contains {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
        }
    }
}
