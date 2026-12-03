import Foundation
import IOKit
import Observation

/// Reads the Mac's built-in Ambient Light Sensor (ALS) via IOHIDEventSystemClient
/// and maps perceived environmental lux to external monitor brightness.
@MainActor
@Observable
final class AmbientLightService {
    private(set) var sensorAvailable: Bool = false
    private(set) var currentLux: Double?
    private(set) var smoothedLux: Double = 0.0

    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> UnsafeMutableRawPointer?
    private typealias SetMatchingFn = @convention(c) (UnsafeMutableRawPointer, CFDictionary?) -> Void
    private typealias CopyServicesFn = @convention(c) (UnsafeMutableRawPointer) -> CFArray?
    private typealias CopyEventFn = @convention(c) (UnsafeMutableRawPointer, Int64, Int32, Int64) -> UnsafeMutableRawPointer?
    private typealias GetFloatValueFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Double

    private let ioKitHandle: UnsafeMutableRawPointer?
    @ObservationIgnored nonisolated(unsafe) private var hidClient: UnsafeMutableRawPointer?
    private var copyServicesFn: CopyServicesFn?
    private var copyEventFn: CopyEventFn?
    private var getFloatFn: GetFloatValueFn?

    private var hasInitializedEMA = false

    init() {
        let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW)
        self.ioKitHandle = handle

        if let handle,
           let createClient = unsafeBitCast(dlsym(handle, "IOHIDEventSystemClientCreate"), to: CreateClientFn?.self),
           let setMatching = unsafeBitCast(dlsym(handle, "IOHIDEventSystemClientSetMatching"), to: SetMatchingFn?.self) {
            self.copyServicesFn = unsafeBitCast(dlsym(handle, "IOHIDEventSystemClientCopyServices"), to: CopyServicesFn?.self)
            self.copyEventFn = unsafeBitCast(dlsym(handle, "IOHIDServiceClientCopyEvent"), to: CopyEventFn?.self)
            self.getFloatFn = unsafeBitCast(dlsym(handle, "IOHIDEventGetFloatValue"), to: GetFloatValueFn?.self)

            if let client = createClient(kCFAllocatorDefault) {
                let matching: [String: Any] = ["PrimaryUsagePage": 0xFF00, "PrimaryUsage": 0x04]
                setMatching(client, matching as CFDictionary)
                self.hidClient = client
                _ = sampleLux()
            }
        }
    }

    deinit {
        if let hidClient {
            Unmanaged<AnyObject>.fromOpaque(hidClient).release()
        }
    }

    @discardableResult
    func sampleLux() -> Double? {
        guard let hidClient,
              let copyServicesFn,
              let copyEventFn,
              let getFloatFn,
              let services = copyServicesFn(hidClient) as? [AnyObject],
              let firstService = services.first else {
            sensorAvailable = false
            return nil
        }

        let servicePtr = Unmanaged.passUnretained(firstService).toOpaque()
        // kIOHIDEventTypeAmbientLightSensor = 12, kIOHIDEventFieldAmbientLightSensorLevel = 0xC0000
        guard let eventPtr = copyEventFn(servicePtr, 12, 0, 0) else {
            sensorAvailable = false
            return nil
        }
        defer { Unmanaged<AnyObject>.fromOpaque(eventPtr).release() }

        let lux = max(0.0, getFloatFn(eventPtr, 0xC0000))
        sensorAvailable = true
        currentLux = lux

        if !hasInitializedEMA {
            smoothedLux = lux
            hasInitializedEMA = true
        } else {
            // Smooth out brief shadows (e.g. hand passing near sensor).
            smoothedLux = (0.3 * lux) + (0.7 * smoothedLux)
        }
        return smoothedLux
    }

    /// Perceptual square-root curve mapping lux to target brightness [minBrightness, maxBrightness].
    func targetBrightness(
        forLux lux: Double,
        minLux: Double,
        maxLux: Double,
        minBrightness: Double,
        maxBrightness: Double
    ) -> Double {
        let safeMaxLux = max(minLux + 1.0, maxLux)
        let clampedLux = max(minLux, min(safeMaxLux, lux))
        let normalized = (sqrt(clampedLux) - sqrt(minLux)) / (sqrt(safeMaxLux) - sqrt(minLux))
        let target = minBrightness + normalized * (maxBrightness - minBrightness)
        return max(0.05, min(1.0, target))
    }
}
