import AppKit
import Carbon
import SwiftUI

/// Registers global Carbon hotkeys (Option+Command+Arrows) and displays a native macOS OSD HUD.
@MainActor
final class HotkeyOSDService {
    var onAdjustExternalBrightness: ((Double) -> (name: String, value: Double)?)?
    var onAdjustExternalVolume: ((Int) -> (name: String, value: Double, muted: Bool)?)?

    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandlerRef: EventHandlerRef?
    private var osdPanel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    private static weak var sharedInstance: HotkeyOSDService?

    func setEnabled(_ enabled: Bool) {
        if enabled {
            registerHotkeys()
        } else {
            unregisterHotkeys()
        }
    }

    private func registerHotkeys() {
        guard hotKeyRefs.isEmpty else { return }
        Self.sharedInstance = self

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handler: EventHandlerUPP = { _, eventRef, _ -> OSStatus in
            guard let eventRef else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr else { return err }
            Task { @MainActor in
                HotkeyOSDService.sharedInstance?.handleHotKey(id: hotKeyID.id)
            }
            return noErr
        }

        InstallEventHandler(GetApplicationEventTarget(), handler, 1, &eventSpec, nil, &eventHandlerRef)

        let modifiers = UInt32(optionKey | cmdKey)
        let bindings: [(id: UInt32, keyCode: UInt32)] = [
            (1, UInt32(kVK_UpArrow)),
            (2, UInt32(kVK_DownArrow)),
            (3, UInt32(kVK_RightArrow)),
            (4, UInt32(kVK_LeftArrow))
        ]

        for binding in bindings {
            var ref: EventHotKeyRef?
            let hkID = EventHotKeyID(signature: 0x4455544C, id: binding.id) // 'DUTL'
            if RegisterEventHotKey(binding.keyCode, modifiers, hkID, GetApplicationEventTarget(), 0, &ref) == noErr,
               let ref {
                hotKeyRefs.append(ref)
            }
        }
    }

    private func unregisterHotkeys() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func handleHotKey(id: UInt32) {
        switch id {
        case 1:
            if let result = onAdjustExternalBrightness?(0.08) {
                showOSD(symbol: "sun.max.fill", title: result.name, progress: result.value)
            }
        case 2:
            if let result = onAdjustExternalBrightness?(-0.08) {
                showOSD(symbol: "sun.min.fill", title: result.name, progress: result.value)
            }
        case 3:
            if let result = onAdjustExternalVolume?(8) {
                showOSD(symbol: "speaker.wave.2.fill", title: result.name, progress: result.value)
            }
        case 4:
            if let result = onAdjustExternalVolume?(-8) {
                showOSD(symbol: "speaker.wave.1.fill", title: result.name, progress: result.value)
            }
        default:
            break
        }
    }

    func showOSD(symbol: String, title: String, progress: Double) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let glassPad: CGFloat = 20
        let size = NSSize(width: 240 + glassPad * 2, height: 64 + glassPad * 2)
        let origin: NSPoint
        if let screen {
            origin = NSPoint(
                x: screen.visibleFrame.midX - size.width / 2,
                y: screen.visibleFrame.minY + 72 - glassPad
            )
        } else {
            origin = NSPoint(x: 400 - glassPad, y: 120 - glassPad)
        }

        let panel: NSPanel
        if let existing = osdPanel {
            panel = existing
            panel.setFrame(NSRect(origin: origin, size: size), display: true)
        } else {
            panel = NSPanel(
                contentRect: NSRect(origin: origin, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = .statusBar
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.hasShadow = false
            osdPanel = panel
        }

        let hosting = NSHostingView(rootView: OSDHUDView(symbol: symbol, title: title, progress: progress))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        hideWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.25
                self.osdPanel?.animator().alphaValue = 0.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { [weak self] in
                if self?.osdPanel?.alphaValue == 0.0 {
                    self?.osdPanel?.orderOut(nil)
                }
            }
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: item)
    }
}

private struct OSDHUDView: View {
    let symbol: String
    let title: String
    let progress: Double

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(title)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: max(0, min(1, progress)))
                    .progressViewStyle(.linear)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: 240, height: 64)
        .appleGlassSurface(in: Capsule())
        .padding(20)
    }
}
