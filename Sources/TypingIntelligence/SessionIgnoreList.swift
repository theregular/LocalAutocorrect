/// In-memory ignore list for words the user rejected by undoing a correction.
///
/// Matching is case-insensitive. The list lives for the process lifetime unless
/// the host persists it.
public final class SessionIgnoreList: @unchecked Sendable {
    private var words: Set<String>

    public init(words: [String] = []) {
        self.words = Set(words.map { $0.lowercased() })
    }

    public func contains(_ word: String) -> Bool {
        words.contains(word.lowercased())
    }

    public func insert(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        words.insert(trimmed.lowercased())
    }

    public func remove(_ word: String) {
        words.remove(word.lowercased())
    }

    /// Replace the list with the user-managed config contents.
    public func replaceAll(_ newWords: [String]) {
        words = Set(
            newWords
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
    }

    public var allWords: [String] {
        words.sorted()
    }
}
