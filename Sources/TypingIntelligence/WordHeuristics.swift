/// Classification helpers that keep the engine away from code, paths, and identifiers.
public enum WordHeuristics {
    /// Characters that always belong inside a token (paths, emails, snake_case).
    private static let alwaysWordScalars: Set<Character> = [
        "_", "/", "\\", "@", ":", "#",
    ]

    /// Straight and curly apostrophes used in contractions.
    public static let apostrophes: Set<Character> = ["'", "’"]

    /// Returns whether `character` should extend `currentWord` rather than end it.
    public static func isWordCharacter(_ character: Character, currentWord: String) -> Bool {
        if character.isLetter || character.isNumber {
            return true
        }
        if alwaysWordScalars.contains(character) {
            return true
        }
        if apostrophes.contains(character) {
            // Leading apostrophe is treated as punctuation (`'hello`).
            return !currentWord.isEmpty
        }
        if character == "-" {
            // Keep hyphenated English words together (`well-known`).
            return !currentWord.isEmpty
        }
        if character == "." {
            return periodContinuesWord(currentWord)
        }
        return false
    }

    /// A period stays inside the token for versions, URLs, emails, and initials (`e.g`).
    public static func periodContinuesWord(_ currentWord: String) -> Bool {
        guard !currentWord.isEmpty else { return false }
        if currentWord.contains(where: { $0.isNumber }) { return true }
        if currentWord.contains(where: { "/\\@:_".contains($0) }) { return true }
        if currentWord.contains(".") { return true }
        // Single-letter token: `e` + `.` → `e.` so `e.g.` stays one token.
        // Standalone `i` is a word, so `i.` must end the word and become `I.`
        if currentWord.count == 1, currentWord.first?.isLetter == true {
            return currentWord.lowercased() != "i"
        }
        return false
    }

    /// Words that should never be spell-corrected or recapitalised.
    public static func looksLikeCodeOrIdentifier(_ word: String) -> Bool {
        guard !word.isEmpty else { return false }

        if word.contains(where: \.isNumber) { return true }
        if word.contains(where: { "/\\@._:#$%&+=<>[]{}|`~".contains($0) }) { return true }
        if word.contains("_") { return true }

        // camelCase or PascalCase with an internal capital (`fooBar`, `NSSpellChecker`).
        if hasInternalCapital(word) { return true }

        // ALL-CAPS acronyms (`API`, `HTTP`). A single capital letter is normal prose.
        let letters = word.filter(\.isLetter)
        if letters.count >= 2, letters.allSatisfy(\.isUppercase) { return true }

        return false
    }

    /// `true` when a lowercase letter is followed later by an uppercase letter,
    /// or an uppercase letter is followed by lowercase then uppercase (`NSC` style).
    public static func hasInternalCapital(_ word: String) -> Bool {
        let chars = Array(word)
        guard chars.count >= 2 else { return false }

        var sawLower = false
        for (index, character) in chars.enumerated() {
            if character.isLowercase {
                sawLower = true
            } else if character.isUppercase, index > 0, sawLower {
                return true
            }
        }

        // `NSSpellChecker`: starts with two capitals, then lowercase, then another capital.
        if chars.count >= 3,
           chars[0].isUppercase,
           chars[1].isUppercase,
           chars.dropFirst(2).contains(where: \.isUppercase)
        {
            return true
        }

        return false
    }

    /// Accidental double-initial capitals: `THis`, `THe`. Leaves acronyms alone.
    public static func doubleCapsReplacement(for word: String) -> String? {
        let chars = Array(word)
        guard chars.count >= 3 else { return nil }
        guard chars[0].isUppercase, chars[1].isUppercase else { return nil }

        let tail = chars.dropFirst(2)
        guard tail.allSatisfy({ $0.isLowercase || apostrophes.contains($0) || $0 == "-" }) else {
            return nil
        }
        guard tail.contains(where: \.isLowercase) else { return nil }

        // Acronym + plural / short suffix: `IDs`, `APIs`, `URLs`, `OSes`.
        let tailLetters = String(tail.filter(\.isLetter))
        if tailLetters == "s" || tailLetters == "es" { return nil }

        var fixed = chars
        fixed[1] = Character(String(fixed[1]).lowercased())
        return String(fixed)
    }

    /// Standalone `i` and common contractions, including curly apostrophes.
    public static func standaloneIReplacement(for word: String) -> String? {
        switch word {
        case "i": return "I"
        case "i'm", "i’m": return word.replacingCharacters(in: word.startIndex...word.startIndex, with: "I")
        case "i've", "i’ve": return word.replacingCharacters(in: word.startIndex...word.startIndex, with: "I")
        case "i'll", "i’ll": return word.replacingCharacters(in: word.startIndex...word.startIndex, with: "I")
        case "i'd", "i’d": return word.replacingCharacters(in: word.startIndex...word.startIndex, with: "I")
        default: return nil
        }
    }

    /// Capitalise the first letter of `word` when it is lowercase.
    public static func capitalisingFirstLetter(of word: String) -> String {
        guard let first = word.first, first.isLowercase else { return word }
        return String(first).uppercased() + word.dropFirst()
    }

    /// Split `text` into the prefix before its trailing word, if it ends inside a word.
    ///
    /// Word boundaries follow `isWordCharacter(_:currentWord:)`, so contractions,
    /// hyphenated words, versions, and initials stay intact.
    public static func splitTrailingWord(in text: String) -> (prefix: String, word: String)? {
        var word = ""
        var wordStart = text.startIndex
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if isWordCharacter(character, currentWord: word) {
                if word.isEmpty {
                    wordStart = index
                }
                word.append(character)
            } else {
                word = ""
            }
            index = text.index(after: index)
        }
        guard !word.isEmpty else { return nil }
        return (String(text[..<wordStart]), word)
    }

    /// `true` when the text immediately before the caret is still inside a word.
    public static func prefixEndsInsideWord(_ prefix: String) -> Bool {
        splitTrailingWord(in: prefix) != nil
    }
}
