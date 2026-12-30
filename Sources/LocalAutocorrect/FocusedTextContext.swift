import AppKit
import ApplicationServices
import Darwin
import Foundation
import TypingIntelligence

/// Reads the focused field through Accessibility.
enum FocusedTextContext {
    /// PIDs for which `AXManualAccessibility` has already been requested.
    private static var manualAccessibilityPIDs: Set<pid_t> = []
    private static let manualAccessibilityPIDCap = 64
    private static let focusedDescentLimit = 3
    private static let parentWalkLimit = 6

    /// `AXTextMarkerRangeCopyStartMarker` is not in the public Swift overlay.
    private typealias AXTextMarkerRangeCopyStartMarkerFn =
        @convention(c) (AnyObject) -> Unmanaged<AnyObject>?

    private static let copyStartMarkerFromRange: AXTextMarkerRangeCopyStartMarkerFn? = {
        // RTLD_DEFAULT is `#define RTLD_DEFAULT ((void *) -2)` and is not imported into Swift on macOS.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "AXTextMarkerRangeCopyStartMarker") else {
            return nil
        }
        return unsafeBitCast(symbol, to: AXTextMarkerRangeCopyStartMarkerFn.self)
    }()

    struct FocusSnapshot {
        let bundleIdentifier: String?
        let executableName: String?
        let role: String?
        let subrole: String?
        /// `nil` when AX could not read the field contents.
        let value: String?
        /// `nil` when AX could not read the caret. UTF-16 offset.
        let caretUTF16: Int?
        /// Confirmed prefix from Text Markers when `value` or `caretUTF16` is missing.
        let prefixBeforeCaret: String?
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
        /// `true` when Accessibility confirmed the field value and caret, or a Text Marker prefix.
        let isKnown: Bool
        /// `"ax"`, `"marker"`, or `"unknown"`. Never includes field text.
        let source: String
        let role: String?
        let hasValue: Bool
        let hasCaret: Bool
    }

    /// `true` when the next word should be capitalised.
    static func shouldCapitaliseNextWord() -> Bool {
        caretResetContext().expectingSentenceStart
    }

    /// Read sentence-start and mid-word state from the focused field.
    ///
    /// Unknown AX reads never guess sentence-start. Only a confirmed empty field,
    /// caret at 0, a sentence-ending prefix, or a confirmed Text Marker prefix
    /// capitalises the next word.
    static func caretResetContext() -> CaretResetContext {
        guard let snapshot = readFocusSnapshot() else {
            return CaretResetContext(
                expectingSentenceStart: CaretContext.unknown.expectingSentenceStart,
                caretIsInsideWord: CaretContext.unknown.caretIsInsideWord,
                recentTextPrefix: CaretContext.unknown.recentTextPrefix,
                isKnown: false,
                source: "unknown",
                role: nil,
                hasValue: false,
                hasCaret: false
            )
        }

        var evaluation = CaretContext.evaluate(
            value: snapshot.value,
            caretUTF16: snapshot.caretUTF16
        )
        var source = evaluation.isKnown ? "ax" : "unknown"
        if !evaluation.isKnown, let prefix = snapshot.prefixBeforeCaret {
            evaluation = CaretContext.evaluate(prefixBeforeCaret: prefix)
            source = "marker"
        }

        return CaretResetContext(
            expectingSentenceStart: evaluation.expectingSentenceStart,
            caretIsInsideWord: evaluation.caretIsInsideWord,
            recentTextPrefix: evaluation.recentTextPrefix,
            isKnown: evaluation.isKnown,
            source: source,
            role: snapshot.role,
            hasValue: snapshot.value != nil,
            hasCaret: snapshot.caretUTF16 != nil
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

    /// Focused text element after Chromium descent / parent walk, if any.
    static func focusedTextElement() -> AXUIElement? {
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            enableManualAccessibilityIfNeeded(for: pid)
        }
        guard let originallyFocused = focusedElement() else { return nil }

        var element = originallyFocused
        var role = stringAttribute(kAXRoleAttribute, from: element)
        var value = stringAttribute(kAXValueAttribute, from: element)

        var descent = 0
        while value == nil,
              descent < focusedDescentLimit,
              role == "AXWebArea" || role == "AXGroup"
        {
            guard let nested = copyFocusedElement(from: element) else { break }
            element = nested
            role = stringAttribute(kAXRoleAttribute, from: element)
            value = stringAttribute(kAXValueAttribute, from: element)
            descent += 1
        }

        if value == nil || stringAttribute(kAXSelectedTextAttribute as String, from: element) == nil {
            if let ancestor = enclosingTextElement(startingFrom: element),
               !elementsEqual(ancestor, element)
            {
                element = ancestor
            }
        }
        return element
    }

    static func stringAttribute(_ attribute: String, from element: AXUIElement) -> String? {
        attributeObject(attribute, from: element) as? String
    }

    static func readFocusSnapshot() -> FocusSnapshot? {
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            enableManualAccessibilityIfNeeded(for: pid)
        }

        guard let originallyFocused = focusedElement() else { return nil }

        var collectedMetadata = [metadata(from: originallyFocused)]
        var element = originallyFocused
        var role = stringAttribute(kAXRoleAttribute, from: element)
        var value = stringAttribute(kAXValueAttribute, from: element)

        // Chromium/Electron can report AXWebArea or AXGroup as focused right after
        // an app switch, before the tree descends into the real AXTextArea.
        var descent = 0
        while value == nil,
              descent < focusedDescentLimit,
              role == "AXWebArea" || role == "AXGroup"
        {
            guard let nested = copyFocusedElement(from: element) else { break }
            element = nested
            collectedMetadata.append(metadata(from: element))
            role = stringAttribute(kAXRoleAttribute, from: element)
            value = stringAttribute(kAXValueAttribute, from: element)
            descent += 1
        }

        var caretUTF16 = caretLocation(of: element)

        // Chromium/ProseMirror often focuses an inner AXGroup / AXStaticText child.
        // Walk up to the enclosing AXTextArea / AXTextField when value or caret is missing.
        if value == nil || caretUTF16 == nil {
            if let ancestor = enclosingTextElement(startingFrom: element),
               !elementsEqual(ancestor, element)
            {
                collectedMetadata.append(metadata(from: ancestor))
                element = ancestor
                role = stringAttribute(kAXRoleAttribute, from: element)
                value = stringAttribute(kAXValueAttribute, from: element)
                caretUTF16 = caretLocation(of: element)
            }
        }

        var prefixBeforeCaret: String?
        if value == nil || caretUTF16 == nil {
            prefixBeforeCaret = readPrefixViaTextMarkers(from: element)
            if prefixBeforeCaret == nil, !elementsEqual(originallyFocused, element) {
                prefixBeforeCaret = readPrefixViaTextMarkers(from: originallyFocused)
            }
        }

        var pid: pid_t = 0
        let bundleIdentifier: String?
        let executableName: String?
        if AXUIElementGetPid(element, &pid) == .success,
           let running = NSRunningApplication(processIdentifier: pid)
        {
            bundleIdentifier = running.bundleIdentifier
            executableName = running.exclusionExecutableName
        } else {
            bundleIdentifier = nil
            executableName = nil
        }

        let merged = mergedMetadata(collectedMetadata)
        return FocusSnapshot(
            bundleIdentifier: bundleIdentifier,
            executableName: executableName,
            role: role,
            subrole: stringAttribute(kAXSubroleAttribute, from: element),
            value: value,
            caretUTF16: caretUTF16,
            prefixBeforeCaret: prefixBeforeCaret,
            description: merged.description,
            title: merged.title,
            domIdentifier: merged.domIdentifier,
            domClasses: merged.domClasses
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

    private static func parentElement(of element: AXUIElement) -> AXUIElement? {
        var parentObject: AnyObject?
        let status = AXUIElementCopyAttributeValue(
            element,
            kAXParentAttribute as CFString,
            &parentObject
        )
        guard status == .success, let parentObject else { return nil }
        return (parentObject as! AXUIElement)
    }

    /// Walk up to six parents looking for a text field that can supply value, caret, or markers.
    private static func enclosingTextElement(startingFrom element: AXUIElement) -> AXUIElement? {
        let currentRole = stringAttribute(kAXRoleAttribute, from: element)
        if isTextInputRole(currentRole) {
            return element
        }

        var current = element
        for _ in 0..<parentWalkLimit {
            guard let parent = parentElement(of: current) else { break }
            current = parent
            let role = stringAttribute(kAXRoleAttribute, from: current)
            if isTextInputRole(role) {
                return current
            }
            let value = stringAttribute(kAXValueAttribute, from: current)
            let caret = caretLocation(of: current)
            if value != nil, caret != nil {
                return current
            }
            if hasTextMarkerSupport(current) {
                return current
            }
        }
        return nil
    }

    private static func isTextInputRole(_ role: String?) -> Bool {
        role == "AXTextArea" || role == "AXTextField"
    }

    private static func hasTextMarkerSupport(_ element: AXUIElement) -> Bool {
        attributeObject("AXStartTextMarker", from: element) != nil
            && attributeObject("AXSelectedTextMarkerRange", from: element) != nil
    }

    /// Confirmed text before the caret using Chromium Text Marker parameterized attributes.
    ///
    /// Returns `nil` on any failure. An empty string is a confirmed empty prefix.
    private static func readPrefixViaTextMarkers(from element: AXUIElement) -> String? {
        guard let startMarker = attributeObject("AXStartTextMarker", from: element) else {
            return nil
        }
        guard let selectedRange = attributeObject("AXSelectedTextMarkerRange", from: element) else {
            return nil
        }
        guard let copyStartMarkerFromRange else { return nil }
        guard let caretStartUnmanaged = copyStartMarkerFromRange(selectedRange) else {
            return nil
        }
        let caretStartMarker = caretStartUnmanaged.takeRetainedValue()

        var prefixRangeObject: AnyObject?
        let rangeStatus = AXUIElementCopyParameterizedAttributeValue(
            element,
            "AXTextMarkerRangeForUnorderedTextMarkers" as CFString,
            [startMarker, caretStartMarker] as CFArray,
            &prefixRangeObject
        )
        guard rangeStatus == .success, let prefixRange = prefixRangeObject else { return nil }

        var prefixStringObject: AnyObject?
        let stringStatus = AXUIElementCopyParameterizedAttributeValue(
            element,
            "AXStringForTextMarkerRange" as CFString,
            prefixRange,
            &prefixStringObject
        )
        guard stringStatus == .success else { return nil }
        return prefixStringObject as? String
    }

    private static func attributeObject(_ attribute: String, from element: AXUIElement) -> AnyObject? {
        var valueObject: AnyObject?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &valueObject)
        guard status == .success else { return nil }
        return valueObject
    }

    /// Chromium may expose `AXDOMClassList` as `[String]` or as a space/comma-separated string.
    private static func domClassList(from element: AXUIElement) -> [String] {
        guard let valueObject = attributeObject("AXDOMClassList", from: element) else { return [] }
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

    private struct ElementMetadata {
        let description: String?
        let title: String?
        let domIdentifier: String?
        let domClasses: [String]
    }

    private static func metadata(from element: AXUIElement) -> ElementMetadata {
        ElementMetadata(
            description: stringAttribute(kAXDescriptionAttribute, from: element),
            title: stringAttribute(kAXTitleAttribute, from: element),
            domIdentifier: stringAttribute("AXDOMIdentifier", from: element),
            domClasses: domClassList(from: element)
        )
    }

    /// Keep terminal-identifying labels and DOM classes from the originally focused
    /// node even after walking up to an enclosing text area.
    private static func mergedMetadata(_ items: [ElementMetadata]) -> ElementMetadata {
        var description: String?
        var title: String?
        var identifier: String?
        var classes: [String] = []
        var seenClasses = Set<String>()

        for item in items {
            if description == nil { description = item.description }
            if title == nil { title = item.title }
            if identifier == nil { identifier = item.domIdentifier }
            for cssClass in item.domClasses where seenClasses.insert(cssClass).inserted {
                classes.append(cssClass)
            }
        }

        if let terminal = items.first(where: {
            FocusedInputPolicy.isEmbeddedTerminalField(
                description: $0.description,
                title: $0.title,
                domIdentifier: $0.domIdentifier,
                domClasses: $0.domClasses
            )
        }) {
            return ElementMetadata(
                description: terminal.description ?? description,
                title: terminal.title ?? title,
                domIdentifier: terminal.domIdentifier ?? identifier,
                domClasses: classes
            )
        }

        return ElementMetadata(
            description: description,
            title: title,
            domIdentifier: identifier,
            domClasses: classes
        )
    }

    private static func elementsEqual(_ lhs: AXUIElement, _ rhs: AXUIElement) -> Bool {
        CFEqual(lhs, rhs)
    }
}
