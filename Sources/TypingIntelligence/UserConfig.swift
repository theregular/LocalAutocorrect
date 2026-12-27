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

    public init(
        excludedBundleIdentifiers: [String],
        ignoredWords: [String] = [],
        appliedDefaultExclusions: [String] = AppExclusionList.defaultExcluded.sorted(),
        debugLogging: Bool = false,
        selectedModelID: String? = nil,
        polishShortcutEnabled: Bool = true
    ) {
        self.excludedBundleIdentifiers = excludedBundleIdentifiers
        self.ignoredWords = ignoredWords
        self.appliedDefaultExclusions = appliedDefaultExclusions
        self.debugLogging = debugLogging
        self.selectedModelID = selectedModelID
        self.polishShortcutEnabled = polishShortcutEnabled
    }

    public static let `default` = UserConfig(
        excludedBundleIdentifiers: AppExclusionList.defaultExcluded.sorted(),
        ignoredWords: [],
        appliedDefaultExclusions: AppExclusionList.defaultExcluded.sorted(),
        debugLogging: false,
        selectedModelID: nil,
        polishShortcutEnabled: true
    )

    public func makeExclusionList() -> AppExclusionList {
        AppExclusionList(bundleIdentifiers: Set(excludedBundleIdentifiers))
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
            polishShortcutEnabled: polishShortcutEnabled
        )
    }

    private enum CodingKeys: String, CodingKey {
        case excludedBundleIdentifiers
        case ignoredWords
        case appliedDefaultExclusions
        case debugLogging
        case selectedModelID
        case polishShortcutEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        excludedBundleIdentifiers = try container.decode([String].self, forKey: .excludedBundleIdentifiers)
        ignoredWords = try container.decodeIfPresent([String].self, forKey: .ignoredWords) ?? []
        appliedDefaultExclusions = try container.decodeIfPresent([String].self, forKey: .appliedDefaultExclusions) ?? []
        debugLogging = try container.decodeIfPresent(Bool.self, forKey: .debugLogging) ?? false
        selectedModelID = try container.decodeIfPresent(String.self, forKey: .selectedModelID)
        polishShortcutEnabled = try container.decodeIfPresent(Bool.self, forKey: .polishShortcutEnabled) ?? true
    }
}
