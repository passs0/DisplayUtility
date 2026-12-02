import AppKit
import Metal
import QuartzCore

/// Floating Picture-in-Picture Metal window for ScreenCaptureKit display/window streams.
final class StreamPreviewWindow: NSWindow {
    let metalLayer = CAMetalLayer()

    init(title: String, aspectSize: CGSize) {
        let initialWidth: CGFloat = 560
        let ratio = aspectSize.width > 0 ? (aspectSize.height / aspectSize.width) : (9.0 / 16.0)
        let initialHeight = max(180, (initialWidth * ratio).rounded())

        super.init(
            contentRect: NSRect(x: 120, y: 120, width: initialWidth, height: initialHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        self.title = title
        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
        self.isMovableByWindowBackground = true
        self.isOpaque = false
        self.backgroundColor = .clear
        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.isReleasedWhenClosed = false
        self.contentAspectRatio = NSSize(width: max(1, aspectSize.width), height: max(1, aspectSize.height))

        let container = MetalContainerView(metalLayer: metalLayer)
        self.contentView = container
    }
}

private final class MetalContainerView: NSView {
    private let metalLayer: CAMetalLayer

    init(metalLayer: CAMetalLayer) {
        self.metalLayer = metalLayer
        super.init(frame: .zero)
        self.wantsLayer = true
        self.metalLayer.device = MTLCreateSystemDefaultDevice()
        self.metalLayer.pixelFormat = .bgra8Unorm
        self.metalLayer.framebufferOnly = false
        self.metalLayer.cornerRadius = 10
        self.metalLayer.masksToBounds = true
        self.metalLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
        self.layer = self.metalLayer
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let scale = window?.backingScaleFactor ?? 2.0
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = CGSize(
            width: max(1, bounds.width * scale),
            height: max(1, bounds.height * scale)
        )
    }
}
