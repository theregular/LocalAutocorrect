/// Local spell-checking surface used by the typing engine.
///
/// The macOS app backs this with `NSSpellChecker` / AppleSpell. Tests inject a
/// deterministic mock so the core logic can run on any Swift platform.
public protocol SpellChecking: AnyObject {
    /// Returns a single replacement for `word`, or `nil` when the word should be left alone.
    func correction(for word: String) -> String?

    /// Persist `word` in the local user dictionary so later checks accept it.
    func learnWord(_ word: String)
}

/// Spell checker that never proposes a change. Useful when spelling is disabled.
public final class NoOpSpellChecker: SpellChecking {
    public init() {}

    public func correction(for word: String) -> String? { nil }

    public func learnWord(_ word: String) {}
}
