import TypingIntelligence

final class MockSpellChecker: SpellChecking {
    var corrections: [String: String]
    private(set) var learned: [String] = []

    init(corrections: [String: String] = [:]) {
        self.corrections = corrections
    }

    func correction(for word: String) -> String? {
        corrections[word] ?? corrections[word.lowercased()]
    }

    func learnWord(_ word: String) {
        learned.append(word)
    }
}

enum TypingHarness {
    @discardableResult
    static func type(_ engine: TypingEngine, _ text: String) -> [TypingDecision] {
        text.map { engine.handle(.character($0)) }
    }

    static func lastRewrite(_ decisions: [TypingDecision]) -> TextRewrite? {
        for decision in decisions.reversed() {
            if case .rewrite(let rewrite) = decision {
                return rewrite
            }
        }
        return nil
    }
}
