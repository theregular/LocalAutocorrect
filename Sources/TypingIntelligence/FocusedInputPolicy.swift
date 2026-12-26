/// Pure rules for deciding whether the focused field should skip autocorrect.
///
/// Spotlight and similar launchers are non-activating panels, so the frontmost
/// app is often *not* the process that owns the focused text field.
public enum FocusedInputPolicy {
    public static let searchFieldSubrole = "AXSearchField"
    public static let comboBoxRole = "AXComboBox"

    /// Skip when either the frontmost app or the focused element's owner is excluded,
    /// or when the focused control is a search field / autocomplete combo box.
    public static func shouldSkipAutocorrect(
        frontmostBundleID: String?,
        focusedBundleID: String?,
        role: String?,
        subrole: String?,
        exclusions: AppExclusionList
    ) -> Bool {
        if exclusions.contains(frontmostBundleID) { return true }
        if exclusions.contains(focusedBundleID) { return true }
        if isInlineAutocompleteField(role: role, subrole: subrole) { return true }
        return false
    }

    /// Search bars and combo boxes often consume Backspace to dismiss inline completion.
    public static func isInlineAutocompleteField(role: String?, subrole: String?) -> Bool {
        if subrole == searchFieldSubrole { return true }
        if role == comboBoxRole { return true }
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
}
