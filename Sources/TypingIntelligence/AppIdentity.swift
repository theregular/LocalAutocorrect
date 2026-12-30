import Foundation

/// Frontmost or focused process identity used for exclusion checks.
///
/// Bundled apps are matched by `bundleIdentifier`. Bare executables such as
/// FreeRDP (`sdl-freerdp`) have a nil bundle id, so they are matched by
/// `executableName` instead.
public struct AppIdentity: Equatable, Sendable {
    public var bundleIdentifier: String?
    public var executableName: String?

    public init(bundleIdentifier: String?, executableName: String? = nil) {
        self.bundleIdentifier = bundleIdentifier
        self.executableName = executableName
    }

    /// Prefer the executable URL's last path component, then the localized name.
    public static func resolvedExecutableName(
        pathComponent: String?,
        localizedName: String?
    ) -> String? {
        if let normalized = normalizedExecutableName(pathComponent) {
            return normalized
        }
        return normalizedExecutableName(localizedName)
    }

    /// Lowercased last path component, or `nil` when the value is empty.
    public static func normalizedExecutableName(_ name: String?) -> String? {
        guard let name else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lastComponent = (trimmed as NSString).lastPathComponent
        let lowered = lastComponent.lowercased()
        return lowered.isEmpty ? nil : lowered
    }
}
