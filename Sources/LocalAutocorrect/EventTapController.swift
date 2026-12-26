import AppKit
import CoreGraphics
import TypingIntelligence

/// Global session event tap that feeds keystrokes into `TypingEngine`.
final class EventTapController {
    private let engine: TypingEngine
    private let settingsStore: SettingsStore

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var watchdog: Timer?
    /// While true, key events are passed through so injected edits cannot undo themselves.
    private var isInjecting = false

    init(engine: TypingEngine, settingsStore: SettingsStore) {
        self.engine = engine
        self.settingsStore = settingsStore
    }

    deinit {
        stop()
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

        watchdog = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.reenableIfNeeded()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(frontmostAppDidChange),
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
            resetEngineFromFocus()
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        if shouldBypass() {
            engine.reset(expectingSentenceStart: false)
            return Unmanaged.passUnretained(event)
        }

        engine.settings = settingsStore.typingSettings

        switch KeyEventTranslator.translate(event) {
        case .ignore:
            return Unmanaged.passUnretained(event)
        case .input(.reset):
            resetEngineFromFocus()
            return Unmanaged.passUnretained(event)
        case .input(let input):
            switch engine.handle(input) {
            case .passThrough:
                return Unmanaged.passUnretained(event)
            case .rewrite(let rewrite):
                isInjecting = true
                TextInjector.apply(rewrite)
                isInjecting = false
                return nil
            }
        }
    }

    private func shouldBypass() -> Bool {
        if !settingsStore.isEnabled { return true }
        if SecureInput.isEnabled { return true }

        let frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let focus = FocusedTextContext.readFocusSnapshot()
        return FocusedInputPolicy.shouldSkipAutocorrect(
            frontmostBundleID: frontmostBundleID,
            focusedBundleID: focus?.bundleIdentifier,
            role: focus?.role,
            subrole: focus?.subrole,
            exclusions: settingsStore.exclusions
        )
    }

    private func reenableIfNeeded() {
        guard let tap, !CGEvent.tapIsEnabled(tap: tap) else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    @objc private func frontmostAppDidChange() {
        resetEngineFromFocus()
    }

    private func resetEngineFromFocus() {
        let context = FocusedTextContext.caretResetContext()
        engine.reset(
            expectingSentenceStart: context.expectingSentenceStart,
            skipAutocorrectUntilWordBoundary: context.caretIsInsideWord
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
    return controller.handle(type: type, event: event)
}
