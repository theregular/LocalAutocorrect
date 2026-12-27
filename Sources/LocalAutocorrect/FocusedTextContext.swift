import AppKit
import ApplicationServices
import Foundation
import TypingIntelligence

/// Reads the focused field through Accessibility.
enum FocusedTextContext {
    /// PIDs for which `AXManualAccessibility` has already been requested.
    private static var manualAccessibilityPIDs: Set<pid_t> = []
    private static let manualAccessibilityPIDCap = 64

    struct FocusSnapshot {
        let bundleIdentifier: String?
        let role: String?
        let subrole: String?
        /// `nil` when AX could not read the field contents.
        let value: String?
        /// `nil` when AX could not read the caret. UTF-16 offset.
        let caretUTF16: Int?
        let description: String?
        let title: String?
        let domIdentifier: String?
        let domClasses: [String]
    }

    /// Caret context used to restore engine state after a click, arrow, or app switch.
    struct CaretResetContext {
        /// `true` when the next word should be capitalised.
        let expectingSentenceStart: Bool
        /// `true` when Accessibility shows the caret inside an existing word.
        let caretIsInsideWord: Bool
        /// Last ~160 characters before the caret, or `""` when AX is unknown.
        let recentTextPrefix: String
        /// `true` when Accessibility confirmed the field value and caret.
        let isKnown: Bool
    }

    /// `true` when the next word should be capitalised.
    static func shouldCapitaliseNextWord() -> Bool {
        caretResetContext().expectingSentenceStart
    }

    /// Read sentence-start and mid-word state from the focused field.
    ///
    /// Unknown AX reads never guess sentence-start. Only a confirmed empty field,
    /// caret at 0, or a sentence-ending prefix capitalises the next word.
    static func caretResetContext() -> CaretResetContext {
        let evaluation: CaretContext.Evaluation
        if let snapshot = readFocusSnapshot() {
            evaluation = CaretContext.evaluate(
                value: snapshot.value,
                caretUTF16: snapshot.caretUTF16
            )
        } else {
            evaluation = CaretContext.unknown
        }
        return CaretResetContext(
            expectingSentenceStart: evaluation.expectingSentenceStart,
            caretIsInsideWord: evaluation.caretIsInsideWord,
            recentTextPrefix: evaluation.recentTextPrefix,
            isKnown: evaluation.isKnown
        )
    }

    /// Ask Chromium/Electron to expose a full AX tree. Native apps ignore this.
    ///
    /// Called once per PID. Failures are silent so apps that do not support
    /// `AXManualAccessibility` keep working as before.
    static func enableManualAccessibilityIfNeeded(for pid: pid_t) {
        pruneManualAccessibilityPIDs()
        guard pid > 0 else { return }
        if manualAccessibilityPIDs.contains(pid) { return }

        let appElement = AXUIElementCreateApplication(pid)
        _ = AXUIElementSetAttributeValue(
            appElement,
            "AXManualAccessibility" as CFString,
            kCFBooleanTrue
        )
        manualAccessibilityPIDs.insert(pid)
        if manualAccessibilityPIDs.count > manualAccessibilityPIDCap {
            pruneManualAccessibilityPIDs(forceCap: true)
        }
    }

    static func readFocusSnapshot() -> FocusSnapshot? {
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            enableManualAccessibilityIfNeeded(for: pid)
        }

        guard var element = focusedElement() else { return nil }

        var role = stringAttribute(kAXRoleAttribute, from: element)
        var value = stringAttribute(kAXValueAttribute, from: element)
        // Chromium/Electron can report AXWebArea or AXGroup as focused right after
        // an app switch, before the tree descends into the real AXTextArea.
        if value == nil, role == "AXWebArea" || role == "AXGroup" {
            if let nested = copyFocusedElement(from: element) {
                element = nested
                role = stringAttribute(kAXRoleAttribute, from: element)
                value = stringAttribute(kAXValueAttribute, from: element)
            }
        }

        var pid: pid_t = 0
        let bundleIdentifier: String?
        if AXUIElementGetPid(element, &pid) == .success {
            bundleIdentifier = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        } else {
            bundleIdentifier = nil
        }

        return FocusSnapshot(
            bundleIdentifier: bundleIdentifier,
            role: role,
            subrole: stringAttribute(kAXSubroleAttribute, from: element),
            value: value,
            caretUTF16: caretLocation(of: element),
            description: stringAttribute(kAXDescriptionAttribute, from: element),
            title: stringAttribute(kAXTitleAttribute, from: element),
            domIdentifier: stringAttribute("AXDOMIdentifier", from: element),
            domClasses: domClassList(from: element)
        )
    }

    private static func pruneManualAccessibilityPIDs(forceCap: Bool = false) {
        manualAccessibilityPIDs = manualAccessibilityPIDs.filter { pid in
            NSRunningApplication(processIdentifier: pid) != nil
        }
        guard forceCap, manualAccessibilityPIDs.count > manualAccessibilityPIDCap else { return }
        let overflow = manualAccessibilityPIDs.count - manualAccessibilityPIDCap
        for pid in manualAccessibilityPIDs.prefix(overflow) {
            manualAccessibilityPIDs.remove(pid)
        }
    }

    private static func focusedElement() -> AXUIElement? {
        if let element = copyFocusedElement(from: AXUIElementCreateSystemWide()) {
            return element
        }
        // System-wide focus can fail immediately after an app switch. Fall back
        // to the frontmost application's focused element.
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid > 0 else {
            return nil
        }
        return copyFocusedElement(from: AXUIElementCreateApplication(pid))
    }

    private static func copyFocusedElement(from element: AXUIElement) -> AXUIElement? {
        var focusedObject: AnyObject?
        let focusedStatus = AXUIElementCopyAttributeValue(
            element,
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

    /// Chromium may expose `AXDOMClassList` as `[String]` or as a space/comma-separated string.
    private static func domClassList(from element: AXUIElement) -> [String] {
        var valueObject: AnyObject?
        let status = AXUIElementCopyAttributeValue(
            element,
            "AXDOMClassList" as CFString,
            &valueObject
        )
        guard status == .success, let valueObject else { return [] }
        if let classes = valueObject as? [String] {
            return classes
        }
        if let classes = valueObject as? [Any] {
            return classes.compactMap { $0 as? String }
        }
        if let raw = valueObject as? String {
            return raw
                .split { $0.isWhitespace || $0 == "," }
                .map(String.init)
                .filter { !$0.isEmpty }
        }
        return []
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
