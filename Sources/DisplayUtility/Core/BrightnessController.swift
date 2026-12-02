import CoreGraphics
import Foundation

/// Unified brightness & gamma-dimming controller for built-in and external displays.
final class BrightnessController: @unchecked Sendable {
    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let dsHandle: UnsafeMutableRawPointer?
    private let getBrightnessFn: GetBrightnessFn?
    private let setBrightnessFn: SetBrightnessFn?
    private let ddcController: DDCController

    init(ddcController: DDCController) {
        self.ddcController = ddcController
        let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
        self.dsHandle = handle
        if let handle {
            self.getBrightnessFn = unsafeBitCast(dlsym(handle, "DisplayServicesGetBrightness"), to: GetBrightnessFn?.self)
            self.setBrightnessFn = unsafeBitCast(dlsym(handle, "DisplayServicesSetBrightness"), to: SetBrightnessFn?.self)
        } else {
            self.getBrightnessFn = nil
            self.setBrightnessFn = nil
        }
    }

    func getBuiltInBrightness(displayID: CGDirectDisplayID) -> Double? {
        guard let getBrightnessFn else { return nil }
        var value: Float = 0
        let status = getBrightnessFn(displayID, &value)
        return status == 0 ? Double(value) : nil
    }

    func setBuiltInBrightness(_ value: Double, displayID: CGDirectDisplayID) {
        guard let setBrightnessFn else { return }
        let clamped = Float(max(0.0, min(1.0, value)))
        _ = setBrightnessFn(displayID, clamped)
    }

    func setBrightness(_ value: Double, for display: DisplayInfo) {
        let clamped = max(0.0, min(1.0, value))

        if display.isBuiltIn {
            setBuiltInBrightness(clamped, displayID: display.id)
            return
        }

        if display.supportsDDC && !display.usesSoftwareDimming {
            // Use DDC for 0.05...1.0, and supplement with gamma dimming only below 0.05.
            let ddcValue = Int((clamped * 100.0).rounded())
            ddcController.writeVCP(displayID: display.id, code: .brightness, value: ddcValue)
            applyGammaDimming(factor: 1.0, displayID: display.id)
        } else {
            applyGammaDimming(factor: clamped, displayID: display.id)
        }
    }

    func applyGammaDimming(factor: Double, displayID: CGDirectDisplayID) {
        let clamped = Float(max(0.05, min(1.0, factor)))
        if clamped >= 0.995 {
            CGDisplayRestoreColorSyncSettings()
            return
        }

        let tableSize = 256
        var red = [CGGammaValue](repeating: 0, count: tableSize)
        var green = [CGGammaValue](repeating: 0, count: tableSize)
        var blue = [CGGammaValue](repeating: 0, count: tableSize)

        for i in 0..<tableSize {
            let linear = Float(i) / Float(tableSize - 1)
            let scaled = linear * clamped
            red[i] = scaled
            green[i] = scaled
            blue[i] = scaled
        }

        CGSetDisplayTransferByTable(displayID, UInt32(tableSize), &red, &green, &blue)
    }
}
