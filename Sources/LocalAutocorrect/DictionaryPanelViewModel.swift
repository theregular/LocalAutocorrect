import Foundation
import Observation
import TypingIntelligence

/// Live state for the Spotlight-style personal dictionary panel.
@MainActor
@Observable
final class DictionaryPanelViewModel {
    private let settingsStore: SettingsStore
    private var confirmationClearTask: Task<Void, Never>?

    var draft = ""
    var words: [String] = []
    var confirmation: String?
    var focusRequestID = 0
    var onLayoutChange: (() -> Void)?
    var onDismiss: (() -> Void)?

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
        reload()
    }

    func reload() {
        words = settingsStore.ignoredWords
        onLayoutChange?()
    }

    func prepareForShow() {
        draft = ""
        confirmation = nil
        confirmationClearTask?.cancel()
        reload()
        focusRequestID += 1
    }

    /// Add parsed words, or dismiss when Return is pressed on an empty field.
    /// Returns `true` when the panel should close.
    @discardableResult
    func submit() -> Bool {
        let parsed = PersonalDictionaryParser.parse(draft)
        if parsed.isEmpty {
            let shouldDismiss = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if shouldDismiss {
                onDismiss?()
            } else {
                draft = ""
            }
            return shouldDismiss
        }

        let added = settingsStore.addIgnoredWords(from: draft)
        words = settingsStore.ignoredWords
        draft = ""
        confirmation = MenuBarPopoverPresentation.addedWordsConfirmation(count: added.count)
        scheduleConfirmationClear()
        onLayoutChange?()
        return false
    }

    func remove(_ word: String) {
        settingsStore.removeIgnoredWord(word)
        words = settingsStore.ignoredWords
        confirmation = nil
        confirmationClearTask?.cancel()
        onLayoutChange?()
        focusRequestID += 1
    }

    private func scheduleConfirmationClear() {
        confirmationClearTask?.cancel()
        confirmationClearTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            confirmation = nil
            onLayoutChange?()
        }
    }
}
