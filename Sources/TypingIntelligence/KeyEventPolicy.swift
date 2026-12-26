/// Pure classification of macOS virtual key codes and modifier flags.
///
/// The event tap sits at `.headInsertEventTap`, so Option/Alt shortcuts can
/// arrive before a window manager consumes them. Any Command, Control, or
/// Option-modified keystroke resets the typing buffer. Navigation and
/// non-character keys that move the caret or delete outside the one-character
/// Backspace model also reset.
public enum KeyEventPolicy {
    public enum Action: Equatable, Sendable {
        /// Drop the rolling buffer. The caret or field context may have changed.
        case reset
        /// Delete the character immediately before the caret.
        case backspace
        /// Return / keypad Enter.
        case newline
        /// Printable input; the host still has to read the Unicode character.
        case character
    }

    public enum ResetReason: String, Equatable, Sendable {
        case modifier
        case navigation
    }

    /// ANSI / navigation virtual key codes used by `CGEvent`.
    public enum KeyCode {
        public static let returnKey: Int64 = 0x24
        public static let tab: Int64 = 0x30
        public static let delete: Int64 = 0x33
        public static let escape: Int64 = 0x35
        public static let keypadEnter: Int64 = 0x4C
        public static let home: Int64 = 0x73
        public static let pageUp: Int64 = 0x74
        public static let forwardDelete: Int64 = 0x75
        public static let end: Int64 = 0x77
        public static let pageDown: Int64 = 0x79
        public static let leftArrow: Int64 = 0x7B
        public static let rightArrow: Int64 = 0x7C
        public static let downArrow: Int64 = 0x7D
        public static let upArrow: Int64 = 0x7E
        public static let help: Int64 = 0x72
    }

    /// Keys that move the caret or delete outside the one-character Backspace model.
    public static let resetKeyCodes: Set<Int64> = [
        KeyCode.leftArrow,
        KeyCode.rightArrow,
        KeyCode.downArrow,
        KeyCode.upArrow,
        KeyCode.home,
        KeyCode.end,
        KeyCode.pageUp,
        KeyCode.pageDown,
        KeyCode.forwardDelete,
        KeyCode.escape,
        KeyCode.help,
        KeyCode.tab,
    ]

    /// Classify a key-down before Unicode extraction.
    public static func classify(
        keyCode: Int64,
        command: Bool,
        control: Bool,
        alternate: Bool
    ) -> Action {
        if command || control || alternate {
            return .reset
        }
        if resetKeyCodes.contains(keyCode) {
            return .reset
        }
        if keyCode == KeyCode.delete {
            return .backspace
        }
        if keyCode == KeyCode.returnKey || keyCode == KeyCode.keypadEnter {
            return .newline
        }
        return .character
    }

    /// Why a classified reset happened, for debug logs.
    public static func resetReason(
        command: Bool,
        control: Bool,
        alternate: Bool
    ) -> ResetReason {
        if command || control || alternate {
            return .modifier
        }
        return .navigation
    }
}
