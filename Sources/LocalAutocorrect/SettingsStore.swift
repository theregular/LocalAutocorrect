import AppKit
import Foundation
import TypingIntelligence

/// Persists toggles in UserDefaults and user-managed lists in JSON on disk.
final class SettingsStore {
    static let shared = SettingsStore()

    private let defaults: UserDefaults
    private let fileManager: FileManager
    private var ignoreList: SessionIgnoreList?

    private enum Key {
        static let enabled = "enabled"
        static let autoCapitaliseSentences = "autoCapitaliseSentences"
        static let autoCorrectSpelling = "autoCorrectSpelling"
        static let fixDoubleCaps = "fixDoubleCaps"
    }

    private(set) var exclusions: AppExclusionList
    private(set) var ignoredWords: [String]
    private(set) var debugLogging: Bool
    var selectedModelID: String?
    var polishShortcutEnabled: Bool
    private(set) var keepModelLoaded: Bool
    private(set) var idleUnloadMinutes: Int
    private var appliedDefaultExclusions: [String]

    var isEnabled: Bool {
        get { defaults.object(forKey: Key.enabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.enabled) }
    }

    var typingSettings: TypingSettings {
        get {
            TypingSettings(
                autoCapitaliseSentences: bool(for: Key.autoCapitaliseSentences, default: true),
                autoCorrectSpelling: bool(for: Key.autoCorrectSpelling, default: true),
                fixDoubleCaps: bool(for: Key.fixDoubleCaps, default: true),
                learnOnUndo: false,
                keepModelLoaded: keepModelLoaded,
                idleUnloadMinutes: idleUnloadMinutes
            )
        }
        set {
            defaults.set(newValue.autoCapitaliseSentences, forKey: Key.autoCapitaliseSentences)
            defaults.set(newValue.autoCorrectSpelling, forKey: Key.autoCorrectSpelling)
            defaults.set(newValue.fixDoubleCaps, forKey: Key.fixDoubleCaps)
            keepModelLoaded = newValue.keepModelLoaded
            idleUnloadMinutes = ModelMemoryPolicy.normalizedIdleUnloadMinutes(newValue.idleUnloadMinutes)
            saveConfig()
        }
    }

    init(defaults: UserDefaults = .standard, fileManager: FileManager = .default) {
        self.defaults = defaults
        self.fileManager = fileManager
        let loaded = Self.loadConfig(fileManager: fileManager)
        let config = loaded.mergingNewDefaultExclusions()
        self.exclusions = config.makeExclusionList()
        self.ignoredWords = config.ignoredWords
        self.debugLogging = config.debugLogging
        self.selectedModelID = config.selectedModelID
        self.polishShortcutEnabled = config.polishShortcutEnabled
        self.keepModelLoaded = config.keepModelLoaded
        self.idleUnloadMinutes = config.idleUnloadMinutes
        self.appliedDefaultExclusions = config.appliedDefaultExclusions
        if !fileManager.fileExists(atPath: configFileURL.path) || config != loaded {
            saveConfig()
        }
    }

    func attach(ignoreList: SessionIgnoreList) {
        self.ignoreList = ignoreList
        ignoreList.replaceAll(ignoredWords)
    }

    func setExclusions(_ list: AppExclusionList) {
        exclusions = list
        saveConfig()
    }

    func toggleExclusion(for bundleIdentifier: String) {
        var list = exclusions
        list.toggle(bundleIdentifier)
        setExclusions(list)
    }

    func addIgnoredWord(_ word: String) {
        _ = addIgnoredWords(from: word)
    }

    /// Parse comma-separated input, merge into `ignoredWords`, and refresh the live engine list.
    @discardableResult
    func addIgnoredWords(from input: String) -> [String] {
        let parsed = PersonalDictionaryParser.parse(input)
        guard !parsed.isEmpty else { return [] }
        ignoredWords = PersonalDictionaryParser.merging(parsed, into: ignoredWords)
        ignoreList?.replaceAll(ignoredWords)
        saveConfig()
        return parsed
    }

