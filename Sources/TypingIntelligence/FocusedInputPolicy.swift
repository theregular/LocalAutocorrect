/// Pure rules for deciding whether the focused field should skip autocorrect.
///
/// Spotlight and similar launchers are non-activating panels, so the frontmost
/// app is often *not* the process that owns the focused text field.
public enum FocusedInputPolicy {
    public static let searchFieldSubrole = "AXSearchField"
    public static let comboBoxRole = "AXComboBox"

    /// DOM class tokens that identify embedded terminal inputs (xterm.js, Ghostty, Cove).
    private static let terminalClassNeedles = [
        "xterm-helper-textarea",
        "cove-ghostty-input",
        "xterm",
        "ghostty",
        "terminal-input",
    ]

    /// Skip when either the frontmost app or the focused element's owner is excluded,
    /// when the focused control is a search field / autocomplete combo box, or when
    /// the focused control is an embedded terminal inside an Electron/IDE app.
    public static func shouldSkipAutocorrect(
        frontmostBundleID: String?,
        focusedBundleID: String?,
        role: String?,
        subrole: String?,
        exclusions: AppExclusionList,
        description: String? = nil,
        title: String? = nil,
        domIdentifier: String? = nil,
        domClasses: [String] = [],
        frontmostExecutableName: String? = nil,
        focusedExecutableName: String? = nil
    ) -> Bool {
        if exclusions.contains(
            AppIdentity(
                bundleIdentifier: frontmostBundleID,
                executableName: frontmostExecutableName
            )
        ) {
            return true
        }
        if exclusions.contains(
            AppIdentity(
                bundleIdentifier: focusedBundleID,
                executableName: focusedExecutableName
            )
        ) {
            return true
        }
        if isInlineAutocompleteField(role: role, subrole: subrole) { return true }
        if isEmbeddedTerminalField(
            description: description,
            title: title,
            domIdentifier: domIdentifier,
            domClasses: domClasses
        ) {
            return true
        }
        return false
    }

    /// Search bars and combo boxes often consume Backspace to dismiss inline completion.
    public static func isInlineAutocompleteField(role: String?, subrole: String?) -> Bool {
        if subrole == searchFieldSubrole { return true }
        if role == comboBoxRole { return true }
        return false
    }

    /// Integrated terminals in Electron/IDE apps expose a hidden textarea to Accessibility.
    /// Chat and composer fields (`Message`, `Ask anything`, `Prompt`, `Chat input`) stay unmatched.
    public static func isEmbeddedTerminalField(
        description: String?,
        title: String?,
        domIdentifier: String?,
        domClasses: [String]
    ) -> Bool {
        for cssClass in domClasses {
            let lowered = cssClass.lowercased()
            if terminalClassNeedles.contains(where: { lowered == $0 || lowered.contains($0) }) {
                return true
            }
        }

        if let identifier = domIdentifier?.lowercased(), !identifier.isEmpty {
            if identifier.contains("xterm")
                || identifier.contains("ghostty")
                || identifier.contains("terminal-input")
            {
                return true
            }
        }

        if isTerminalLabel(description) || isTerminalLabel(title) {
            return true
        }
        return false
    }

    /// Prefer the focused element's owner when it is known; otherwise the frontmost app.
    public static func effectiveBundleIdentifier(
        frontmostBundleID: String?,
        focusedBundleID: String?
    ) -> String? {
        if let focusedBundleID, !focusedBundleID.isEmpty {
            return focusedBundleID
        }
        return frontmostBundleID
    }

    private static func isTerminalLabel(_ value: String?) -> Bool {
        guard let value else { return false }
        let lowered = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lowered.isEmpty else { return false }
        if lowered == "terminal" || lowered == "terminal input" { return true }
        if lowered.hasPrefix("terminal ") { return true }
        if lowered.hasSuffix(" terminal") || lowered.hasSuffix(" terminal input") { return true }
        return false
    }
}
