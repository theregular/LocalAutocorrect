import Foundation

/// Bundle identifiers the prototype skips by default.
///
/// Terminals and IDEs are excluded so code stays untouched. Native Apple apps
/// that already run system autocorrect are excluded so nothing double-corrects.
/// Remote desktop / VDI viewers are excluded because keystrokes go to a remote
/// machine that Accessibility cannot inspect.
public struct AppExclusionList: Equatable, Sendable {
    public var bundleIdentifiers: Set<String>
    public var executableNames: Set<String>

    public init(
        bundleIdentifiers: Set<String>,
        executableNames: Set<String> = AppExclusionList.defaultExcludedExecutableNames
    ) {
        self.bundleIdentifiers = Set(bundleIdentifiers.map { $0.lowercased() })
        self.executableNames = Set(executableNames.compactMap { AppIdentity.normalizedExecutableName($0) })
    }

    public static let defaultExcluded: Set<String> = Set([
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
    ]).union(remoteDesktopDefaultExcluded)

    /// Defaults that existed before launcher exclusions were added.
    public static let legacyDefaultExcluded: Set<String> = defaultExcluded
        .subtracting(launcherDefaultExcluded)
        .subtracting(remoteDesktopDefaultExcluded)

    public static let launcherDefaultExcluded: Set<String> = [
        "com.apple.spotlight",
        "com.raycast.macos",
        "com.runningwithcrayons.alfred",
        "com.runningwithcrayons.alfred-3",
        "at.obdev.launchbar",
    ]

    /// Remote desktop, VDI, and X11 viewers. Typing here is forwarded to another
    /// machine, so local autocorrect must never rewrite those keystrokes.
    public static let remoteDesktopDefaultExcluded: Set<String> = [
        "com.citrix.receiver.icaviewer.mac", // Citrix Viewer
        "com.citrix.receiver.nomas", // Citrix Workspace
        "com.microsoft.rdc.macos", // Windows App / Microsoft Remote Desktop
        "com.vmware.horizon", // VMware Horizon Client
        "com.omnissa.horizon.client.mac", // Omnissa Horizon Client
        "com.omnissa.horizonapp", // Omnissa Horizon Client (running-app id)
        "com.2x.client.mac", // Parallels Client
        "com.p5sys.jump.mac.viewer", // Jump Desktop
        "com.realvnc.vncviewer", // RealVNC Viewer
        "com.realvnc.rvncconnect", // RealVNC Connect Viewer
        "com.apple.screensharing", // Apple Screen Sharing
        "com.teamviewer.teamviewer", // TeamViewer
        "com.philandro.anydesk", // AnyDesk
        "com.carriez.rustdesk", // RustDesk
        "com.lemonmojo.royaltsx.app", // Royal TSX
        "org.xquartz.x11", // XQuartz 2.8+
        "org.macosforge.xquartz.x11", // XQuartz 2.7 and earlier
    ]

    /// Bare FreeRDP clients launched from a terminal have no bundle identifier.
    public static let defaultExcludedExecutableNames: Set<String> = [
        "sdl-freerdp",
        "xfreerdp",
        "sdl-freerdp3",
        "xfreerdp3",
        "wlfreerdp",
    ]

    public static let `default` = AppExclusionList(
        bundleIdentifiers: defaultExcluded,
        executableNames: defaultExcludedExecutableNames
    )

    public func contains(_ bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else { return false }
        return bundleIdentifiers.contains(bundleIdentifier.lowercased())
    }

    public func contains(executableName: String?) -> Bool {
        guard let executableName = AppIdentity.normalizedExecutableName(executableName) else {
            return false
        }
        return executableNames.contains(executableName)
    }

    public func contains(_ identity: AppIdentity) -> Bool {
        contains(identity.bundleIdentifier) || contains(executableName: identity.executableName)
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
