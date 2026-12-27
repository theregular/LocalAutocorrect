import AppKit
import TypingIntelligence

/// Menu-bar extra: enable/pause, permission status, per-app toggle, feature flags.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let settingsStore: SettingsStore
    private let polishCoordinator: PolishCoordinator
    private let onToggleEnabled: () -> Void
    private let onRequestAccessibility: () -> Void
    private var statusTitle: String?
    private var modelLoaded = false

    init(
        settingsStore: SettingsStore,
        polishCoordinator: PolishCoordinator,
        onToggleEnabled: @escaping () -> Void,
        onRequestAccessibility: @escaping () -> Void
    ) {
        self.settingsStore = settingsStore
        self.polishCoordinator = polishCoordinator
        self.onToggleEnabled = onToggleEnabled
        self.onRequestAccessibility = onRequestAccessibility
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureButton()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        polishCoordinator.onStatusChange = { [weak self] title in
            self?.statusTitle = title
            self?.refreshIcon()
        }
        polishCoordinator.onModelStateChange = { [weak self] in
            self?.refreshModelLoadedFlag()
        }
        refreshIcon()
        refreshModelLoadedFlag()
    }

    func refreshIcon() {
        guard let button = statusItem.button else { return }
        if let statusTitle, !statusTitle.isEmpty {
            button.image = nil
            button.imagePosition = .noImage
            button.title = statusTitle
            button.toolTip = statusTitle
            return
        }
        button.imagePosition = .imageOnly
        let symbol = settingsStore.isEnabled ? "textformat" : "textformat.slash"
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "LocalAutocorrect")
            ?? NSImage(systemSymbolName: "textformat", accessibilityDescription: "LocalAutocorrect")
        {
            image.isTemplate = true
            button.image = image
            button.title = ""
        } else {
            button.image = nil
            button.title = settingsStore.isEnabled ? "Aa" : "Aa̸"
        }
        button.toolTip = settingsStore.isEnabled ? "LocalAutocorrect is on" : "LocalAutocorrect is paused"
    }

    func refreshModelLoadedFlag() {
        Task { @MainActor in
            modelLoaded = await polishCoordinator.isModelLoaded
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        settingsStore.reloadFromDisk()
        polishCoordinator.applyMemoryPolicy()
        refreshModelLoadedFlag()
        menu.removeAllItems()

        let enabledItem = NSMenuItem(
            title: settingsStore.isEnabled ? "Pause LocalAutocorrect" : "Enable LocalAutocorrect",
            action: #selector(toggleEnabled),
            keyEquivalent: ""
        )
        enabledItem.target = self
        menu.addItem(enabledItem)

        menu.addItem(.separator())

        let granted = AccessibilityPermission.isGranted
        let permissionTitle = granted
            ? "Accessibility: granted"
            : "Accessibility: not granted"
        let permissionItem = NSMenuItem(title: permissionTitle, action: nil, keyEquivalent: "")
        permissionItem.isEnabled = false
        menu.addItem(permissionItem)

        if !granted {
            let openItem = NSMenuItem(
                title: "Open Accessibility Settings…",
                action: #selector(requestAccessibility),
                keyEquivalent: ""
            )
            openItem.target = self
            menu.addItem(openItem)
        }

        menu.addItem(.separator())

        let frontmost = NSWorkspace.shared.frontmostApplication
        let focusedBundleID = FocusedTextContext.readFocusSnapshot()?.bundleIdentifier
        let bundleID = FocusedInputPolicy.effectiveBundleIdentifier(
            frontmostBundleID: frontmost?.bundleIdentifier,
            focusedBundleID: focusedBundleID
        )
        let focusedApp = bundleID.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }
        let appName = focusedApp?.localizedName ?? frontmost?.localizedName ?? "Current App"
        let excluded = settingsStore.exclusions.contains(bundleID)
        let appItem = NSMenuItem(
            title: excluded ? "Enable for \(appName)" : "Disable for \(appName)",
            action: #selector(toggleFrontmostApp),
            keyEquivalent: ""
        )
        appItem.target = self
        appItem.isEnabled = bundleID != nil
        menu.addItem(appItem)

        menu.addItem(.separator())

        menu.addItem(toggleItem(
            title: "Auto-Capitalise Sentences",
            isOn: settingsStore.typingSettings.autoCapitaliseSentences,
            action: #selector(toggleSentenceCaps)
        ))
        menu.addItem(toggleItem(
            title: "Auto-Correct Spelling",
            isOn: settingsStore.typingSettings.autoCorrectSpelling,
            action: #selector(toggleSpelling)
        ))
        menu.addItem(toggleItem(
            title: "Fix Double Caps",
            isOn: settingsStore.typingSettings.fixDoubleCaps,
            action: #selector(toggleDoubleCaps)
        ))

        menu.addItem(.separator())

        menu.addItem(toggleItem(
            title: "One-Shot Polish (⌥⌘V)",
            isOn: settingsStore.polishShortcutEnabled,
            action: #selector(togglePolishShortcut)
        ))

        let modelMenuItem = NSMenuItem(title: "Model", action: nil, keyEquivalent: "")
        modelMenuItem.submenu = makeModelMenu()
        menu.addItem(modelMenuItem)

        menu.addItem(.separator())

        let addIgnore = NSMenuItem(
            title: "Add Word to Ignore List…",
            action: #selector(addIgnoredWord),
            keyEquivalent: ""
        )
        addIgnore.target = self
        menu.addItem(addIgnore)

        let openConfig = NSMenuItem(
            title: "Open Config File…",
            action: #selector(openConfigFile),
            keyEquivalent: ""
        )
        openConfig.target = self
        menu.addItem(openConfig)

        menu.addItem(toggleItem(
            title: "Debug Logging",
            isOn: settingsStore.debugLogging,
            action: #selector(toggleDebugLogging)
        ))

        let openLog = NSMenuItem(
            title: "Open Debug Log…",
            action: #selector(openDebugLog),
            keyEquivalent: ""
        )
        openLog.target = self
        menu.addItem(openLog)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit LocalAutocorrect", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func configureButton() {
        statusItem.button?.imagePosition = .imageOnly
    }

    private func makeModelMenu() -> NSMenu {
        let submenu = NSMenu()
        let models = polishCoordinator.discoveredModels()
        let active = polishCoordinator.activeModel()

        if models.isEmpty {
            let empty = NSMenuItem(title: "No models available", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            submenu.addItem(empty)
        } else {
            for model in models {
                let item = NSMenuItem(
                    title: model.displayName,
                    action: #selector(selectModel(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = model.id
                item.state = (model.id == active?.id) ? .on : .off
                submenu.addItem(item)
            }
        }

        submenu.addItem(.separator())
        submenu.addItem(toggleItem(
            title: "Keep Model Loaded",
            isOn: settingsStore.keepModelLoaded,
            action: #selector(toggleKeepModelLoaded)
        ))

        let autoUnloadItem = NSMenuItem(title: "Auto-Unload After", action: nil, keyEquivalent: "")
        let autoUnloadMenu = NSMenu()
        for minutes in ModelMemoryPolicy.allowedIdleUnloadMinutes {
            let item = NSMenuItem(
                title: "\(minutes) Minutes",
                action: #selector(selectIdleUnloadMinutes(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = minutes
            item.state = minutes == settingsStore.idleUnloadMinutes ? .on : .off
            autoUnloadMenu.addItem(item)
        }
        autoUnloadItem.submenu = autoUnloadMenu
        autoUnloadItem.isEnabled = !settingsStore.keepModelLoaded
        submenu.addItem(autoUnloadItem)

        let unloadItem = NSMenuItem(
            title: "Unload Model",
            action: #selector(unloadLoadedModel),
            keyEquivalent: ""
        )
        unloadItem.target = self
        unloadItem.isEnabled = modelLoaded
        submenu.addItem(unloadItem)
        return submenu
    }

    private func toggleItem(title: String, isOn: Bool, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = isOn ? .on : .off
        return item
    }

    @objc private func toggleEnabled() {
        settingsStore.isEnabled.toggle()
        refreshIcon()
        onToggleEnabled()
    }

    @objc private func requestAccessibility() {
        onRequestAccessibility()
    }

    @objc private func toggleFrontmostApp() {
        let focusedBundleID = FocusedTextContext.readFocusSnapshot()?.bundleIdentifier
        let bundleID = FocusedInputPolicy.effectiveBundleIdentifier(
            frontmostBundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
            focusedBundleID: focusedBundleID
        )
        guard let bundleID else { return }
        settingsStore.toggleExclusion(for: bundleID)
    }

    @objc private func toggleSentenceCaps() {
        var settings = settingsStore.typingSettings
        settings.autoCapitaliseSentences.toggle()
        settingsStore.typingSettings = settings
    }

    @objc private func toggleSpelling() {
        var settings = settingsStore.typingSettings
        settings.autoCorrectSpelling.toggle()
        settingsStore.typingSettings = settings
    }

    @objc private func toggleDoubleCaps() {
        var settings = settingsStore.typingSettings
        settings.fixDoubleCaps.toggle()
        settingsStore.typingSettings = settings
    }

    @objc private func togglePolishShortcut() {
        settingsStore.setPolishShortcutEnabled(!settingsStore.polishShortcutEnabled)
    }

    @objc private func selectModel(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let model = polishCoordinator.discoveredModels().first(where: { $0.id == id })
        else {
            return
        }
        polishCoordinator.selectModel(model)
    }

    @objc private func toggleKeepModelLoaded() {
        polishCoordinator.setKeepModelLoaded(!settingsStore.keepModelLoaded)
    }

    @objc private func selectIdleUnloadMinutes(_ sender: NSMenuItem) {
        guard let minutes = sender.representedObject as? Int else { return }
        polishCoordinator.setIdleUnloadMinutes(minutes)
    }

    @objc private func unloadLoadedModel() {
        polishCoordinator.unloadLoadedModel()
    }

    @objc private func addIgnoredWord() {
        let alert = NSAlert()
        alert.messageText = "Ignore a word"
        alert.informativeText = "This word will be left unchanged. The ignore list is never updated automatically."
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = "zid"
        alert.accessoryView = field
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            settingsStore.addIgnoredWord(field.stringValue)
        }
    }

    @objc private func openConfigFile() {
        settingsStore.openConfigFile()
    }

    @objc private func toggleDebugLogging() {
        settingsStore.setDebugLogging(!settingsStore.debugLogging)
    }

    @objc private func openDebugLog() {
        settingsStore.openDebugLog()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
