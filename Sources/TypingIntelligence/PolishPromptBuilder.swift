/// Builds the strict one-shot polish prompt sent to a local MLX model.
public enum PolishPromptBuilder {
    /// Markers that wrap the source text so the model can separate it from the instructions.
    public static let textStartMarker = "<<<TEXT>>>"
    public static let textEndMarker = "<<<END>>>"

    /// Correction rules. Sent in the user turn because some chat templates reject a system role.
    public static let systemInstructions = """
        You are a local grammar, spelling, capitalisation, and punctuation corrector.
        Fix only spelling, capitalisation, punctuation, and grammar.
        Keep the user's exact meaning, tone, wording choices, and line breaks.
        Do not add, remove, reorder, translate, summarise, or explain anything.
        Do not wrap the result in quotes, markdown, or code fences.
        Return ONLY the corrected text with no commentary, labels, or preamble.
        """

    /// User message that carries the original field or selection text.
    public static func userMessage(for text: String) -> String {
        """
        Correct only the text inside the markers below.
        Return ONLY the corrected text. Do not repeat the markers.

        \(textStartMarker)
        \(text)
        \(textEndMarker)
        """
    }

    /// Single user-turn prompt for chat templates that cannot take a system role.
    public static func prompt(for text: String) -> String {
        """
        \(systemInstructions)

        \(userMessage(for: text))
        """
    }
}
