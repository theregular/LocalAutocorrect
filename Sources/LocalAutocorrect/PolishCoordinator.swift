import AppKit
import Foundation
import TypingIntelligence

/// Owns one-shot polish: model selection, overlapping-run protection, and status text.
@MainActor
final class PolishCoordinator {
    private let settingsStore: SettingsStore
    private let engine = MLXPolishEngine()
    private var isRunning = false
    private var statusResetWork: DispatchWorkItem?

    var onStatusChange: ((String?) -> Void)?
    var onModelStateChange: (() -> Void)?

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
    }

    var isModelLoaded: Bool {
        get async { await engine.isLoaded }
    }

    func discoveredModels() -> [LocalModel] {
        LocalModelDiscovery.scan()
    }

    func activeModel() -> LocalModel? {
        LocalModelDiscovery.resolveSelection(
            selectedModelID: settingsStore.selectedModelID,
            models: discoveredModels()
        )
    }

    func selectModel(_ model: LocalModel) {
        settingsStore.setSelectedModelID(model.id)
        Task {
            await engine.unload()
            onModelStateChange?()
        }
    }

    /// Re-read keep-loaded and idle-minute settings and start, restart, or cancel the idle timer.
    func applyMemoryPolicy() {
        let keepLoaded = settingsStore.keepModelLoaded
        let minutes = settingsStore.idleUnloadMinutes
        Task {
            await engine.updateMemoryPolicy(keepModelLoaded: keepLoaded, idleUnloadMinutes: minutes)
        }
    }

    func setKeepModelLoaded(_ enabled: Bool) {
        settingsStore.setKeepModelLoaded(enabled)
        applyMemoryPolicy()
    }

    func setIdleUnloadMinutes(_ minutes: Int) {
        settingsStore.setIdleUnloadMinutes(minutes)
        applyMemoryPolicy()
    }

    func unloadLoadedModel() {
        Task {
            await engine.unload()
            onModelStateChange?()
            showStatus("Model unloaded", restoreAfter: 1.5)
        }
    }

    /// Run Option+Command+V polish. Never mutates text when no model is installed.
    func requestPolish() {
        guard settingsStore.polishShortcutEnabled else { return }
        guard !isRunning else { return }

        isRunning = true
        showStatus("Polishing…")

        Task { [weak self] in
            await self?.runPolish()
        }
    }

    private func runPolish() async {
        defer {
            isRunning = false
            onModelStateChange?()
        }

        let models = discoveredModels()
        guard let model = LocalModelDiscovery.resolveSelection(
            selectedModelID: settingsStore.selectedModelID,
            models: models
        ) else {
            log("polish skipped: no models available")
            showStatus("No models available", restoreAfter: 2.0)
            return
        }

        if settingsStore.selectedModelID != model.id {
            settingsStore.setSelectedModelID(model.id)
        }

        let pasteboardSnapshot = PasteboardStore.snapshot()
        defer { PasteboardStore.restore(pasteboardSnapshot) }

        guard let target = await PolishTextAccess.readTarget() else {
            log("polish skipped: could not read focused text")
            showStatus("Nothing to polish", restoreAfter: 1.5)
            return
        }

        do {
            await engine.updateMemoryPolicy(
                keepModelLoaded: settingsStore.keepModelLoaded,
                idleUnloadMinutes: settingsStore.idleUnloadMinutes
            )
            let raw = try await engine.polish(
                target.text,
                model: model,
                protectedTerms: settingsStore.ignoredWords
            )
            onModelStateChange?()
            guard let polished = PolishOutputSanitizer.sanitize(original: target.text, output: raw) else {
                log(
                    "polish skipped: sanitizer rejected model output (input \(target.text.count) chars, output \(raw.count) chars)"
                )
                showStatus("Polish skipped", restoreAfter: 1.5)
                return
            }
            if polished == target.text {
                showStatus(nil)
                return
            }
            _ = await PolishTextAccess.replace(polished, target: target)
            showStatus(nil)
        } catch {
            log("polish failed: \(error.localizedDescription)")
            showStatus("Polish failed", restoreAfter: 2.0)
        }
    }

    private func showStatus(_ text: String?, restoreAfter: TimeInterval? = nil) {
        statusResetWork?.cancel()
        onStatusChange?(text)
        guard let restoreAfter else { return }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.onStatusChange?(nil)
            }
        }
        statusResetWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + restoreAfter, execute: work)
    }

    private func log(_ message: String) {
        NSLog("LocalAutocorrect: \(message)")
        if settingsStore.debugLogging {
            DebugLog.append(message)
        }
    }
}
