import AppKit
import SwiftUI
import TypingIntelligence

/// Menu-bar extra: enable/pause, permission status, per-app toggle, feature flags.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let statusItem: NSStatusItem
    private let settingsStore: SettingsStore
    private let polishCoordinator: PolishCoordinator
    private let onToggleEnabled: () -> Void
    private let onRequestAccessibility: () -> Void
    private let viewModel: MenuBarPopoverViewModel
    private let popover = NSPopover()
    private var statusTitle: String?
    private var lastClosedAt: Date?
    private var localEventMonitor: Any?
    private var globalEventMonitor: Any?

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
        self.viewModel = MenuBarPopoverViewModel(
            settingsStore: settingsStore,
            polishCoordinator: polishCoordinator
        )
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureButton()
        configurePopover()
        viewModel.onToggleEnabled = { [weak self] in
            self?.refreshIcon()
            self?.onToggleEnabled()
        }
        viewModel.onExternalAction = { [weak self] action in
            self?.handleExternalAction(action)
        }
        polishCoordinator.onStatusChange = { [weak self] title in
            self?.statusTitle = title
            self?.viewModel.liveStatus = title
            self?.refreshIcon()
        }
        polishCoordinator.onModelStateChange = { [weak self] in
            self?.viewModel.refreshModelLoadedFlag()
        }
        refreshIcon()
        viewModel.refreshModelLoadedFlag()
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

    func popoverDidClose(_ notification: Notification) {
        lastClosedAt = Date()
        removeEventMonitors()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp])
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let hosting = NSHostingController(rootView: MenuBarPopoverView(viewModel: viewModel))
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            closePopover()
            return
        }
        // `.transient` often closes on the same status-item click that would reopen it.
        if let lastClosedAt, Date().timeIntervalSince(lastClosedAt) < 0.25 {
            return
        }
        showPopover()
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        viewModel.refreshForOpen()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        installEventMonitors()
    }

    private func closePopover() {
        guard popover.isShown else {
            removeEventMonitors()
            return
        }
        popover.performClose(nil)
    }

    private func installEventMonitors() {
        removeEventMonitors()
        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        ) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleLocalEvent(event) ?? event
            }
        }
        // LSUIElement apps often miss outside clicks, including empty desktop space.
        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.closePopover()
            }
        }
    }

    private func removeEventMonitors() {
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
        if let globalEventMonitor {
            NSEvent.removeMonitor(globalEventMonitor)
            self.globalEventMonitor = nil
        }
    }

    private func handleLocalEvent(_ event: NSEvent) -> NSEvent? {
        guard popover.isShown else { return event }
        if event.type == .keyDown, event.keyCode == 53 {
            closePopover()
            return nil
        }
        if event.type == .leftMouseDown || event.type == .rightMouseDown || event.type == .otherMouseDown {
            if isEventInsidePopover(event) || isEventInsideStatusItem(event) {
                return event
            }
            closePopover()
        }
        return event
    }

    private func isEventInsidePopover(_ event: NSEvent) -> Bool {
        guard let popoverWindow = popover.contentViewController?.view.window else { return false }
        if event.window === popoverWindow {
            return true
        }
        return popoverWindow.frame.contains(NSEvent.mouseLocation)
    }

    private func isEventInsideStatusItem(_ event: NSEvent) -> Bool {
        guard let button = statusItem.button, let buttonWindow = button.window else { return false }
        if event.window === buttonWindow {
            let location = button.convert(event.locationInWindow, from: nil)
            return button.bounds.contains(location)
        }
        let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        return buttonFrame.contains(NSEvent.mouseLocation)
    }

    private func handleExternalAction(_ action: MenuBarPopoverPresentation.ExternalAction) {
        if MenuBarPopoverPresentation.shouldClosePopover(after: action) {
            closePopover()
        }
        switch action {
        case .addIgnoredWord:
            addIgnoredWord()
        case .openConfigFile:
            settingsStore.openConfigFile()
        case .openDebugLog:
            settingsStore.openDebugLog()
        case .openAccessibilitySettings:
            onRequestAccessibility()
        case .quit:
            NSApp.terminate(nil)
        }
    }

    private func addIgnoredWord() {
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
}
