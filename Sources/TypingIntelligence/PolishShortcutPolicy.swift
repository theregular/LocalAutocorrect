/// Pure classification of the one-shot polish shortcut.
public enum PolishShortcutPolicy {
    /// `kVK_ANSI_V`
    public static let ansiVKeyCode: Int64 = 0x09

    /// `true` for Option+Command+V without Control.
    public static func isPolishShortcut(
        keyCode: Int64,
        command: Bool,
        alternate: Bool,
        control: Bool
    ) -> Bool {
        keyCode == ansiVKeyCode && command && alternate && !control
    }
}
