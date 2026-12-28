import AppKit
import SwiftUI

/// Borderless Spotlight-style `NSPanel` for the personal dictionary.
@MainActor
final class DictionaryPanelController: NSObject, NSWindowDelegate {
    private let viewModel: DictionaryPanelViewModel
    private var panel: DictionaryPanel?
    private var hosting: NSHostingController<DictionaryPanelView>?
    private var localEventMonitor: Any?
    private var globalEventMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var isDismissing = false

    var isVisible: Bool {
        panel?.isVisible == true
    }

    init(settingsStore: SettingsStore) {
        self.viewModel = DictionaryPanelViewModel(settingsStore: settingsStore)
        super.init()
        viewModel.onDismiss = { [weak self] in
            self?.dismiss()
        }
        viewModel.onLayoutChange = { [weak self] in
            self?.resizeToFit()
        }
    }

    func toggle() {
        if isVisible {
            dismiss()
        } else {
            show()
        }
    }

    func show() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = frontmost
        }

        let panel = ensurePanel()
        viewModel.prepareForShow()
        position(panel)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(hosting?.view)
        installEventMonitors()
        resizeToFit()
        DispatchQueue.main.async { [weak self] in
            self?.viewModel.focusRequestID += 1
        }
    }

    func dismiss() {
        guard !isDismissing else { return }
        isDismissing = true
        removeEventMonitors()
        panel?.orderOut(nil)
        NSApp.hide(nil)
        previousApp?.activate()
        previousApp = nil
        isDismissing = false
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        MainActor.assumeIsolated {
            guard isVisible, !isDismissing else { return }
            dismiss()
        }
    }

    private func ensurePanel() -> DictionaryPanel {
        if let panel {
            return panel
        }

        let hosting = NSHostingController(rootView: DictionaryPanelView(viewModel: viewModel))
        hosting.sizingOptions = [.preferredContentSize]
        self.hosting = hosting

        let panel = DictionaryPanel(
            contentRect: NSRect(x: 0, y: 0, width: DictionaryPanelLayout.width, height: 64),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.delegate = self
        panel.contentViewController = hosting
        panel.animationBehavior = .utilityWindow
        self.panel = panel
        return panel
    }

    private func position(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let x = visible.midX - size.width / 2
        let topInset = visible.height * 0.18
        let y = visible.maxY - topInset - size.height
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    private func resizeToFit() {
        guard let panel, let hosting else { return }
        hosting.view.layoutSubtreeIfNeeded()
        let fitting = hosting.view.fittingSize
        let width = DictionaryPanelLayout.width
        let height = max(56, fitting.height)
        var frame = panel.frame
        let top = frame.maxY
        frame.size = NSSize(width: width, height: height)
        frame.origin.y = top - height
        panel.setFrame(frame, display: true)
        positionKeepingTop(panel)
    }

    private func positionKeepingTop(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = panel.screen
            ?? NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
        guard let screen else { return }
        let visible = screen.visibleFrame
        var frame = panel.frame
        frame.origin.x = visible.midX - frame.width / 2
        let topInset = visible.height * 0.18
        frame.origin.y = visible.maxY - topInset - frame.height
        panel.setFrame(frame, display: true)
    }

    private func installEventMonitors() {
        removeEventMonitors()
        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        ) { [weak self] event in
            let snapshot = DictionaryMonitorEvent(
                typeRawValue: event.type.rawValue,
                keyCode: event.type == .keyDown ? event.keyCode : 0,
                mouseX: NSEvent.mouseLocation.x,
                mouseY: NSEvent.mouseLocation.y
            )
            let shouldConsume = MainActor.assumeIsolated {
                self?.shouldConsumeLocalEvent(snapshot) ?? false
            }
            return shouldConsume ? nil : event
        }
        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.dismissIfClickOutside()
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

    private func shouldConsumeLocalEvent(_ event: DictionaryMonitorEvent) -> Bool {
        guard isVisible else { return false }
        if event.typeRawValue == NSEvent.EventType.keyDown.rawValue, event.keyCode == 53 {
            dismiss()
            return true
        }
        let type = NSEvent.EventType(rawValue: event.typeRawValue)
        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            if !isMouseInsidePanel(event) {
                dismiss()
            }
        }
        return false
    }

    private func dismissIfClickOutside() {
        guard isVisible else { return }
        let mouse = NSEvent.mouseLocation
        if let panel, panel.frame.contains(mouse) {
            return
        }
        dismiss()
    }

    private func isMouseInsidePanel(_ event: DictionaryMonitorEvent) -> Bool {
        guard let panel else { return false }
        return panel.frame.contains(NSPoint(x: event.mouseX, y: event.mouseY))
    }
}

/// Borderless panel that can still become key so the text field receives typing.
private final class DictionaryPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Sendable snapshot of a local `NSEvent` monitor callback.
private struct DictionaryMonitorEvent: Sendable {
    var typeRawValue: UInt
    var keyCode: UInt16
    var mouseX: CGFloat
    var mouseY: CGFloat
}
