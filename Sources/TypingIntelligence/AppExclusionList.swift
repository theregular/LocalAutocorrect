import Foundation

/// Bundle identifiers the prototype skips by default.
///
/// Terminals and IDEs are excluded so code stays untouched. Native Apple apps
/// that already run system autocorrect are excluded so nothing double-corrects.
public struct AppExclusionList: Equatable, Sendable {
    public var bundleIdentifiers: Set<String>

    public init(bundleIdentifiers: Set<String>) {
        self.bundleIdentifiers = Set(bundleIdentifiers.map { $0.lowercased() })
    }

    public static let defaultExcluded: Set<String> = [
        // Terminals
        "net.kovidgoyal.kitty",
        "com.apple.terminal",
        "com.googlecode.iterm2",
        "org.alacritty",
        "com.github.wez.wezterm",
        "dev.warp.warp-stable",
        // IDEs / editors
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.microsoft.vscode",
        "com.microsoft.vscodeinsiders",
        "com.apple.dt.xcode",
        // Native Apple apps with built-in autocorrect
        "com.apple.notes",
        "com.apple.mail",
        "com.apple.mobilesms",
        "com.apple.textedit",
        "com.apple.safari",
        // Launchers and non-activating search panels
        "com.apple.spotlight",
        "com.raycast.macos",
        "com.runningwithcrayons.alfred",
        "com.runningwithcrayons.alfred-3",
        "at.obdev.launchbar",
    ]

    /// Defaults that existed before launcher exclusions were added.
    public static let legacyDefaultExcluded: Set<String> = defaultExcluded.subtracting(launcherDefaultExcluded)

    public static let launcherDefaultExcluded: Set<String> = [
        "com.apple.spotlight",
        "com.raycast.macos",
        "com.runningwithcrayons.alfred",
        "com.runningwithcrayons.alfred-3",
        "at.obdev.launchbar",
    ]

    public static let `default` = AppExclusionList(bundleIdentifiers: defaultExcluded)

    public func contains(_ bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else { return false }
        return bundleIdentifiers.contains(bundleIdentifier.lowercased())
    }

    public mutating func exclude(_ bundleIdentifier: String) {
        bundleIdentifiers.insert(bundleIdentifier.lowercased())
    }

    public mutating func include(_ bundleIdentifier: String) {
        bundleIdentifiers.remove(bundleIdentifier.lowercased())
    }

    public mutating func toggle(_ bundleIdentifier: String) {
        if contains(bundleIdentifier) {
            include(bundleIdentifier)
        } else {
            exclude(bundleIdentifier)
        }
    }
}

/// JSON payload stored on disk so the exclusion list is easy to audit and edit.
public struct AppExclusionConfig: Codable, Equatable, Sendable {
    public var excludedBundleIdentifiers: [String]

    public init(excludedBundleIdentifiers: [String]) {
        self.excludedBundleIdentifiers = excludedBundleIdentifiers
    }

    public static let `default` = AppExclusionConfig(
        excludedBundleIdentifiers: AppExclusionList.defaultExcluded.sorted()
    )

    public func makeList() -> AppExclusionList {
        AppExclusionList(bundleIdentifiers: Set(excludedBundleIdentifiers))
    }
}
