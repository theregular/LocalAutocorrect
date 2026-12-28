/// Pure classification of the personal-dictionary shortcut.
public enum DictionaryShortcutPolicy {
    /// `kVK_ANSI_D`
    public static let ansiDKeyCode: Int64 = 0x02

    /// `true` for Option+Command+D without Control.
    public static func isDictionaryShortcut(
        keyCode: Int64,
        command: Bool,
        alternate: Bool,
        control: Bool
    ) -> Bool {
        keyCode == ansiDKeyCode && command && alternate && !control
    }
}
