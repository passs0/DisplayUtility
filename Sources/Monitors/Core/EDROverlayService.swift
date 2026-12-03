import AppKit
import CoreGraphics
import Metal
import Observation
import QuartzCore

/// Enables EDR / XDR brightness headroom upscaling on compatible Apple XDR / Mini-LED displays
/// using a transparent click-through CAMetalLayer with extended dynamic range enabled.
@MainActor
@Observable
final class EDROverlayService {
    private(set) var enabledDisplayIDs: Set<CGDirectDisplayID> = []
    var headroomMultiplier: Double = 1.5 {
        didSet { updateAllOverlays() }
    }

    private var overlayWindows: [CGDirectDisplayID: NSWindow] = [:]

    func maxHeadroom(for displayID: CGDirectDisplayID) -> Double {
        guard let screen = screen(for: displayID) else { return 1.0 }
        return Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue)
    }

    func supportsEDR(displayID: CGDirectDisplayID) -> Bool {
        maxHeadroom(for: displayID) > 1.05
    }

    func setEnabled(_ enabled: Bool, for displayID: CGDirectDisplayID) {
        if enabled {
            enabledDisplayIDs.insert(displayID)
            showOverlay(for: displayID)
        } else {
            enabledDisplayIDs.remove(displayID)
            overlayWindows[displayID]?.orderOut(nil)
            overlayWindows.removeValue(forKey: displayID)
        }
    }

    private func updateAllOverlays() {
        for displayID in enabledDisplayIDs {
            showOverlay(for: displayID)
        }
    }

    private func showOverlay(for displayID: CGDirectDisplayID) {
        guard let screen = screen(for: displayID) else { return }

        let window: NSWindow
        if let existing = overlayWindows[displayID] {
            window = existing
            window.setFrame(screen.frame, display: true)
        } else {
            window = NSWindow(
                contentRect: NSRect(origin: .zero, size: screen.frame.size),
                styleMask: .borderless,
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.setFrame(screen.frame, display: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.ignoresMouseEvents = true
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            window.hasShadow = false

            let hostView = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            hostView.wantsLayer = true
            let metalLayer = CAMetalLayer()
            metalLayer.device = MTLCreateSystemDefaultDevice()
            metalLayer.pixelFormat = .rgba16Float
            metalLayer.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
            metalLayer.wantsExtendedDynamicRangeContent = true
            metalLayer.isOpaque = false
            metalLayer.frame = hostView.bounds
            metalLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            hostView.layer = metalLayer
            window.contentView = hostView
            overlayWindows[displayID] = window
        }

        if let metalLayer = window.contentView?.layer as? CAMetalLayer,
           let device = metalLayer.device,
           let queue = device.makeCommandQueue(),
           let drawable = metalLayer.nextDrawable(),
           let cmd = queue.makeCommandBuffer() {
            let maxHeadroom = Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue)
            let boost = min(maxHeadroom, max(1.0, headroomMultiplier))
            // Render a tiny non-zero EDR signal in the top-left 1x1 or full-screen transparent pass
            // so WindowServer engages EDR headroom on this display.
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = drawable.texture
            desc.colorAttachments[0].loadAction = .clear
            desc.colorAttachments[0].storeAction = .store
            let intensity = max(0.0, (boost - 1.0) * 0.002)
            desc.colorAttachments[0].clearColor = MTLClearColor(red: intensity, green: intensity, blue: intensity, alpha: intensity)
            if let encoder = cmd.makeRenderCommandEncoder(descriptor: desc) {
                encoder.endEncoding()
            }
            cmd.present(drawable)
            cmd.commit()
        }

        window.orderFrontRegardless()
    }

    private func screen(for displayID: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { screen in
            guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return false
            }
            return CGDirectDisplayID(num.uint32Value) == displayID
        }
    }
}
