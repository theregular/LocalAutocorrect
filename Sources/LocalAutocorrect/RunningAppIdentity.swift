import AppKit
import TypingIntelligence

extension NSRunningApplication {
    /// Executable name used when `bundleIdentifier` is nil, such as FreeRDP.
    var exclusionExecutableName: String? {
        AppIdentity.resolvedExecutableName(
            pathComponent: executableURL?.lastPathComponent,
            localizedName: localizedName
        )
    }

    var exclusionIdentity: AppIdentity {
        AppIdentity(
            bundleIdentifier: bundleIdentifier,
            executableName: exclusionExecutableName
        )
    }
}
