import Foundation

/// An installed MLX model folder discovered on disk.
public struct LocalModel: Equatable, Sendable, Hashable {
    /// Folder name, used as the stable selection identifier.
    public var id: String
    /// Human-readable name shown in the menu-bar Model switcher.
    public var displayName: String
    /// Absolute directory that contains `config.json` and the weight files.
    public var directoryURL: URL
    /// Combined size of files in `directoryURL`, in bytes.
    public var sizeBytes: Int64

    public init(id: String, displayName: String, directoryURL: URL, sizeBytes: Int64) {
        self.id = id
        self.displayName = displayName
        self.directoryURL = directoryURL
        self.sizeBytes = sizeBytes
    }
}
