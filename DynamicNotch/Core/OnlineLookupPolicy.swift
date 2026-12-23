import Foundation

/// Preference for DynamicNotch's own optional internet lookups.
/// Fixed for the process lifetime so changing the preference cannot race
/// active requests. This does not restrict other apps or browser links.
nonisolated struct OnlineLookupPolicy: Sendable {
    static let preferenceKey = "disableOptionalOnlineLookups"
    static let current = OnlineLookupPolicy(defaults: .standard)

    let blocksOnlineLookups: Bool

    init(defaults: UserDefaults) {
        blocksOnlineLookups = defaults.bool(forKey: Self.preferenceKey)
    }

    init(blocksOnlineLookups: Bool) {
        self.blocksOnlineLookups = blocksOnlineLookups
    }
}
