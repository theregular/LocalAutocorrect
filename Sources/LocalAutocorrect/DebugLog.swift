import Foundation

/// Best-effort local debug log. Failures are ignored and never reach the event tap.
enum DebugLog {
    static let maxBytes = 512 * 1024
    private static let queue = DispatchQueue(label: "localautocorrect.debuglog")

    static var fileURL: URL {
        let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library", isDirectory: true)
        return logs
            .appendingPathComponent("Logs", isDirectory: true)
            .appendingPathComponent("LocalAutocorrect.log", isDirectory: false)
    }

    static func append(_ message: String) {
        queue.async {
            write(message)
        }
    }

    static func ensureFileExists() {
        queue.sync {
            write(nil)
        }
    }

    private static func write(_ message: String?) {
        let fileManager = FileManager.default
        let url = fileURL
        do {
            try fileManager.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !fileManager.fileExists(atPath: url.path) {
                fileManager.createFile(atPath: url.path, contents: nil)
            }
            if let message {
                let stamp = ISO8601DateFormatter().string(from: Date())
                let line = "\(stamp) \(message)\n"
                if let handle = try? FileHandle(forWritingTo: url) {
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    if let data = line.data(using: .utf8) {
                        try handle.write(contentsOf: data)
                    }
                }
            }
            trimIfNeeded(url: url, fileManager: fileManager)
        } catch {
            // Logging must never interrupt typing.
        }
    }

    private static func trimIfNeeded(url: URL, fileManager: FileManager) {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber,
              size.intValue > maxBytes,
              let data = try? Data(contentsOf: url)
        else {
            return
        }

        let keep = maxBytes / 2
        var slice = data.suffix(keep)
        if let newline = slice.firstIndex(of: UInt8(ascii: "\n")) {
            slice = slice[slice.index(after: newline)...]
        }
        try? Data(slice).write(to: url, options: .atomic)
    }
}
