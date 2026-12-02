import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    var settings = AppSettings()
    let displayManager = DisplayManager()
    let ambientLightService = AmbientLightService()
    let appearanceService = AppearanceService()
    let virtualDisplayService = VirtualDisplayService()
    var streamManager = StreamManager()
    var edrOverlayService = EDROverlayService()

    private var pollingTask: Task<Void, Never>?

    init() {
        restartPollingLoop()
    }

    func restartPollingLoop() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.tickAmbientServices()
                let interval = max(0.5, self.settings.ambientPollingInterval)
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    func tickAmbientServices() {
        guard let lux = ambientLightService.sampleLux() else { return }

        if settings.ambientDimmingEnabled {
            let target = ambientLightService.targetBrightness(
                forLux: lux,
                minLux: settings.ambientMinLux,
                maxLux: settings.ambientMaxLux,
                minBrightness: settings.ambientMinBrightness,
                maxBrightness: settings.ambientMaxBrightness
            )

            for display in displayManager.displays where !display.isBuiltIn {
                if settings.excludedExternalDisplayIDs.contains(display.id) {
                    continue
                }
                if abs(display.brightness - target) > 0.015 {
                    displayManager.setBrightness(target, for: display.id)
                }
            }
        }

        if settings.autoAppearanceEnabled {
            appearanceService.evaluate(
                lux: lux,
                thresholdLux: settings.appearanceDarkThresholdLux,
                hysteresisLux: settings.appearanceHysteresisLux,
                debounceSeconds: settings.appearanceDebounceSeconds
            )
        }
    }
}
