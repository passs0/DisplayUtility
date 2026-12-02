import Foundation
import IOKit.pwr_mgt
import Observation

/// Prevents user-idle display sleep using native IOKit power management assertions.
@MainActor
@Observable
final class KeepAwakeService {
    var isEnabled: Bool = false {
        didSet {
            if isEnabled {
                acquireAssertion()
            } else {
                releaseAssertion()
            }
        }
    }

    @ObservationIgnored nonisolated(unsafe) private var assertionID: IOPMAssertionID = 0
    @ObservationIgnored nonisolated(unsafe) private var hasAssertion = false

    deinit {
        if hasAssertion {
            IOPMAssertionRelease(assertionID)
        }
    }

    private func acquireAssertion() {
        guard !hasAssertion else { return }
        var id: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Display Utility keeping display awake" as CFString,
            &id
        )
        if status == kIOReturnSuccess {
            assertionID = id
            hasAssertion = true
        } else {
            isEnabled = false
        }
    }

    private func releaseAssertion() {
        guard hasAssertion else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        hasAssertion = false
    }
}
