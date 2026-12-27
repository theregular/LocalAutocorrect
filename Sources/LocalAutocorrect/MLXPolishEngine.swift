import Foundation
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers
import TypingIntelligence

enum PolishEngineError: LocalizedError {
    case notALocalDirectory
    case loadFailed(String)

    var errorDescription: String? {
        switch self {
        case .notALocalDirectory:
            return "The selected model is not a local directory."
        case .loadFailed(let message):
            return message
        }
    }
}

/// Loads one local MLX checkpoint and runs a single polish generation.
///
/// Weights are read only from disk via `ModelConfiguration(directory:)`.
/// The container is dropped after five idle minutes, on model switch, or on demand.
actor MLXPolishEngine {
    static let idleUnloadNanoseconds: UInt64 = 5 * 60 * 1_000_000_000

    private var container: ModelContainer?
    private var loadedModelID: String?
    private var idleUnloadTask: Task<Void, Never>?

    var isLoaded: Bool { container != nil }
    var currentModelID: String? { loadedModelID }

    /// Generate a raw polish rewrite. The caller sanitizes the model output.
    func polish(_ text: String, model: LocalModel) async throws -> String {
        try await ensureLoaded(model)
        scheduleIdleUnload()
        guard let container else {
            throw PolishEngineError.loadFailed("Model container is unavailable.")
        }

        let maxTokens = max(64, min(2_048, text.count + 64))
        // One user turn only: Gemma 2 and similar templates reject a system role.
        let session = ChatSession(
            container,
            generateParameters: GenerateParameters(maxTokens: maxTokens, temperature: 0),
            additionalContext: ["enable_thinking": false]
        )
        let raw = try await session.respond(to: PolishPromptBuilder.prompt(for: text))
        scheduleIdleUnload()
        return raw
    }

    /// Drop the loaded container and return cached GPU buffers to the system.
    func unload() {
        idleUnloadTask?.cancel()
        idleUnloadTask = nil
        container = nil
        loadedModelID = nil
        Memory.clearCache()
    }

    private func ensureLoaded(_ model: LocalModel) async throws {
        if loadedModelID == model.id, container != nil {
            return
        }

        unload()

        // Local-only load: never pass a hub id or downloader.
        let configuration = ModelConfiguration(directory: model.directoryURL)
        guard case .directory(let directory) = configuration.id else {
            throw PolishEngineError.notALocalDirectory
        }

        do {
            container = try await LLMModelFactory.shared.loadContainer(
                from: directory,
                using: #huggingFaceTokenizerLoader()
            )
            loadedModelID = model.id
        } catch {
            unload()
            throw PolishEngineError.loadFailed(error.localizedDescription)
        }
    }

    private func scheduleIdleUnload() {
        idleUnloadTask?.cancel()
        idleUnloadTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.idleUnloadNanoseconds)
            guard !Task.isCancelled else { return }
            await self?.unload()
        }
    }
}
