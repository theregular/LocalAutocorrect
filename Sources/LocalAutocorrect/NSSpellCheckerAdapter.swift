import AppKit
import Foundation
import TypingIntelligence

/// Thin wrapper around the system `NSSpellChecker` (AppleSpell).
///
/// Language follows the user's spelling preference, for example `en_GB`.
/// No network calls are made; AppleSpell is a local service.
final class NSSpellCheckerAdapter: SpellChecking {
    private let documentTag: Int

    init() {
        documentTag = NSSpellChecker.uniqueSpellDocumentTag()
    }

    func correction(for word: String) -> String? {
        let nsWord = word as NSString
        let range = NSRange(location: 0, length: nsWord.length)
        guard range.length > 0 else { return nil }

        let language = spellingLanguage()
        let checker = NSSpellChecker.shared

        let misspelledRange = checker.checkSpelling(
            of: word,
            startingAt: 0,
            language: language,
            wrap: false,
            inSpellDocumentWithTag: documentTag,
            wordCount: nil
        )
        let isMisspelled = misspelledRange.location == 0 && misspelledRange.length == nsWord.length

        let direct = checker.correction(
            forWordRange: range,
            in: word,
            language: language,
            inSpellDocumentWithTag: documentTag
        )

        let guesses = checker.guesses(
            forWordRange: range,
            in: word,
            language: language,
            inSpellDocumentWithTag: documentTag
        ) ?? []

        return SpellingCandidatePicker.bestCorrection(
            for: word,
            correction: direct,
            guesses: guesses,
            isMisspelled: isMisspelled
        )
    }

    func learnWord(_ word: String) {
        // Kept for protocol conformance. The prototype never calls this automatically.
        NSSpellChecker.shared.learnWord(word)
    }

    /// Honour an explicit spelling language such as `en_GB` when automatic detection is off.
    private func spellingLanguage() -> String {
        let defaults = UserDefaults.standard
        let automaticFlag = defaults.object(forKey: "KB_SpellingLanguageIsAutomatic") as? Bool
        let preferredServer = defaults.string(forKey: "NSPreferredSpellServerLanguage")

        if automaticFlag == false, let preferredServer, !preferredServer.isEmpty {
            return preferredServer
        }

        let checker = NSSpellChecker.shared
        if !checker.automaticallyIdentifiesLanguages {
            let current = checker.language()
            if !current.isEmpty {
                return current
            }
        }

        if let preferredServer, !preferredServer.isEmpty {
            return preferredServer
        }
        if let preferred = checker.userPreferredLanguages.first, !preferred.isEmpty {
            return preferred
        }
        let current = checker.language()
        if !current.isEmpty {
            return current
        }
        return "en"
    }
}
