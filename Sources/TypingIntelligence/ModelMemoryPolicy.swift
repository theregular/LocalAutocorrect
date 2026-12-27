/// Decides whether a loaded polish model stays in memory or uses a sliding idle timer.
public enum ModelMemoryPolicy {
    public static let allowedIdleUnloadMinutes = [5, 10, 15]
    public static let defaultKeepModelLoaded = true
    public static let defaultIdleUnloadMinutes = 5

    /// Snap an arbitrary minute value onto the supported 5 / 10 / 15 choices.
    public static func normalizedIdleUnloadMinutes(_ minutes: Int) -> Int {
        allowedIdleUnloadMinutes.min { lhs, rhs in
            let leftDistance = abs(lhs - minutes)
            let rightDistance = abs(rhs - minutes)
            if leftDistance == rightDistance {
                return lhs < rhs
            }
            return leftDistance < rightDistance
        } ?? defaultIdleUnloadMinutes
    }

    /// Minutes until idle unload, or `nil` when the model should stay loaded or nothing is loaded.
    public static func idleTimerMinutes(
        keepModelLoaded: Bool,
        idleUnloadMinutes: Int,
        modelIsLoaded: Bool
    ) -> Int? {
        guard modelIsLoaded, !keepModelLoaded else { return nil }
        return normalizedIdleUnloadMinutes(idleUnloadMinutes)
    }
}
