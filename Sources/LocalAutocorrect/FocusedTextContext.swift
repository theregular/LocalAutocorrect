import AppKit
import ApplicationServices
import Foundation
import TypingIntelligence

/// Reads the focused field through Accessibility.
enum FocusedTextContext {
    struct FocusSnapshot {
        let bundleIdentifier: String?
        let role: String?
        let subrole: String?
        let value: String
        let caretUTF16: Int
    }

    /// Caret context used to restore engine state after a click, arrow, or app switch.
    struct CaretResetContext {
        /// `true` when the next word should be capitalised.
        let expectingSentenceStart: Bool
        /// `true` when Accessibility shows the caret inside an existing word.
        let caretIsInsideWord: Bool
    }

    /// `true` when the next word should be capitalised.
    ///
    /// If Accessibility cannot read the field, default to sentence-start so a fresh
    /// input still capitalises. Mid-sentence clicks are only suppressed when AX
    /// reports a caret that is clearly inside existing text.
    static func shouldCapitaliseNextWord() -> Bool {
        caretResetContext().expectingSentenceStart
    }

    /// Read sentence-start and mid-word state from the focused field.
    ///
    /// If Accessibility cannot read the field, treat it as a fresh sentence start
    /// and do not skip autocorrect. Mid-word skips apply only when AX reports a
    /// word character immediately before the caret.
    static func caretResetContext() -> CaretResetContext {
        guard let snapshot = readFocusSnapshot() else {
            return CaretResetContext(expectingSentenceStart: true, caretIsInsideWord: false)
        }

        if snapshot.value.isEmpty {
            return CaretResetContext(expectingSentenceStart: true, caretIsInsideWord: false)
        }

        let caret = snapshot.caretUTF16
        if caret <= 0 {
            return CaretResetContext(expectingSentenceStart: true, caretIsInsideWord: false)
        }

        let nsValue = snapshot.value as NSString
        let clamped = min(caret, nsValue.length)
        let prefix = nsValue.substring(to: clamped)
        return CaretResetContext(
            expectingSentenceStart: SentenceContext.isSentenceStart(beforeCaret: prefix),
            caretIsInsideWord: WordHeuristics.prefixEndsInsideWord(prefix)
        )
    }

    static func readFocusSnapshot() -> FocusSnapshot? {
        guard let element = focusedElement() else { return nil }

        var pid: pid_t = 0
        let bundleIdentifier: String?
        if AXUIElementGetPid(element, &pid) == .success {
            bundleIdentifier = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        } else {
            bundleIdentifier = nil
        }

        return FocusSnapshot(
            bundleIdentifier: bundleIdentifier,
            role: stringAttribute(kAXRoleAttribute, from: element),
            subrole: stringAttribute(kAXSubroleAttribute, from: element),
            value: stringAttribute(kAXValueAttribute, from: element) ?? "",
            caretUTF16: caretLocation(of: element) ?? 0
        )
    }

    private static func focusedElement() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        var focusedObject: AnyObject?
        let focusedStatus = AXUIElementCopyAttributeValue(
            system,
            kAXFocusedUIElementAttribute as CFString,
            &focusedObject
        )
        guard focusedStatus == .success, let focusedObject else { return nil }
        return (focusedObject as! AXUIElement)
    }

    private static func stringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        var valueObject: AnyObject?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &valueObject)
        guard status == .success else { return nil }
        return valueObject as? String
    }

    private static func caretLocation(of element: AXUIElement) -> Int? {
        var rangeObject: AnyObject?
        let rangeStatus = AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextRangeAttribute as CFString,
            &rangeObject
        )
        guard rangeStatus == .success, let rangeObject else { return nil }
        let axValue = rangeObject as! AXValue
        var range = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &range) else { return nil }
        return range.location
    }
}
