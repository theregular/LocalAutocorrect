import CoreGraphics
import Foundation
import TypingIntelligence

/// Posts tagged synthetic keyboard events that replace a just-typed word.
enum TextInjector {
    private static let backspaceKeyCode: CGKeyCode = 0x33

    static func apply(_ rewrite: TextRewrite) {
        let source = CGEventSource(stateID: .hidSystemState)
        for _ in 0..<rewrite.deleteCount {
            postKey(backspaceKeyCode, source: source)
        }
        for character in rewrite.insert {
            postUnicode(character, source: source)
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

    private static func postUnicode(_ character: Character, source: CGEventSource?) {
        let utf16 = Array(String(character).utf16)
        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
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
