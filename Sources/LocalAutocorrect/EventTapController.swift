import AppKit
import CoreGraphics
import TypingIntelligence

/// Global session event tap that feeds keystrokes into `TypingEngine`.
@MainActor
final class EventTapController {
    private let engine: TypingEngine
    private let settingsStore: SettingsStore
    private let polishCoordinator: PolishCoordinator
    private let onDictionaryShortcut: () -> Void
    private let isHostUIActive: () -> Bool

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var watchdog: Timer?
    /// While true, key events are passed through so injected edits cannot undo themselves.
    private var isInjecting = false
    /// Set after a click, arrow, or app switch. AX is read on the next typed character,
    /// after macOS has moved focus and updated the caret.
    private var needsFocusSync = false
    /// Clipboard tail captured on Cmd+V, used only when Accessibility cannot read the field.
    private var pendingPastePrefix: String?
    private static let pastePrefixLimit = 160
    private static let ansiVKeyCode: Int64 = 9

    init(
        engine: TypingEngine,
        settingsStore: SettingsStore,
        polishCoordinator: PolishCoordinator,
        onDictionaryShortcut: @escaping () -> Void,
        isHostUIActive: @escaping () -> Bool
    ) {
        self.engine = engine
        self.settingsStore = settingsStore
        self.polishCoordinator = polishCoordinator
        self.onDictionaryShortcut = onDictionaryShortcut
        self.isHostUIActive = isHostUIActive
    }

    deinit {
        // AppDelegate owns the tap and releases it on the main thread.
        MainActor.assumeIsolated {
            stop()
        }
    }

