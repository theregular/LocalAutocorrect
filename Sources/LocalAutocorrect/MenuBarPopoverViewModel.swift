import AppKit
import Foundation
import Observation
import TypingIntelligence

/// Live menu-bar popover state. Refreshed every time the panel opens.
@MainActor
@Observable
final class MenuBarPopoverViewModel {
    private let settingsStore: SettingsStore
    private let polishCoordinator: PolishCoordinator

    var isEnabled = true
    var autoCapitaliseSentences = true
    var autoCorrectSpelling = true
    var fixDoubleCaps = true
    var polishShortcutEnabled = true
    var debugLogging = false
    var keepModelLoaded = true
    var idleUnloadMinutes = ModelMemoryPolicy.defaultIdleUnloadMinutes
    var accessibilityGranted = false
    var liveStatus: String?
    var currentAppName = "Current App"
    var currentAppBundleID: String?
    var currentAppExcluded = false
    var ignoredWordCount = 0
    var ignoredWords: [String] = []
    var models: [LocalModel] = []
    var activeModelID: String?
    var modelLoaded = false

    var onToggleEnabled: (() -> Void)?
    var onExternalAction: ((MenuBarPopoverPresentation.ExternalAction) -> Void)?

    init(settingsStore: SettingsStore, polishCoordinator: PolishCoordinator) {
        self.settingsStore = settingsStore
        self.polishCoordinator = polishCoordinator
        refreshFromStores()
    }

    var statusLine: String {
        MenuBarPopoverPresentation.statusLine(
            liveStatus: liveStatus,
            accessibilityGranted: accessibilityGranted,
            isEnabled: isEnabled
        )
    }

    var modelLoadedStatus: String {
        MenuBarPopoverPresentation.modelLoadedStatus(
            modelDisplayName: activeModel?.displayName,
            modelLoaded: modelLoaded,
            modelsAvailable: !models.isEmpty
        )
    }

    var exclusionToggleTitle: String {
        MenuBarPopoverPresentation.exclusionToggleTitle(appName: currentAppName)
    }

    var personalDictionaryTitle: String {
        MenuBarPopoverPresentation.personalDictionaryTitle(count: ignoredWordCount)
    }

    var autoUnloadPickerEnabled: Bool {
        MenuBarPopoverPresentation.autoUnloadPickerEnabled(keepModelLoaded: keepModelLoaded)
    }

    var unloadButtonEnabled: Bool {
        MenuBarPopoverPresentation.unloadButtonEnabled(modelLoaded: modelLoaded)
    }

    var activeModel: LocalModel? {
        if let activeModelID, let match = models.first(where: { $0.id == activeModelID }) {
            return match
        }
        return models.first
    }

    /// Re-read disk settings, installed models, Accessibility, and the focused app.
    func refreshForOpen() {
        settingsStore.reloadFromDisk()
        polishCoordinator.applyMemoryPolicy()
        refreshFromStores()
        refreshModelLoadedFlag()
    }

    func refreshFromStores() {
        isEnabled = settingsStore.isEnabled
        autoCapitaliseSentences = settingsStore.typingSettings.autoCapitaliseSentences
        autoCorrectSpelling = settingsStore.typingSettings.autoCorrectSpelling
        fixDoubleCaps = settingsStore.typingSettings.fixDoubleCaps
        polishShortcutEnabled = settingsStore.polishShortcutEnabled
        debugLogging = settingsStore.debugLogging
        keepModelLoaded = settingsStore.keepModelLoaded
        idleUnloadMinutes = settingsStore.idleUnloadMinutes
        ignoredWordCount = settingsStore.ignoredWords.count
        ignoredWords = settingsStore.ignoredWords
        accessibilityGranted = AccessibilityPermission.isGranted
        models = polishCoordinator.discoveredModels()
        activeModelID = polishCoordinator.activeModel()?.id
        refreshFrontmostApp()
    }

    func refreshFrontmostApp() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        let focus = FocusedTextContext.readFocusSnapshot()
        let bundleID = FocusedInputPolicy.effectiveBundleIdentifier(
            frontmostBundleID: frontmost?.bundleIdentifier,
            focusedBundleID: focus?.bundleIdentifier
        )
        currentAppBundleID = bundleID
        let focusedApp = bundleID.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }
        currentAppName = focusedApp?.localizedName
            ?? frontmost?.localizedName
            ?? focus?.executableName
            ?? frontmost?.exclusionExecutableName
            ?? "Current App"
        currentAppExcluded = settingsStore.exclusions.contains(
            AppIdentity(
                bundleIdentifier: bundleID,
                executableName: focus?.executableName ?? frontmost?.exclusionExecutableName
            )
        )
    }

    func refreshModelLoadedFlag() {
        Task { @MainActor in
            modelLoaded = await polishCoordinator.isModelLoaded
        }
    }

    func setEnabled(_ enabled: Bool) {
        settingsStore.isEnabled = enabled
        isEnabled = enabled
        onToggleEnabled?()
    }

    func setAutoCapitaliseSentences(_ enabled: Bool) {
        var settings = settingsStore.typingSettings
        settings.autoCapitaliseSentences = enabled
        settingsStore.typingSettings = settings
        autoCapitaliseSentences = enabled
    }

    func setAutoCorrectSpelling(_ enabled: Bool) {
        var settings = settingsStore.typingSettings
        settings.autoCorrectSpelling = enabled
        settingsStore.typingSettings = settings
        autoCorrectSpelling = enabled
    }

    func setFixDoubleCaps(_ enabled: Bool) {
        var settings = settingsStore.typingSettings
        settings.fixDoubleCaps = enabled
        settingsStore.typingSettings = settings
        fixDoubleCaps = enabled
    }

    func setCurrentAppExcluded(_ excluded: Bool) {
        guard let bundleID = currentAppBundleID else { return }
        let currentlyExcluded = settingsStore.exclusions.contains(bundleID)
        if currentlyExcluded != excluded {
            settingsStore.toggleExclusion(for: bundleID)
        }
        currentAppExcluded = settingsStore.exclusions.contains(bundleID)
    }

    func setPolishShortcutEnabled(_ enabled: Bool) {
        settingsStore.setPolishShortcutEnabled(enabled)
        polishShortcutEnabled = enabled
    }

    func selectModel(_ model: LocalModel) {
        polishCoordinator.selectModel(model)
        activeModelID = model.id
        refreshModelLoadedFlag()
    }

    func setKeepModelLoaded(_ enabled: Bool) {
        polishCoordinator.setKeepModelLoaded(enabled)
        keepModelLoaded = enabled
    }

    func setIdleUnloadMinutes(_ minutes: Int) {
        polishCoordinator.setIdleUnloadMinutes(minutes)
        idleUnloadMinutes = settingsStore.idleUnloadMinutes
    }

    func unloadLoadedModel() {
        polishCoordinator.unloadLoadedModel()
        refreshModelLoadedFlag()
    }

    func setDebugLogging(_ enabled: Bool) {
        settingsStore.setDebugLogging(enabled)
        debugLogging = enabled
    }

    func removeIgnoredWord(_ word: String) {
        settingsStore.removeIgnoredWord(word)
        ignoredWords = settingsStore.ignoredWords
        ignoredWordCount = ignoredWords.count
    }

    func performExternalAction(_ action: MenuBarPopoverPresentation.ExternalAction) {
        onExternalAction?(action)
    }
}
