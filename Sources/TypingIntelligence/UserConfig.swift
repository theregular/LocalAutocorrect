import Foundation

/// On-disk JSON the user can edit: excluded apps and ignored words.
public struct UserConfig: Codable, Equatable, Sendable {
    public var excludedBundleIdentifiers: [String]
    public var ignoredWords: [String]
    /// Defaults already offered to this config. Used so a user can remove a default
    /// without it being merged back on the next launch.
    public var appliedDefaultExclusions: [String]
    /// When `true`, append rewrite / undo / reset lines to the local debug log.
    public var debugLogging: Bool
    /// Folder name of the MLX model chosen in the menu. `nil` means auto-pick.
    public var selectedModelID: String?
    /// When `true`, Option+Command+V runs a one-shot local polish.
    public var polishShortcutEnabled: Bool
    /// When `true`, a loaded model stays in memory until switch, manual unload, or this flag is turned off.
    public var keepModelLoaded: Bool
    /// Sliding idle unload delay used only when `keepModelLoaded` is `false`. One of 5, 10, or 15.
    public var idleUnloadMinutes: Int

    public init(
        excludedBundleIdentifiers: [String],
        ignoredWords: [String] = [],
        appliedDefaultExclusions: [String] = AppExclusionList.defaultExcluded.sorted(),
        debugLogging: Bool = false,
        selectedModelID: String? = nil,
        polishShortcutEnabled: Bool = true,
        keepModelLoaded: Bool = ModelMemoryPolicy.defaultKeepModelLoaded,
        idleUnloadMinutes: Int = ModelMemoryPolicy.defaultIdleUnloadMinutes
    ) {
        self.excludedBundleIdentifiers = excludedBundleIdentifiers
        self.ignoredWords = ignoredWords
        self.appliedDefaultExclusions = appliedDefaultExclusions
        self.debugLogging = debugLogging
        self.selectedModelID = selectedModelID
        self.polishShortcutEnabled = polishShortcutEnabled
        self.keepModelLoaded = keepModelLoaded
        self.idleUnloadMinutes = ModelMemoryPolicy.normalizedIdleUnloadMinutes(idleUnloadMinutes)
    }

    public static let `default` = UserConfig(
        excludedBundleIdentifiers: AppExclusionList.defaultExcluded.sorted(),
        ignoredWords: [],
        appliedDefaultExclusions: AppExclusionList.defaultExcluded.sorted(),
        debugLogging: false,
        selectedModelID: nil,
        polishShortcutEnabled: true,
        keepModelLoaded: ModelMemoryPolicy.defaultKeepModelLoaded,
        idleUnloadMinutes: ModelMemoryPolicy.defaultIdleUnloadMinutes
    )

    public func makeExclusionList() -> AppExclusionList {
        AppExclusionList(
            bundleIdentifiers: Set(excludedBundleIdentifiers),
            executableNames: AppExclusionList.defaultExcludedExecutableNames
        )
    }

    /// Add newly introduced defaults unless this config has already been offered them.
    public func mergingNewDefaultExclusions(
        currentDefaults: Set<String> = AppExclusionList.defaultExcluded,
        legacyDefaults: Set<String> = AppExclusionList.legacyDefaultExcluded
    ) -> UserConfig {
        let previouslyApplied = Set(
            (appliedDefaultExclusions.isEmpty ? Array(legacyDefaults) : appliedDefaultExclusions)
                .map { $0.lowercased() }
        )
        let saved = Set(excludedBundleIdentifiers.map { $0.lowercased() })
        let newlyIntroduced = currentDefaults.subtracting(previouslyApplied)
        let merged = saved.union(newlyIntroduced)
        return UserConfig(
            excludedBundleIdentifiers: merged.sorted(),
            ignoredWords: ignoredWords,
            appliedDefaultExclusions: previouslyApplied.union(currentDefaults).sorted(),
            debugLogging: debugLogging,
            selectedModelID: selectedModelID,
            polishShortcutEnabled: polishShortcutEnabled,
            keepModelLoaded: keepModelLoaded,
            idleUnloadMinutes: idleUnloadMinutes
        )
    }

    private enum CodingKeys: String, CodingKey {
        case excludedBundleIdentifiers
        case ignoredWords
        case appliedDefaultExclusions
        case debugLogging
        case selectedModelID
        case polishShortcutEnabled
        case keepModelLoaded
        case idleUnloadMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        excludedBundleIdentifiers = try container.decode([String].self, forKey: .excludedBundleIdentifiers)
        ignoredWords = try container.decodeIfPresent([String].self, forKey: .ignoredWords) ?? []
        appliedDefaultExclusions = try container.decodeIfPresent([String].self, forKey: .appliedDefaultExclusions) ?? []
        debugLogging = try container.decodeIfPresent(Bool.self, forKey: .debugLogging) ?? false
        selectedModelID = try container.decodeIfPresent(String.self, forKey: .selectedModelID)
        polishShortcutEnabled = try container.decodeIfPresent(Bool.self, forKey: .polishShortcutEnabled) ?? true
        keepModelLoaded = try container.decodeIfPresent(Bool.self, forKey: .keepModelLoaded)
            ?? ModelMemoryPolicy.defaultKeepModelLoaded
        let decodedMinutes = try container.decodeIfPresent(Int.self, forKey: .idleUnloadMinutes)
            ?? ModelMemoryPolicy.defaultIdleUnloadMinutes
        idleUnloadMinutes = ModelMemoryPolicy.normalizedIdleUnloadMinutes(decodedMinutes)
    }
}
