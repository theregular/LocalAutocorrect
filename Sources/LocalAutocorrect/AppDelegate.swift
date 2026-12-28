import AppKit
import TypingIntelligence

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settingsStore: SettingsStore!
    private var engine: TypingEngine!
    private var eventTap: EventTapController!
    private var statusItem: StatusItemController!
    private var polishCoordinator: PolishCoordinator!
    private var dictionaryPanel: DictionaryPanelController!
    private var permissionTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settingsStore = SettingsStore.shared
        engine = TypingEngine(
            settings: settingsStore.typingSettings,
            spellChecker: NSSpellCheckerAdapter()
        )
        settingsStore.attach(ignoreList: engine.ignoreList)
        engine.reset(expectingSentenceStart: true)
        polishCoordinator = PolishCoordinator(settingsStore: settingsStore)
        dictionaryPanel = DictionaryPanelController(settingsStore: settingsStore)
        eventTap = EventTapController(
            engine: engine,
            settingsStore: settingsStore,
            polishCoordinator: polishCoordinator,
            onDictionaryShortcut: { [weak self] in
                self?.dictionaryPanel.toggle()
            },
            isHostUIActive: { [weak self] in
                self?.dictionaryPanel.isVisible == true
                    || NSWorkspace.shared.frontmostApplication?.bundleIdentifier
                    == Bundle.main.bundleIdentifier
            }
        )
        statusItem = StatusItemController(
            settingsStore: settingsStore,
            polishCoordinator: polishCoordinator,
            onOpenPersonalDictionary: { [weak self] in
                self?.dictionaryPanel.show()
            },
            onToggleEnabled: { [weak self] in
                let context = FocusedTextContext.caretResetContext()
                self?.engine.reset(
                    expectingSentenceStart: context.expectingSentenceStart,
                    skipAutocorrectUntilWordBoundary: context.caretIsInsideWord,
                    recentText: context.recentTextPrefix
                )
            },
            onRequestAccessibility: { [weak self] in
                self?.requestAccessibility()
            }
        )

        if !AccessibilityPermission.isGranted {
            AccessibilityPermission.promptIfNeeded()
        }

        startTapIfPossible()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.startTapIfPossible()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        eventTap.stop()
        polishCoordinator.unloadLoadedModel()
    }

    private func requestAccessibility() {
        AccessibilityPermission.promptIfNeeded()
        AccessibilityPermission.openSystemSettings()
    }

    private func startTapIfPossible() {
        guard AccessibilityPermission.isGranted else { return }
        if eventTap.start() {
            statusItem.refreshIcon()
        }
    }
}
