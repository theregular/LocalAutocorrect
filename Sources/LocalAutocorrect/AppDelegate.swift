import AppKit
import TypingIntelligence

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settingsStore: SettingsStore!
    private var engine: TypingEngine!
    private var eventTap: EventTapController!
    private var statusItem: StatusItemController!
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
        eventTap = EventTapController(engine: engine, settingsStore: settingsStore)
        statusItem = StatusItemController(
            settingsStore: settingsStore,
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
            self?.startTapIfPossible()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        eventTap.stop()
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
