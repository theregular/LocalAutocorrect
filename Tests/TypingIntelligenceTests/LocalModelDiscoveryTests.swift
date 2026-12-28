import XCTest
@testable import TypingIntelligence

final class LocalModelDiscoveryTests: XCTestCase {
    private var tempRoot: URL!

    override func setUpWithError() throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("LocalModelDiscoveryTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempRoot {
            try? FileManager.default.removeItem(at: tempRoot)
        }
    }

    func testEmptyDirectoryReturnsNoModels() throws {
        XCTAssertEqual(LocalModelDiscovery.scan(directory: tempRoot), [])
        XCTAssertNil(LocalModelDiscovery.resolveSelection(selectedModelID: nil, models: []))
    }

    func testMissingDirectoryReturnsNoModels() {
        let missing = tempRoot.appendingPathComponent("does-not-exist", isDirectory: true)
        XCTAssertEqual(LocalModelDiscovery.scan(directory: missing), [])
    }

    func testDirectoryWithoutSafetensorsIsIgnored() throws {
        let folder = try makeFolder("Qwen3-4B-4bit")
        try write("{}", to: folder.appendingPathComponent("config.json"))
        XCTAssertEqual(LocalModelDiscovery.scan(directory: tempRoot), [])
    }

    func testDirectoryWithoutConfigJSONIsIgnored() throws {
        let folder = try makeFolder("gemma-3-1b")
        try write("weights", to: folder.appendingPathComponent("model.safetensors"))
        XCTAssertEqual(LocalModelDiscovery.scan(directory: tempRoot), [])
    }

    func testValidQwenAndGemmaDirectoriesAreReturnedSorted() throws {
        let qwen = try makeValidModel("Qwen3-4B-4bit", weights: "qwen-weights")
        let gemma = try makeValidModel("gemma-3-1b-it-4bit", weights: "gemma-weights-longer")
        _ = try makeFolder("incomplete")

        let models = LocalModelDiscovery.scan(directory: tempRoot)
        XCTAssertEqual(models.map(\.id), ["gemma-3-1b-it-4bit", "Qwen3-4B-4bit"])
        XCTAssertEqual(models[0].directoryURL.standardizedFileURL, gemma.standardizedFileURL)
        XCTAssertEqual(models[1].directoryURL.standardizedFileURL, qwen.standardizedFileURL)
        XCTAssertGreaterThan(models[0].sizeBytes, 0)
        XCTAssertGreaterThan(models[1].sizeBytes, 0)
        XCTAssertEqual(models[0].displayName, "gemma-3-1b-it-4bit")
        XCTAssertEqual(models[1].displayName, "Qwen3-4B-4bit")
    }

    func testNestedSnapshotDirectoryIsDiscovered() throws {
        let repo = try makeFolder("Qwen3-4B-4bit")
        let snapshot = repo.appendingPathComponent("snapshots", isDirectory: true)
            .appendingPathComponent("abc123", isDirectory: true)
        try FileManager.default.createDirectory(at: snapshot, withIntermediateDirectories: true)
        try write("{}", to: snapshot.appendingPathComponent("config.json"))
        try write("weights", to: snapshot.appendingPathComponent("model.safetensors"))

        let models = LocalModelDiscovery.scan(directory: tempRoot)
        XCTAssertEqual(models.map(\.id), ["abc123"])
    }

    func testSelectionFallsBackWhenSavedIDIsMissing() throws {
        _ = try makeValidModel("Qwen3-4B-4bit", weights: "aaaa")
        _ = try makeValidModel("gemma-3-1b-it-4bit", weights: "bbbb")
        let models = LocalModelDiscovery.scan(directory: tempRoot)

        XCTAssertEqual(
            LocalModelDiscovery.resolveSelection(selectedModelID: nil, models: models)?.id,
            "gemma-3-1b-it-4bit"
        )
        XCTAssertEqual(
            LocalModelDiscovery.resolveSelection(selectedModelID: "missing-model", models: models)?.id,
            "gemma-3-1b-it-4bit"
        )
        XCTAssertEqual(
            LocalModelDiscovery.resolveSelection(selectedModelID: "Qwen3-4B-4bit", models: models)?.id,
            "Qwen3-4B-4bit"
        )
    }

    private func makeFolder(_ name: String) throws -> URL {
        let url = tempRoot.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeValidModel(_ name: String, weights: String) throws -> URL {
        let folder = try makeFolder(name)
        try write("{\"model_type\":\"\(name)\"}", to: folder.appendingPathComponent("config.json"))
        try write(weights, to: folder.appendingPathComponent("model.safetensors"))
        return folder
    }

    private func write(_ contents: String, to url: URL) throws {
        try contents.data(using: .utf8)!.write(to: url)
    }
}
