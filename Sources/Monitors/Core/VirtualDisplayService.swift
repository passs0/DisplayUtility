import CoreGraphics
import Foundation
import ObjectiveC
import Observation

struct VirtualDisplayConfig: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var width: Int
    var height: Int
    var refreshRate: Double
    var hiDPI: Bool
    var displayID: CGDirectDisplayID
    var mirroredToDisplayID: CGDirectDisplayID?

    static let presets: [(label: String, width: Int, height: Int, hiDPI: Bool)] = [
        ("1920 × 1080 (FHD HiDPI)", 1920, 1080, true),
        ("2560 × 1440 (QHD HiDPI)", 2560, 1440, true),
        ("3840 × 2160 (4K HiDPI)", 3840, 2160, true),
        ("1600 × 900 (Scaled HiDPI)", 1600, 900, true),
        ("3440 × 1440 (Ultrawide)", 3440, 1440, false)
    ]
}

/// Creates and manages virtual displays using CoreGraphics's CGVirtualDisplay runtime classes.
@MainActor
@Observable
final class VirtualDisplayService {
    private(set) var activeDisplays: [VirtualDisplayConfig] = []
    private var retainedInstances: [UUID: NSObject] = [:]

    var isSupported: Bool {
        NSClassFromString("CGVirtualDisplay") != nil &&
        NSClassFromString("CGVirtualDisplayDescriptor") != nil &&
        NSClassFromString("CGVirtualDisplaySettings") != nil &&
        NSClassFromString("CGVirtualDisplayMode") != nil
    }

    @discardableResult
    func createVirtualDisplay(
        name: String,
        width: Int,
        height: Int,
        refreshRate: Double = 60.0,
        hiDPI: Bool = true,
        mirroredToDisplayID: CGDirectDisplayID? = nil
    ) -> VirtualDisplayConfig? {
        guard let descCls = NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type,
              let settingsCls = NSClassFromString("CGVirtualDisplaySettings") as? NSObject.Type,
              let modeCls = NSClassFromString("CGVirtualDisplayMode") as? NSObject.Type,
              let displayCls = NSClassFromString("CGVirtualDisplay") as? NSObject.Type else {
            return nil
        }

        let pixelWidth = hiDPI ? width * 2 : width
        let pixelHeight = hiDPI ? height * 2 : height

        let descriptor = descCls.init()
        descriptor.setValue(name, forKey: "name")
        descriptor.setValue(UInt32(pixelWidth), forKey: "maxPixelsWide")
        descriptor.setValue(UInt32(pixelHeight), forKey: "maxPixelsHigh")
        descriptor.setValue(NSValue(size: NSSize(width: 597, height: 336)), forKey: "sizeInMillimeters")
        descriptor.setValue(UInt32(0x1234), forKey: "vendorID")
        descriptor.setValue(UInt32(0x5678), forKey: "productID")
        descriptor.setValue(UInt32.random(in: 1000...99999), forKey: "serialNum")
        descriptor.setValue(DispatchQueue.main, forKey: "queue")

        let modeInitSel = NSSelectorFromString("initWithWidth:height:refreshRate:")
        guard let modeImp = class_getMethodImplementation(modeCls, modeInitSel) else {
            return nil
        }
        typealias ModeInitFn = @convention(c) (AnyObject, Selector, UInt, UInt, Double) -> AnyObject?
        let initMode = unsafeBitCast(modeImp, to: ModeInitFn.self)

        var modes: [AnyObject] = []
        if let nativeMode = (class_createInstance(modeCls, 0) as? NSObject).flatMap({
            initMode($0, modeInitSel, UInt(pixelWidth), UInt(pixelHeight), refreshRate)
        }) {
            modes.append(nativeMode)
        }
        if hiDPI, let logicalMode = (class_createInstance(modeCls, 0) as? NSObject).flatMap({
            initMode($0, modeInitSel, UInt(width), UInt(height), refreshRate)
        }) {
            modes.append(logicalMode)
        }
        guard !modes.isEmpty else { return nil }

        let settings = settingsCls.init()
        settings.setValue(hiDPI ? 1 : 0, forKey: "hiDPI")
        settings.setValue(modes, forKey: "modes")

        let displayInitSel = NSSelectorFromString("initWithDescriptor:")
        guard let displayAlloc = class_createInstance(displayCls, 0) as? NSObject,
              let displayImp = class_getMethodImplementation(displayCls, displayInitSel) else {
            return nil
        }
        typealias DisplayInitFn = @convention(c) (AnyObject, Selector, AnyObject) -> AnyObject?
        let initDisplay = unsafeBitCast(displayImp, to: DisplayInitFn.self)
        guard let virtualDisplay = initDisplay(displayAlloc, displayInitSel, descriptor) as? NSObject else {
            return nil
        }

        let applySel = NSSelectorFromString("applySettings:")
        guard let applyImp = class_getMethodImplementation(displayCls, applySel) else {
            return nil
        }
        typealias ApplyFn = @convention(c) (AnyObject, Selector, AnyObject) -> Bool
        let applySettings = unsafeBitCast(applyImp, to: ApplyFn.self)
        guard applySettings(virtualDisplay, applySel, settings) else {
            return nil
        }

        let rawID = (virtualDisplay.value(forKey: "displayID") as? NSNumber)?.uint32Value ?? 0
        guard rawID != 0 else { return nil }

        let id = UUID()
        let config = VirtualDisplayConfig(
            id: id,
            name: name,
            width: width,
            height: height,
            refreshRate: refreshRate,
            hiDPI: hiDPI,
            displayID: CGDirectDisplayID(rawID),
            mirroredToDisplayID: mirroredToDisplayID
        )
        retainedInstances[id] = virtualDisplay
        activeDisplays.append(config)
        return config
    }

    func removeVirtualDisplay(id: UUID) {
        retainedInstances.removeValue(forKey: id)
        activeDisplays.removeAll { $0.id == id }
    }
}
