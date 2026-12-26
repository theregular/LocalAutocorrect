import CoreGraphics
import Foundation
import TypingIntelligence

/// Maps a `CGEvent` key-down onto a typing-engine input, or a reset.
enum KeyEventTranslator {
    enum Translation {
        case input(TypingInput)
        case ignore
    }

    static func translate(_ event: CGEvent) -> Translation {
        let flags = event.flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let action = KeyEventPolicy.classify(
            keyCode: keyCode,
            command: flags.contains(.maskCommand),
            control: flags.contains(.maskControl),
            alternate: flags.contains(.maskAlternate)
        )

        switch action {
        case .reset:
            return .input(.reset)
        case .backspace:
            return .input(.backspace)
        case .newline:
            return .input(.character("\n"))
        case .character:
            guard let character = unicodeCharacter(from: event) else {
                return .ignore
            }
            return .input(.character(character))
        }
    }

    static func resetReason(for event: CGEvent) -> KeyEventPolicy.ResetReason {
        let flags = event.flags
        return KeyEventPolicy.resetReason(
            command: flags.contains(.maskCommand),
            control: flags.contains(.maskControl),
            alternate: flags.contains(.maskAlternate)
        )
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
