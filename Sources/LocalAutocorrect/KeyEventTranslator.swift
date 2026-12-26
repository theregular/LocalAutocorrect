import CoreGraphics
import Foundation
import TypingIntelligence

/// Maps a `CGEvent` key-down onto a typing-engine input, or a reset.
enum KeyEventTranslator {
    private static let resetKeyCodes: Set<Int64> = [
        0x7B, // left
        0x7C, // right
        0x7D, // down
        0x7E, // up
        0x73, // home
        0x77, // end
        0x74, // page up
        0x79, // page down
        0x75, // forward delete
        0x35, // escape
        0x72, // help
    ]

    private static let backspaceKeyCode: Int64 = 0x33
    private static let returnKeyCode: Int64 = 0x24
    private static let keypadEnterKeyCode: Int64 = 0x4C
    private static let tabKeyCode: Int64 = 0x30

    enum Translation {
        case input(TypingInput)
        case ignore
    }

    static func translate(_ event: CGEvent) -> Translation {
        let flags = event.flags
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            return .input(.reset)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        if resetKeyCodes.contains(keyCode) {
            return .input(.reset)
        }
        if keyCode == backspaceKeyCode {
            return .input(.backspace)
        }
        if keyCode == returnKeyCode || keyCode == keypadEnterKeyCode {
            return .input(.character("\n"))
        }
        if keyCode == tabKeyCode {
            return .input(.character("\t"))
        }

        guard let character = unicodeCharacter(from: event) else {
            return .ignore
        }
        return .input(.character(character))
    }

    private static func unicodeCharacter(from event: CGEvent) -> Character? {
        var length = 0
        var buffer = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(
            maxStringLength: 8,
            actualStringLength: &length,
            unicodeString: &buffer
        )
        guard length > 0 else { return nil }
        let string = String(utf16CodeUnits: buffer, count: length)
        guard let character = string.first else { return nil }
        // Ignore non-printing control characters other than those handled above.
        if character.unicodeScalars.allSatisfy({ CharacterSet.controlCharacters.contains($0) }) {
            return nil
        }
        return character
    }
}
