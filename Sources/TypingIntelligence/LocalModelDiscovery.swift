import Foundation

/// Scans a directory for locally installed MLX model folders.
///
/// A valid model folder contains `config.json` and at least one `*.safetensors`
/// file. Discovery never downloads weights and never talks to the network.
public enum LocalModelDiscovery {
    /// Default cache used by mlx-community / LM Studio style installs.
    public static var defaultModelsDirectory: URL {
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        return home
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Caches", isDirectory: true)
            .appendingPathComponent("models", isDirectory: true)
            .appendingPathComponent("mlx-community", isDirectory: true)
    }

    /// Return every valid model under `directory`, sorted by `displayName`.
    ///
    /// Immediate children are preferred. Nested folders are scanned up to three
    /// levels so Hugging Face snapshot layouts still appear.
    public static func scan(
        directory: URL = defaultModelsDirectory,
        fileManager: FileManager = .default
    ) -> [LocalModel] {
        var models: [LocalModel] = []
        var seen = Set<String>()
        collectModels(
            under: directory,
            depth: 0,
            fileManager: fileManager,
            models: &models,
            seen: &seen
        )
        return models.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    /// Pick the saved model when it is still on disk; otherwise the first scanned model.
    public static func resolveSelection(
        selectedModelID: String?,
        models: [LocalModel]
    ) -> LocalModel? {
        if let selectedModelID, !selectedModelID.isEmpty,
           let match = models.first(where: { $0.id == selectedModelID })
        {
            return match
        }
        return models.first
    }

    /// `true` when `directory` looks like a complete MLX checkpoint.
    public static func isValidModelDirectory(
        _ directory: URL,
        fileManager: FileManager = .default
    ) -> Bool {
        model(at: directory, fileManager: fileManager) != nil
    }

    private static let maxScanDepth = 3

    private static func collectModels(
        under directory: URL,
        depth: Int,
        fileManager: FileManager,
        models: inout [LocalModel],
        seen: inout Set<String>
    ) {
        guard depth < maxScanDepth else { return }
        for child in childDirectories(of: directory, fileManager: fileManager) {
            if let model = model(at: child, fileManager: fileManager) {
                if seen.insert(model.id).inserted {
                    models.append(model)
                }
                continue
            }
            collectModels(
                under: child,
                depth: depth + 1,
                fileManager: fileManager,
                models: &models,
                seen: &seen
            )
        }
    }

    private static func model(at directory: URL, fileManager: FileManager) -> LocalModel? {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue
        else {
            return nil
        }

        let configURL = directory.appendingPathComponent("config.json", isDirectory: false)
        guard fileManager.fileExists(atPath: configURL.path) else { return nil }
        guard containsSafetensors(in: directory, fileManager: fileManager) else { return nil }

        let id = directory.lastPathComponent
        return LocalModel(
            id: id,
            displayName: displayName(for: id),
            directoryURL: directory,
            sizeBytes: directorySize(directory, fileManager: fileManager)
        )
    }

    private static func containsSafetensors(in directory: URL, fileManager: FileManager) -> Bool {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return false
        }

        for case let fileURL as URL in enumerator {
            if fileURL.pathExtension.lowercased() == "safetensors" {
                return true
            }
        }
        return false
    }

    private static func childDirectories(of directory: URL, fileManager: FileManager) -> [URL] {
        guard let items = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return items.filter { url in
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
                && isDirectory.boolValue
        }
    }

    private static func directorySize(_ directory: URL, fileManager: FileManager) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            if values?.isRegularFile == true, let size = values?.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    /// Turn `Qwen3-4B-4bit` into a slightly friendlier menu title.
    static func displayName(for folderName: String) -> String {
        folderName
    }
}
