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
/// The container stays loaded or follows a sliding idle timer, and also drops on model switch or demand.
actor MLXPolishEngine {
    private var container: ModelContainer?
    private var loadedModelID: String?
    private var idleUnloadTask: Task<Void, Never>?
    private var keepModelLoaded = ModelMemoryPolicy.defaultKeepModelLoaded
    private var idleUnloadMinutes = ModelMemoryPolicy.defaultIdleUnloadMinutes

    var isLoaded: Bool { container != nil }
    var currentModelID: String? { loadedModelID }

    /// Generate a raw polish rewrite. The caller sanitizes the model output.
    func polish(_ text: String, model: LocalModel, protectedTerms: [String] = []) async throws -> String {
        // A polish run is activity: hold the weights until generation finishes, then reapply the policy.
        cancelIdleUnload()
        try await ensureLoaded(model)
        defer { applyIdleTimer() }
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
        return try await session.respond(
            to: PolishPromptBuilder.prompt(for: text, protectedTerms: protectedTerms)
        )
    }

    /// Apply keep-loaded / sliding-timer settings. Starts or cancels the timer immediately when a model is loaded.
    func updateMemoryPolicy(keepModelLoaded: Bool, idleUnloadMinutes: Int) {
        self.keepModelLoaded = keepModelLoaded
        self.idleUnloadMinutes = ModelMemoryPolicy.normalizedIdleUnloadMinutes(idleUnloadMinutes)
        applyIdleTimer()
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

    private func applyIdleTimer() {
        guard let minutes = ModelMemoryPolicy.idleTimerMinutes(
            keepModelLoaded: keepModelLoaded,
            idleUnloadMinutes: idleUnloadMinutes,
            modelIsLoaded: container != nil
        ) else {
            cancelIdleUnload()
            return
        }
        scheduleIdleUnload(minutes: minutes)
    }

    private func cancelIdleUnload() {
        idleUnloadTask?.cancel()
        idleUnloadTask = nil
    }

    private func scheduleIdleUnload(minutes: Int) {
        cancelIdleUnload()
        let nanoseconds = UInt64(minutes) * 60 * 1_000_000_000
        idleUnloadTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            await self?.unload()
        }
    }
}
