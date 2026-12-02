import Foundation
import Observation

@MainActor
@Observable
final class AppSettings {
    private enum Keys {
        static let ambientDimmingEnabled = "ambientDimmingEnabled"
        static let ambientMinBrightness = "ambientMinBrightness"
        static let ambientMaxBrightness = "ambientMaxBrightness"
        static let ambientMinLux = "ambientMinLux"
        static let ambientMaxLux = "ambientMaxLux"
        static let ambientPollingInterval = "ambientPollingInterval"
        static let autoAppearanceEnabled = "autoAppearanceEnabled"
        static let appearanceDarkThresholdLux = "appearanceDarkThresholdLux"
        static let appearanceHysteresisLux = "appearanceHysteresisLux"
        static let appearanceDebounceSeconds = "appearanceDebounceSeconds"
        static let excludedExternalDisplayIDs = "excludedExternalDisplayIDs"
    }

    private let defaults = UserDefaults.standard

    var ambientDimmingEnabled: Bool {
        didSet { defaults.set(ambientDimmingEnabled, forKey: Keys.ambientDimmingEnabled) }
    }

    var ambientMinBrightness: Double {
        didSet { defaults.set(ambientMinBrightness, forKey: Keys.ambientMinBrightness) }
    }

    var ambientMaxBrightness: Double {
        didSet { defaults.set(ambientMaxBrightness, forKey: Keys.ambientMaxBrightness) }
    }

    var ambientMinLux: Double {
        didSet { defaults.set(ambientMinLux, forKey: Keys.ambientMinLux) }
    }

    var ambientMaxLux: Double {
        didSet { defaults.set(ambientMaxLux, forKey: Keys.ambientMaxLux) }
    }

    var ambientPollingInterval: Double {
        didSet { defaults.set(ambientPollingInterval, forKey: Keys.ambientPollingInterval) }
    }

    var autoAppearanceEnabled: Bool {
        didSet { defaults.set(autoAppearanceEnabled, forKey: Keys.autoAppearanceEnabled) }
    }

    var appearanceDarkThresholdLux: Double {
        didSet { defaults.set(appearanceDarkThresholdLux, forKey: Keys.appearanceDarkThresholdLux) }
    }

    var appearanceHysteresisLux: Double {
        didSet { defaults.set(appearanceHysteresisLux, forKey: Keys.appearanceHysteresisLux) }
    }

    var appearanceDebounceSeconds: Double {
        didSet { defaults.set(appearanceDebounceSeconds, forKey: Keys.appearanceDebounceSeconds) }
    }

    var excludedExternalDisplayIDs: Set<UInt32> {
        didSet { defaults.set(Array(excludedExternalDisplayIDs).map(Int.init), forKey: Keys.excludedExternalDisplayIDs) }
    }

    init() {
        defaults.register(defaults: [
            Keys.ambientDimmingEnabled: false,
            Keys.ambientMinBrightness: 0.15,
            Keys.ambientMaxBrightness: 1.0,
            Keys.ambientMinLux: 5.0,
            Keys.ambientMaxLux: 350.0,
            Keys.ambientPollingInterval: 2.0,
            Keys.autoAppearanceEnabled: false,
            Keys.appearanceDarkThresholdLux: 35.0,
            Keys.appearanceHysteresisLux: 15.0,
            Keys.appearanceDebounceSeconds: 4.0
        ])

        self.ambientDimmingEnabled = defaults.bool(forKey: Keys.ambientDimmingEnabled)
        self.ambientMinBrightness = defaults.double(forKey: Keys.ambientMinBrightness)
        self.ambientMaxBrightness = defaults.double(forKey: Keys.ambientMaxBrightness)
        self.ambientMinLux = defaults.double(forKey: Keys.ambientMinLux)
        self.ambientMaxLux = defaults.double(forKey: Keys.ambientMaxLux)
        self.ambientPollingInterval = defaults.double(forKey: Keys.ambientPollingInterval)
        self.autoAppearanceEnabled = defaults.bool(forKey: Keys.autoAppearanceEnabled)
        self.appearanceDarkThresholdLux = defaults.double(forKey: Keys.appearanceDarkThresholdLux)
        self.appearanceHysteresisLux = defaults.double(forKey: Keys.appearanceHysteresisLux)
        self.appearanceDebounceSeconds = defaults.double(forKey: Keys.appearanceDebounceSeconds)

        let savedIDs = defaults.array(forKey: Keys.excludedExternalDisplayIDs) as? [Int] ?? []
        self.excludedExternalDisplayIDs = Set(savedIDs.map(UInt32.init))
    }
}
