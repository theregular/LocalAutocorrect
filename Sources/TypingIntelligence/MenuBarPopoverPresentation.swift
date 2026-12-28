import Foundation

/// Pure labels, enablement, and dismiss rules for the menu-bar popover.
///
/// AppKit owns the `NSPopover`; this type stays free of UI frameworks so the
/// status line, model-memory controls, and close-after-action policy can be
/// unit-tested on Linux.
public enum MenuBarPopoverPresentation {
    public static let preferredWidth: Double = 300
    public static let dictionaryShortcutHint = "⌥⌘D"
    public static let addWordsTitle = "Add Words…"
    public static let dictionaryChipListMaxHeight: Double = 110

    /// Actions that leave the popover, open another window, or quit.
    public enum ExternalAction: String, Equatable, Sendable, CaseIterable {
        case openPersonalDictionary
        case openConfigFile
        case openDebugLog
        case openAccessibilitySettings
        case quit
    }

    /// In-popover settings changes that must leave the panel open.
    public enum InteractiveAction: String, Equatable, Sendable, CaseIterable {
        case toggleEnabled
        case toggleAutoCapitalise
        case toggleAutocorrect
        case toggleFixDoubleCaps
        case toggleExcludeCurrentApp
        case togglePolishShortcut
        case selectModel
        case toggleKeepModelLoaded
        case selectIdleUnloadMinutes
        case unloadModel
        case toggleDebugLogging
        case removeDictionaryWord
    }

    public static func statusLine(
        liveStatus: String?,
        accessibilityGranted: Bool,
        isEnabled: Bool
    ) -> String {
        if let liveStatus {
            let trimmed = liveStatus.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        if !accessibilityGranted {
            return "Accessibility needed"
        }
        if !isEnabled {
            return "Paused"
        }
        return "Ready"
    }

    public static func modelLoadedStatus(
        modelDisplayName: String?,
        modelLoaded: Bool,
        modelsAvailable: Bool
    ) -> String {
        guard modelsAvailable else {
            return "No models available"
        }
        let name = modelDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = (name?.isEmpty == false) ? name! : "Model"
        return modelLoaded ? "\(resolvedName) loaded" : "\(resolvedName) not loaded"
    }

    public static func exclusionToggleTitle(appName: String) -> String {
        let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? "Current App" : trimmed
        return "Exclude \(resolved)"
    }

    public static func autoUnloadPickerEnabled(keepModelLoaded: Bool) -> Bool {
        !keepModelLoaded
    }

    public static func unloadButtonEnabled(modelLoaded: Bool) -> Bool {
        modelLoaded
    }

    public static func idleUnloadLabel(minutes: Int) -> String {
        "\(ModelMemoryPolicy.normalizedIdleUnloadMinutes(minutes))m"
    }

    public static func personalDictionaryTitle(count: Int) -> String {
        "Personal Dictionary (\(max(0, count)))"
    }

    /// Destructive and external actions close the popover; toggles and model rows do not.
    public static func shouldClosePopover(after action: ExternalAction) -> Bool {
        true
    }

    public static func shouldClosePopover(after action: InteractiveAction) -> Bool {
        false
    }
}
