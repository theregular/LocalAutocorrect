import Foundation
import Observation
import TypingIntelligence

/// Live state for the Spotlight-style personal dictionary input bar.
@MainActor
@Observable
final class DictionaryPanelViewModel {
    private let settingsStore: SettingsStore

    var draft = ""
    var focusRequestID = 0
    var onDismiss: (() -> Void)?

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
    }

    func prepareForShow() {
        draft = ""
        focusRequestID += 1
    }

    /// Add parsed words when Return is pressed, then dismiss the Spotlight bar.
    func submit() {
        let parsed = PersonalDictionaryParser.parse(draft)
        if !parsed.isEmpty {
            _ = settingsStore.addIgnoredWords(from: draft)
        }
        draft = ""
        onDismiss?()
    }
}
