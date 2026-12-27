/// Builds the strict one-shot polish prompt sent to a local MLX model.
public enum PolishPromptBuilder {
    /// System instructions: correct mechanics only, preserve meaning and layout.
    public static let systemInstructions = """
        You are a local grammar, spelling, capitalisation, and punctuation corrector.
        Fix only spelling, capitalisation, punctuation, and grammar.
        Keep the user's exact meaning, tone, wording choices, and line breaks.
        Do not add, remove, reorder, translate, summarise, or explain anything.
        Do not wrap the result in quotes, markdown, or code fences.
        Return ONLY the corrected text with no commentary.
        """

    /// User message that carries the original field or selection text.
    public static func userMessage(for text: String) -> String {
        """
        Correct the following text. Return ONLY the corrected text.

        \(text)
        """
    }

    /// Single-string prompt used by tests and by hosts that cannot send chat turns.
    public static func prompt(for text: String) -> String {
        """
        \(systemInstructions)

        \(userMessage(for: text))
        """
    }
}
