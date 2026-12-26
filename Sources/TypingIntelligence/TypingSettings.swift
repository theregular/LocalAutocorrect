/// Feature flags for the typing engine. All processing stays on-device.
public struct TypingSettings: Equatable, Sendable {
    /// Capitalise the first letter after sentence-ending punctuation or a newline.
    public var autoCapitaliseSentences: Bool
    /// Ask the local spell checker for a replacement when a word is completed.
    public var autoCorrectSpelling: Bool
    /// Rewrite accidental double-initial capitals such as `THis` → `This`.
    public var fixDoubleCaps: Bool
    /// Capitalise standalone `i` and contractions such as `i'm` → `I'm`.
    public var autoCapitaliseStandaloneI: Bool
    /// When the user undoes a correction with Backspace, remember the original word.
    public var learnOnUndo: Bool

    public init(
        autoCapitaliseSentences: Bool = true,
        autoCorrectSpelling: Bool = true,
        fixDoubleCaps: Bool = true,
        autoCapitaliseStandaloneI: Bool = true,
        learnOnUndo: Bool = true
    ) {
        self.autoCapitaliseSentences = autoCapitaliseSentences
        self.autoCorrectSpelling = autoCorrectSpelling
        self.fixDoubleCaps = fixDoubleCaps
        self.autoCapitaliseStandaloneI = autoCapitaliseStandaloneI
        self.learnOnUndo = learnOnUndo
    }

    public static let `default` = TypingSettings()
}
