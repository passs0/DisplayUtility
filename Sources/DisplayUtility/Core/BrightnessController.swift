import AppKit
import CoreGraphics
import Foundation

/// Unified brightness & software-dimming controller for built-in and external displays.
@MainActor
final class BrightnessController {
    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let dsHandle: UnsafeMutableRawPointer?
    private let getBrightnessFn: GetBrightnessFn?
    private let setBrightnessFn: SetBrightnessFn?
    private let ddcController: DDCController
    private var dimOverlayWindows: [CGDirectDisplayID: NSWindow] = [:]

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

    nonisolated func getBuiltInBrightness(displayID: CGDirectDisplayID) -> Double? {
        guard let getBrightnessFn else { return nil }
        var value: Float = 0
        let status = getBrightnessFn(displayID, &value)
        return status == 0 ? Double(value) : nil
    }

    nonisolated func setBuiltInBrightness(_ value: Double, displayID: CGDirectDisplayID) {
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
            let ddcValue = Int((clamped * 100.0).rounded())
            ddcController.writeVCP(displayID: display.id, code: .brightness, value: ddcValue)
            applySoftwareDimming(factor: 1.0, displayID: display.id)
        } else {
            applySoftwareDimming(factor: clamped, displayID: display.id)
        }
    }

    func applySoftwareDimming(factor: Double, displayID: CGDirectDisplayID) {
        let clamped = max(0.05, min(1.0, factor))
        if clamped >= 0.995 {
            dimOverlayWindows[displayID]?.orderOut(nil)
            dimOverlayWindows.removeValue(forKey: displayID)
            return
        }

        guard let screen = NSScreen.screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }) else {
            return
        }

        let alpha = 1.0 - clamped
        let window: NSWindow
        if let existing = dimOverlayWindows[displayID] {
            window = existing
            window.setFrame(screen.frame, display: true)
        } else {
            window = NSWindow(
                contentRect: screen.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.isOpaque = false
            window.ignoresMouseEvents = true
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            window.hasShadow = false
            dimOverlayWindows[displayID] = window
        }

        window.backgroundColor = NSColor.black.withAlphaComponent(alpha)
        window.orderFrontRegardless()
    }
}