    /// Install the tap. Returns `false` when Accessibility permission is missing.
    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }

        let mask =
            (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue)
            | (1 << CGEventType.otherMouseDown.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: eventTapCallback,
            userInfo: userInfo
        ) else {
            return false
        }

        tap = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)

        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            FocusedTextContext.enableManualAccessibilityIfNeeded(for: pid)
        }

        watchdog = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.reenableIfNeeded()
            }
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(frontmostAppDidChange(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )

        return true
    }

    func stop() {
        watchdog?.invalidate()
        watchdog = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        needsFocusSync = false
        pendingPastePrefix = nil
        engine.reset(expectingSentenceStart: false)
    }

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reenableIfNeeded()
            return Unmanaged.passUnretained(event)
        }

        if isInjecting || SyntheticEventMarker.isSynthetic(event) {
            return Unmanaged.passUnretained(event)
        }

        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            pendingPastePrefix = nil
            scheduleFocusSync(reason: "mouse click")
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        if shouldHandleDictionaryShortcut(event) {
            scheduleFocusSync(reason: "dictionary shortcut")
            onDictionaryShortcut()
            return nil
        }

        if shouldBypass() {
            // Keep a pending sync so the first character after leaving a bypassed
            // app or field re-reads Accessibility instead of guessing sentence start.
            needsFocusSync = true
            pendingPastePrefix = nil
            engine.reset(expectingSentenceStart: false)
            return Unmanaged.passUnretained(event)
        }

        engine.settings = settingsStore.typingSettings

        if shouldHandlePolishShortcut(event) {
            scheduleFocusSync(reason: "polish shortcut")
            Task { @MainActor [weak self] in
                self?.polishCoordinator.requestPolish()
            }
            return nil
        }

        switch KeyEventTranslator.translate(event) {
        case .ignore:
            return Unmanaged.passUnretained(event)
        case .input(.reset):
            if isPlainCommandV(event) {
                pendingPastePrefix = clipboardTail()
            } else {
                pendingPastePrefix = nil
            }
            let reason = KeyEventTranslator.resetReason(for: event)
            scheduleFocusSync(reason: reason.rawValue)
            return Unmanaged.passUnretained(event)
        case .input(let input):
            if case .character = input {
                syncFocusIfNeeded()
            }
            let originalWord = engine.currentWord
            switch engine.handle(input) {
            case .passThrough:
                return Unmanaged.passUnretained(event)
            case .rewrite(let rewrite):
                logRewrite(input: input, originalWord: originalWord, rewrite: rewrite)
                isInjecting = true
                TextInjector.apply(rewrite)
                isInjecting = false
                return nil
            }
        }
    }

    /// Swallow Option+Command+D and toggle the personal dictionary panel.
    private func shouldHandleDictionaryShortcut(_ event: CGEvent) -> Bool {
        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        return DictionaryShortcutPolicy.isDictionaryShortcut(
            keyCode: keyCode,
            command: flags.contains(.maskCommand),
            alternate: flags.contains(.maskAlternate),
            control: flags.contains(.maskControl)
        )
    }

    /// Swallow Option+Command+V when polish is enabled and the focused field is eligible.
    private func shouldHandlePolishShortcut(_ event: CGEvent) -> Bool {
        guard settingsStore.polishShortcutEnabled else { return false }
        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        guard PolishShortcutPolicy.isPolishShortcut(
            keyCode: keyCode,
            command: flags.contains(.maskCommand),
            alternate: flags.contains(.maskAlternate),
            control: flags.contains(.maskControl)
        ) else {
            return false
        }
        return true
    }

    private func shouldBypass() -> Bool {
        if isHostUIActive() { return true }
        if !settingsStore.isEnabled { return true }
        if SecureInput.isEnabled { return true }

        let frontmost = NSWorkspace.shared.frontmostApplication
        let focus = FocusedTextContext.readFocusSnapshot()
        return FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: frontmost?.bundleIdentifier,
            focusedBundleID: focus?.bundleIdentifier,
            role: focus?.role,
            subrole: focus?.subrole,
            exclusions: settingsStore.exclusions,
            description: focus?.description,
            title: focus?.title,
            domIdentifier: focus?.domIdentifier,
            domClasses: focus?.domClasses ?? [],
            frontmostExecutableName: frontmost?.exclusionExecutableName,
            focusedExecutableName: focus?.executableName
        )
    }

    private func reenableIfNeeded() {
        guard let tap, !CGEvent.tapIsEnabled(tap: tap) else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    @objc nonisolated private func frontmostAppDidChange(_ notification: Notification) {
        let activatedPID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
            .processIdentifier
        // NSWorkspace delivers activation notifications on the main thread.
        MainActor.assumeIsolated {
            let pid = activatedPID ?? NSWorkspace.shared.frontmostApplication?.processIdentifier
            if let pid {
                FocusedTextContext.enableManualAccessibilityIfNeeded(for: pid)
            }
            pendingPastePrefix = nil
            scheduleFocusSync(reason: "focus change")
        }
    }

    /// Drop the typing buffer immediately. Focus and caret are still in flux.
    private func scheduleFocusSync(reason: String) {
        logReset(reason: reason)
        engine.reset(expectingSentenceStart: false, skipAutocorrectUntilWordBoundary: false)
        needsFocusSync = true
    }

    private func logRewrite(input: TypingInput, originalWord: String, rewrite: TextRewrite) {
        guard canWriteDebugLog() else { return }
        let app = currentAppLogLabel()
        if case .backspace = input {
            DebugLog.append("undo restored=\"\(rewrite.insert)\" app=\(app)")
        } else {
            DebugLog.append(
                "rewrite \"\(originalWord)\" -> \"\(rewrite.insert)\" app=\(app)"
            )
        }
    }

    private func logReset(reason: String) {
        guard canWriteDebugLog() else { return }
        DebugLog.append("reset reason=\(reason) app=\(currentAppLogLabel())")
    }

    private func canWriteDebugLog() -> Bool {
        guard settingsStore.debugLogging else { return false }
        if SecureInput.isEnabled { return false }
        let focus = FocusedTextContext.readFocusSnapshot()
        if focus?.subrole == "AXSecureTextField" { return false }
        let frontmost = NSWorkspace.shared.frontmostApplication
        if settingsStore.exclusions.contains(currentAppIdentity(frontmost: frontmost, focus: focus)) {
            return false
        }
        if FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: frontmost?.bundleIdentifier,
            focusedBundleID: focus?.bundleIdentifier,
            role: focus?.role,
            subrole: focus?.subrole,
            exclusions: settingsStore.exclusions,
            description: focus?.description,
            title: focus?.title,
            domIdentifier: focus?.domIdentifier,
            domClasses: focus?.domClasses ?? [],
            frontmostExecutableName: frontmost?.exclusionExecutableName,
            focusedExecutableName: focus?.executableName
        ) {
            return false
        }
        return true
    }

    private func currentAppIdentity(
        frontmost: NSRunningApplication? = NSWorkspace.shared.frontmostApplication,
        focus: FocusedTextContext.FocusSnapshot? = FocusedTextContext.readFocusSnapshot()
    ) -> AppIdentity {
        let bundleID = FocusedInputPolicy.effectiveBundleIdentifier(
            frontmostBundleID: frontmost?.bundleIdentifier,
            focusedBundleID: focus?.bundleIdentifier
        )
        let executableName = focus?.executableName ?? frontmost?.exclusionExecutableName
        return AppIdentity(bundleIdentifier: bundleID, executableName: executableName)
    }

    private func currentAppLogLabel() -> String {
        let identity = currentAppIdentity()
        return identity.bundleIdentifier ?? identity.executableName ?? "unknown"
    }

    /// Read Accessibility after the first typed character, once focus has settled.
    private func syncFocusIfNeeded() {
        guard needsFocusSync else { return }
        needsFocusSync = false
        let context = FocusedTextContext.caretResetContext()
        if context.isKnown {
            pendingPastePrefix = nil
            engine.reset(
                expectingSentenceStart: context.expectingSentenceStart,
                skipAutocorrectUntilWordBoundary: context.caretIsInsideWord,
                recentText: context.recentTextPrefix
            )
            logFocusSync(
                source: context.source,
                expectingSentenceStart: context.expectingSentenceStart,
                caretIsInsideWord: context.caretIsInsideWord,
                role: context.role,
                hasValue: context.hasValue,
                hasCaret: context.hasCaret
            )
            return
        }

        if let pastedTail = pendingPastePrefix {
            pendingPastePrefix = nil
            let pasteContext = CaretContext.evaluate(pastedTail: pastedTail)
            engine.reset(
                expectingSentenceStart: pasteContext.expectingSentenceStart,
                skipAutocorrectUntilWordBoundary: pasteContext.caretIsInsideWord,
                recentText: pasteContext.recentTextPrefix
            )
            logFocusSync(
                source: "paste",
                expectingSentenceStart: pasteContext.expectingSentenceStart,
                caretIsInsideWord: pasteContext.caretIsInsideWord,
                role: context.role,
                hasValue: context.hasValue,
                hasCaret: context.hasCaret
            )
            return
        }

        engine.reset(
            expectingSentenceStart: context.expectingSentenceStart,
            skipAutocorrectUntilWordBoundary: context.caretIsInsideWord,
            recentText: context.recentTextPrefix
        )
        logFocusSync(
            source: context.source,
            expectingSentenceStart: context.expectingSentenceStart,
            caretIsInsideWord: context.caretIsInsideWord,
            role: context.role,
            hasValue: context.hasValue,
            hasCaret: context.hasCaret
        )
    }

    private func isPlainCommandV(_ event: CGEvent) -> Bool {
        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        return keyCode == Self.ansiVKeyCode
            && flags.contains(.maskCommand)
            && !flags.contains(.maskControl)
            && !flags.contains(.maskAlternate)
    }

    private func clipboardTail() -> String? {
        guard let pasted = NSPasteboard.general.string(forType: .string), !pasted.isEmpty else {
            return nil
        }
        return String(pasted.suffix(Self.pastePrefixLimit))
    }

    private func logFocusSync(
        source: String,
        expectingSentenceStart: Bool,
        caretIsInsideWord: Bool,
        role: String?,
        hasValue: Bool,
        hasCaret: Bool
    ) {
        guard canWriteDebugLog() else { return }
        DebugLog.append(
            "sync source=\(source) start=\(expectingSentenceStart) insideWord=\(caretIsInsideWord) role=\(role ?? "unknown") hasValue=\(hasValue) hasCaret=\(hasCaret)"
        )
    }
}

/// C-compatible tap callback. `userInfo` is an unretained `EventTapController`.
private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let controller = Unmanaged<EventTapController>.fromOpaque(userInfo).takeUnretainedValue()
    // The tap is installed on the main run loop, so the callback is already on the main actor.
    return MainActor.assumeIsolated {
        controller.handle(type: type, event: event)
    }
}
