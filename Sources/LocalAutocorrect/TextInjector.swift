import CoreGraphics
import Foundation
import TypingIntelligence

/// Posts tagged synthetic keyboard events that replace a just-typed word.
enum TextInjector {
    private static let backspaceKeyCode: CGKeyCode = 0x33
    /// `kVK_Space`
    private static let spaceKeyCode: CGKeyCode = 0x31
    /// `kVK_Return`
    private static let returnKeyCode: CGKeyCode = 0x24
    /// `kVK_Tab`
    private static let tabKeyCode: CGKeyCode = 0x30

    static func apply(_ rewrite: TextRewrite) {
        let source = CGEventSource(stateID: .hidSystemState)
        for _ in 0..<rewrite.deleteCount {
            postKey(backspaceKeyCode, source: source)
        }
        for character in rewrite.insert {
            if let keyCode = delimiterKeyCode(for: character) {
                // Terminals and some web views read the virtual keycode. `virtualKey: 0`
                // is `kVK_ANSI_A`, so a synthetic space after `cd` became `cda`.
                postUnicode(character, virtualKey: keyCode, source: source)
            } else {
                postUnicode(character, virtualKey: 0, source: source)
            }
        }
    }

    private static func delimiterKeyCode(for character: Character) -> CGKeyCode? {
        switch character {
        case " ":
            return spaceKeyCode
        case "\n", "\r":
            return returnKeyCode
        case "\t":
            return tabKeyCode
        default:
            return nil
        }
    }

    private static func postKey(_ keyCode: CGKeyCode, source: CGEventSource?) {
        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        else { return }

        SyntheticEventMarker.stamp(down, source: source)
        SyntheticEventMarker.stamp(up, source: source)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private static func postUnicode(
        _ character: Character,
        virtualKey: CGKeyCode,
        source: CGEventSource?
    ) {
        let utf16 = Array(String(character).utf16)
        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false)
        else { return }

        utf16.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            down.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: base)
            up.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: base)
        }

        SyntheticEventMarker.stamp(down, source: source)
        SyntheticEventMarker.stamp(up, source: source)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
