import CoreGraphics

/// Magic value stamped onto every event this process injects.
///
/// The event tap ignores events that carry this marker so synthetic backspaces
/// and replacement characters cannot re-enter the typing engine.
enum SyntheticEventMarker {
    /// ASCII "LACR" — Local AutoCorrect.
    static let value: Int64 = 0x4C41_4352

    static func stamp(_ event: CGEvent, source: CGEventSource?) {
        event.setIntegerValueField(.eventSourceUserData, value: value)
        source?.userData = value
    }

    static func isSynthetic(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == value
    }
}
