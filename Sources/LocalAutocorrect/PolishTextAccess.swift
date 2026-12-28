import AppKit
import ApplicationServices
import Foundation

/// Reads and replaces the focused field or selection for one-shot polish.
enum PolishTextAccess {
    struct Target {
        var text: String
        var isSelection: Bool
        var usedAccessibility: Bool
    }

    /// Prefer Accessibility. Fall back to a clipboard-preserving copy when AX cannot read the field.
    static func readTarget() async -> Target? {
        if let axTarget = readAccessibilityTarget() {
            return axTarget
        }
        return await readClipboardTarget()
    }

    /// Replace the polished span. Paste keeps a normal Command-Z undo stack.
    static func replace(_ polished: String, target: Target) async -> Bool {
        let snapshot = PasteboardStore.snapshot()
        defer { PasteboardStore.restore(snapshot) }
        if target.isSelection {
            TextInjector.pasteReplacingSelection(polished)
        } else {
            TextInjector.pasteReplacingEntireField(polished)
        }
        try? await Task.sleep(nanoseconds: 80_000_000)
        return true
    }

    private static func readAccessibilityTarget() -> Target? {
        guard let element = FocusedTextContext.focusedTextElement() else { return nil }

        if let selected = FocusedTextContext.stringAttribute(kAXSelectedTextAttribute as String, from: element),
           !selected.isEmpty
        {
            return Target(text: selected, isSelection: true, usedAccessibility: true)
        }

        if let value = FocusedTextContext.stringAttribute(kAXValueAttribute as String, from: element),
           !value.isEmpty
        {
            return Target(text: value, isSelection: false, usedAccessibility: true)
        }

        return nil
    }

    /// Copy the current selection, or select-all when nothing is selected.
    private static func readClipboardTarget() async -> Target? {
        let snapshot = PasteboardStore.snapshot()
        defer { PasteboardStore.restore(snapshot) }

        PasteboardStore.replaceString("", on: .general)
        TextInjector.postCommandKey(TextInjector.ansiCKeyCode)
        try? await Task.sleep(nanoseconds: 80_000_000)

        if let copied = PasteboardStore.string(), !copied.isEmpty {
            return Target(text: copied, isSelection: true, usedAccessibility: false)
        }

        TextInjector.postCommandKey(TextInjector.ansiAKeyCode)
        try? await Task.sleep(nanoseconds: 50_000_000)
        PasteboardStore.replaceString("", on: .general)
        TextInjector.postCommandKey(TextInjector.ansiCKeyCode)
        try? await Task.sleep(nanoseconds: 80_000_000)

        guard let full = PasteboardStore.string(), !full.isEmpty else {
            return nil
        }
        return Target(text: full, isSelection: false, usedAccessibility: false)
    }
}