    func removeIgnoredWord(_ word: String) {
        ignoredWords = PersonalDictionaryParser.removing(word, from: ignoredWords)
        ignoreList?.replaceAll(ignoredWords)
        saveConfig()
    }

    func reloadFromDisk() {
        let loaded = Self.loadConfig(fileManager: fileManager)
        let config = loaded.mergingNewDefaultExclusions()
        exclusions = config.makeExclusionList()
        ignoredWords = config.ignoredWords
        debugLogging = config.debugLogging
        selectedModelID = config.selectedModelID
        polishShortcutEnabled = config.polishShortcutEnabled
        keepModelLoaded = config.keepModelLoaded
        idleUnloadMinutes = config.idleUnloadMinutes
        appliedDefaultExclusions = config.appliedDefaultExclusions
        ignoreList?.replaceAll(ignoredWords)
        if config != loaded {
            saveConfig()
        }
    }

    func setDebugLogging(_ enabled: Bool) {
        debugLogging = enabled
        saveConfig()
    }

    func setSelectedModelID(_ id: String?) {
        selectedModelID = id
        saveConfig()
    }

    func setPolishShortcutEnabled(_ enabled: Bool) {
        polishShortcutEnabled = enabled
        saveConfig()
    }

    func setKeepModelLoaded(_ enabled: Bool) {
        keepModelLoaded = enabled
        saveConfig()
    }

    func setIdleUnloadMinutes(_ minutes: Int) {
        idleUnloadMinutes = ModelMemoryPolicy.normalizedIdleUnloadMinutes(minutes)
        saveConfig()
    }

    func openConfigFile() {
        saveConfig()
        NSWorkspace.shared.open(configFileURL)
    }

    func openDebugLog() {
        DebugLog.ensureFileExists()
        NSWorkspace.shared.open(DebugLog.fileURL)
    }

    var configFileURL: URL {
        Self.supportDirectory(fileManager: fileManager)
            .appendingPathComponent("config.json", isDirectory: false)
    }

    var exclusionsFileURL: URL { configFileURL }

    private func bool(for key: String, default defaultValue: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultValue
    }

    private func saveConfig() {
        let config = UserConfig(
            excludedBundleIdentifiers: exclusions.bundleIdentifiers.sorted(),
            ignoredWords: ignoredWords,
            appliedDefaultExclusions: appliedDefaultExclusions,
            debugLogging: debugLogging,
            selectedModelID: selectedModelID,
            polishShortcutEnabled: polishShortcutEnabled,
            keepModelLoaded: keepModelLoaded,
            idleUnloadMinutes: idleUnloadMinutes
        )
        do {
            let directory = Self.supportDirectory(fileManager: fileManager)
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: configFileURL, options: .atomic)
        } catch {
            NSLog("LocalAutocorrect: failed to save config: \(error.localizedDescription)")
        }
    }

    private static func loadConfig(fileManager: FileManager) -> UserConfig {
        let directory = supportDirectory(fileManager: fileManager)
        let configURL = directory.appendingPathComponent("config.json", isDirectory: false)
        if let data = try? Data(contentsOf: configURL),
           let config = try? JSONDecoder().decode(UserConfig.self, from: data)
        {
            return config
        }

        // Migrate the earlier exclusions-only file if present.
        let legacyURL = directory.appendingPathComponent("exclusions.json", isDirectory: false)
        if let data = try? Data(contentsOf: legacyURL),
           let legacy = try? JSONDecoder().decode(AppExclusionConfig.self, from: data)
        {
            return UserConfig(
                excludedBundleIdentifiers: legacy.excludedBundleIdentifiers,
                ignoredWords: [],
                appliedDefaultExclusions: [],
                debugLogging: false,
                selectedModelID: nil,
                polishShortcutEnabled: true,
                keepModelLoaded: ModelMemoryPolicy.defaultKeepModelLoaded,
                idleUnloadMinutes: ModelMemoryPolicy.defaultIdleUnloadMinutes
            )
        }

        return .default
    }

    static func supportDirectory(fileManager: FileManager) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("LocalAutocorrect", isDirectory: true)
    }
}
