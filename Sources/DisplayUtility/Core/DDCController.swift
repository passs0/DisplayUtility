import CoreGraphics
import Foundation
import IOKit

/// Apple Silicon DDC/CI controller backed by IOKit's IOAVService I2C APIs.
final class DDCController: @unchecked Sendable {
    enum VCPCode: UInt8 {
        case brightness = 0x10
        case contrast = 0x12
        case inputSource = 0x60
        case volume = 0x62
        case mute = 0x8D
    }

    private typealias CreateWithServiceFn = @convention(c) (CFAllocator?, io_service_t) -> UnsafeMutableRawPointer?
    private typealias WriteI2CFn = @convention(c) (UnsafeMutableRawPointer, UInt32, UInt32, UnsafeMutablePointer<UInt8>, UInt32) -> IOReturn
    private typealias ReadI2CFn = @convention(c) (UnsafeMutableRawPointer, UInt32, UInt32, UnsafeMutablePointer<UInt8>, UInt32) -> IOReturn

    private let ioKitHandle: UnsafeMutableRawPointer?
    private let createWithService: CreateWithServiceFn?
    private let writeI2C: WriteI2CFn?
    private let readI2C: ReadI2CFn?
    private let queue = DispatchQueue(label: "com.displayutility.ddc", qos: .userInitiated)

    private var serviceCache: [CGDirectDisplayID: UnsafeMutableRawPointer] = [:]

    init() {
        let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW)
        self.ioKitHandle = handle
        if let handle {
            self.createWithService = unsafeBitCast(dlsym(handle, "IOAVServiceCreateWithService"), to: CreateWithServiceFn?.self)
            self.writeI2C = unsafeBitCast(dlsym(handle, "IOAVServiceWriteI2C"), to: WriteI2CFn?.self)
            self.readI2C = unsafeBitCast(dlsym(handle, "IOAVServiceReadI2C"), to: ReadI2CFn?.self)
        } else {
            self.createWithService = nil
            self.writeI2C = nil
            self.readI2C = nil
        }
    }

    deinit {
        for ptr in serviceCache.values {
            Unmanaged<AnyObject>.fromOpaque(ptr).release()
        }
    }

    func probeExternalDisplays(
        _ externalDisplayIDs: [CGDirectDisplayID],
        completion: @escaping @Sendable ([CGDirectDisplayID: (brightness: Double, volume: Int, muted: Bool)]) -> Void
    ) {
        queue.async { [weak self] in
            guard let self else { return }
            self.refreshServicesSync(for: externalDisplayIDs)
            var results: [CGDirectDisplayID: (brightness: Double, volume: Int, muted: Bool)] = [:]
            for id in externalDisplayIDs {
                if let bright = self.readVCPSync(displayID: id, code: .brightness) {
                    let b = Double(bright.current) / Double(max(bright.max, 1))
                    let vol = self.readVCPSync(displayID: id, code: .volume)?.current ?? 50
                    let muted = (self.readVCPSync(displayID: id, code: .mute)?.current == 1)
                    results[id] = (b, vol, muted)
                }
            }
            DispatchQueue.main.async {
                completion(results)
            }
        }
    }

    func refreshServices(for externalDisplayIDs: [CGDirectDisplayID]) {
        queue.async { [weak self] in
            self?.refreshServicesSync(for: externalDisplayIDs)
        }
    }

    private func refreshServicesSync(for externalDisplayIDs: [CGDirectDisplayID]) {
        for ptr in serviceCache.values {
            Unmanaged<AnyObject>.fromOpaque(ptr).release()
        }
        serviceCache.removeAll()

        guard let createWithService, !externalDisplayIDs.isEmpty else { return }

        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("DCPAVServiceProxy")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        var avServices: [UnsafeMutableRawPointer] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            if let location = IORegistryEntryCreateCFProperty(service, "Location" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String,
               location == "Embedded" {
                continue
            }
            if let avService = createWithService(kCFAllocatorDefault, service) {
                avServices.append(avService)
            }
        }

        for (index, displayID) in externalDisplayIDs.enumerated() where index < avServices.count {
            serviceCache[displayID] = avServices[index]
        }
        if avServices.count > externalDisplayIDs.count {
            for extraIndex in externalDisplayIDs.count..<avServices.count {
                Unmanaged<AnyObject>.fromOpaque(avServices[extraIndex]).release()
            }
        }
    }

    func supportsDDC(displayID: CGDirectDisplayID) -> Bool {
        readVCP(displayID: displayID, code: .brightness) != nil
    }

    func readVCP(displayID: CGDirectDisplayID, code: VCPCode) -> (current: Int, max: Int)? {
        queue.sync {
            readVCPSync(displayID: displayID, code: code)
        }
    }

    private func readVCPSync(displayID: CGDirectDisplayID, code: VCPCode) -> (current: Int, max: Int)? {
        guard let avService = serviceCache[displayID],
              let writeI2C,
              let readI2C else { return nil }

        var sendData: [UInt8] = [0x51, 0x82, 0x01, code.rawValue, 0x00]
        sendData[4] = Self.checksum(seed: 0x6E, bytes: sendData[0..<4])

        for _ in 0..<2 {
            var packet = sendData
            let writeStatus = packet.withUnsafeMutableBufferPointer { buf -> IOReturn in
                guard let base = buf.baseAddress else { return kIOReturnBadArgument }
                return writeI2C(avService, 0x37, 0x51, base + 1, UInt32(buf.count - 1))
            }
            guard writeStatus == KERN_SUCCESS else { continue }

            usleep(40_000)
            var reply = [UInt8](repeating: 0, count: 11)
            let readStatus = readI2C(avService, 0x37, 0x51, &reply, UInt32(reply.count))
            guard readStatus == KERN_SUCCESS, reply[2] == 0x02, reply[4] == code.rawValue else {
                continue
            }

            let maxVal = (Int(reply[6]) << 8) | Int(reply[7])
            let curVal = (Int(reply[8]) << 8) | Int(reply[9])
            return (curVal, max(maxVal, 100))
        }
        return nil
    }

    func writeVCP(displayID: CGDirectDisplayID, code: VCPCode, value: Int) {
        let clamped = max(0, min(65535, value))
        queue.async { [weak self] in
            guard let self,
                  let avService = self.serviceCache[displayID],
                  let writeI2C = self.writeI2C else { return }

            let high = UInt8((clamped >> 8) & 0xFF)
            let low = UInt8(clamped & 0xFF)
            var packet: [UInt8] = [0x84, 0x03, code.rawValue, high, low, 0x00]
            packet[5] = Self.checksum(seed: 0x6E ^ 0x51, bytes: packet[0..<5])

            _ = writeI2C(avService, 0x37, 0x51, &packet, UInt32(packet.count))
            usleep(10_000)
        }
    }

    private static func checksum(seed: UInt8, bytes: ArraySlice<UInt8>) -> UInt8 {
        bytes.reduce(seed, ^)
    }
}
