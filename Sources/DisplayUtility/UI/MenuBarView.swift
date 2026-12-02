import AppKit
import CoreGraphics
import SwiftUI

struct MenuBarView: View {
    private enum Submenu: String {
        case refreshRate
        case displayModes
        case colorProfile
        case pip
        case virtualScreens
        case tuning
    }

    @Bindable var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var expandedSubmenu: Submenu?
    @State private var selectedDisplayID: CGDirectDisplayID?

    private var activeDisplay: DisplayInfo? {
        appState.displayManager.displays.first(where: { $0.id == selectedDisplayID })
            ?? appState.displayManager.displays.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                headerSection
                controlCenterToggles
                displaysSection
                submenusSection
                Divider()
                footerSection
            }
            .padding(14)
        }
        .frame(width: 345)
        .frame(maxHeight: 680)
        .onAppear {
            if selectedDisplayID == nil {
                selectedDisplayID = appState.displayManager.displays.first?.id
            }
        }
    }

    private var headerSection: some View {
        HStack {
            Text("Displays")
                .font(.headline)
            Spacer()
            if appState.ambientLightService.sensorAvailable {
                Label("\(Int(appState.ambientLightService.smoothedLux.rounded())) lx", systemImage: "sun.max")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .appleGlassSurface(in: Capsule())
            }
        }
    }

    private var controlCenterToggles: some View {
        HStack(spacing: 8) {
            controlTile(
                title: "Ambient Dim",
                subtitle: appState.settings.ambientDimmingEnabled ? "On" : "Off",
                systemImage: "sun.min.fill",
                isActive: appState.settings.ambientDimmingEnabled
            ) {
                appState.settings.ambientDimmingEnabled.toggle()
            }

            controlTile(
                title: "Auto Theme",
                subtitle: appState.settings.autoAppearanceEnabled
                    ? appState.appearanceService.currentAppearance.rawValue
                    : "Off",
                systemImage: "circle.lefthalf.filled",
                isActive: appState.settings.autoAppearanceEnabled
            ) {
                appState.settings.autoAppearanceEnabled.toggle()
            }
        }
    }

    private func controlTile(
        title: String,
        subtitle: String,
        systemImage: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isActive ? .white : .primary)
                    .frame(width: 28, height: 28)
                    .background(isActive ? Color.accentColor : Color.secondary.opacity(0.2), in: Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .appleGlassSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous), interactive: true)
        }
        .buttonStyle(.plain)
    }

    private var displaysSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(appState.displayManager.displays) { display in
                let isSelected = display.id == activeDisplay?.id
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Button {
                            selectedDisplayID = display.id
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: display.symbolName)
                                    .font(.caption)
                                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                Text(display.name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        if appState.displayManager.hasNotchVariants(for: display) {
                            Button {
                                let included = appState.displayManager.isNotchAreaIncluded(for: display)
                                appState.displayManager.setNotchAreaIncluded(!included, for: display.id)
                            } label: {
                                Image(systemName: appState.displayManager.isNotchAreaIncluded(for: display)
                                      ? "rectangle.topthird.inset.filled"
                                      : "rectangle")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Toggle Notch Area")
                            .accessibilityLabel("Include Notch Area")
                            .accessibilityValue(appState.displayManager.isNotchAreaIncluded(for: display) ? "On" : "Off")
                        }
                        if let mode = display.currentMode {
                            Text(mode.resolutionLabel)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "sun.max.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { display.brightness },
                                set: { appState.displayManager.setBrightness($0, for: display.id) }
                            ),
                            in: 0.05...1.0
                        )
                        .controlSize(.small)
                        Text("\(Int((display.brightness * 100).rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }

                    let logicalModes = appState.displayManager.uniqueLogicalModes(for: display)
                    if logicalModes.count > 1, let current = display.currentMode {
                        let currentIdx = logicalModes.firstIndex(where: { $0.width == current.width }) ?? 0
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Slider(
                                value: Binding(
                                    get: { Double(currentIdx) },
                                    set: { newVal in
                                        let idx = max(0, min(logicalModes.count - 1, Int(newVal.rounded())))
                                        if idx != currentIdx {
                                            appState.displayManager.applyDisplayMode(logicalModes[idx], for: display.id)
                                        }
                                    }
                                ),
                                in: 0...Double(logicalModes.count - 1),
                                step: 1
                            )
                            .controlSize(.small)
                            Text("\(logicalModes[currentIdx].width)p")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }

                    if !display.isBuiltIn && display.supportsDDC {
                        HStack(spacing: 8) {
                            Button {
                                appState.displayManager.toggleMute(for: display.id)
                            } label: {
                                Image(systemName: display.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .font(.caption2)
                                    .foregroundStyle(display.isMuted ? .red : .secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(display.isMuted ? "Unmute \(display.name)" : "Mute \(display.name)")

                            Slider(
                                value: Binding(
                                    get: { Double(display.ddcVolume) },
                                    set: { appState.displayManager.setDDCVolume(Int($0.rounded()), for: display.id) }
                                ),
                                in: 0...100
                            )
                            .controlSize(.small)
                            .disabled(display.isMuted)

                            Text("\(display.ddcVolume)%")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }
                }
                .padding(10)
                .appleGlassSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    // MARK: - Interactive Expandable Submenus

    private var submenusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let display = activeDisplay {
                let rateModes = appState.displayManager.refreshRateModes(for: display)
                if rateModes.count > 1, let current = display.currentMode {
                    submenuRow(
                        id: .refreshRate,
                        title: "Refresh Rate",
                        badge: DisplayModeDescriptor.formatRefreshRate(current.refreshRate, isBuiltIn: display.isBuiltIn),
                        systemImage: "gauge.with.needle"
                    ) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(rateModes) { mode in
                                let selected = abs(mode.refreshRate - current.refreshRate) < 0.02
                                submenuOptionButton(
                                    label: DisplayModeDescriptor.formatRefreshRate(mode.refreshRate, isBuiltIn: display.isBuiltIn),
                                    isSelected: selected
                                ) {
                                    appState.displayManager.applyDisplayMode(mode, for: display.id)
                                }
                            }
                        }
                    }
                }

                submenuRow(
                    id: .displayModes,
                    title: "Display Mode",
                    badge: display.currentMode?.resolutionLabel ?? "",
                    systemImage: "rectangle.on.rectangle"
                ) {
                    VStack(alignment: .leading, spacing: 4) {
                        if appState.displayManager.hasNotchVariants(for: display) {
                            Toggle("Include Notch Area", isOn: Binding(
                                get: { appState.displayManager.isNotchAreaIncluded(for: display) },
                                set: { appState.displayManager.setNotchAreaIncluded($0, for: display.id) }
                            ))
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .font(.caption)
                            .padding(.bottom, 4)
                        }
                        ForEach(appState.displayManager.uniqueLogicalModes(for: display).reversed()) { mode in
                            let selected = display.currentMode?.width == mode.width && display.currentMode?.height == mode.height
                            submenuOptionButton(
                                label: mode.isHiDPI ? "\(mode.resolutionLabel) · HiDPI" : mode.resolutionLabel,
                                isSelected: selected
                            ) {
                                appState.displayManager.applyDisplayMode(mode, for: display.id)
                            }
                        }
                    }
                }

                submenuRow(
                    id: .colorProfile,
                    title: "Color Profile",
                    badge: "",
                    systemImage: "paintpalette"
                ) {
                    let currentURL = appState.colorProfileService.currentProfileURL(for: display.id)
                    VStack(alignment: .leading, spacing: 4) {
                        submenuOptionButton(label: "Display Default", isSelected: currentURL == nil) {
                            appState.colorProfileService.setProfile(nil, for: display.id)
                        }
                        ForEach(appState.colorProfileService.installedProfiles) { profile in
                            submenuOptionButton(label: profile.name, isSelected: currentURL == profile.url) {
                                appState.colorProfileService.setProfile(profile.url, for: display.id)
                            }
                        }
                    }
                }
            }

            submenuRow(
                id: .pip,
                title: "Picture in Picture",
                badge: appState.streamManager.isStreaming ? "Live" : "",
                systemImage: "pip"
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    if appState.streamManager.isStreaming {
                        HStack {
                            Text("Streaming: \(appState.streamManager.activeTargetTitle ?? "Active")")
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Button("Stop") {
                                Task { await appState.streamManager.stopStreaming() }
                            }
                            .controlSize(.mini)
                        }
                    }
                    ForEach(appState.streamManager.availableTargets.prefix(8)) { target in
                        submenuOptionButton(label: "\(target.title) (\(target.subtitle))", isSelected: false) {
                            Task { await appState.streamManager.startStreaming(target: target) }
                        }
                    }
                    if appState.streamManager.availableTargets.isEmpty {
                        Text("Loading targets…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .task {
                    await appState.streamManager.refreshTargets()
                }
            }

            submenuRow(
                id: .virtualScreens,
                title: "Virtual Screens",
                badge: appState.virtualDisplayService.activeDisplays.isEmpty ? "" : "\(appState.virtualDisplayService.activeDisplays.count)",
                systemImage: "plus.rectangle.on.rectangle"
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach([(1920, 1080, "1080p"), (2560, 1440, "1440p"), (3840, 2160, "4K")], id: \.2) { w, h, label in
                            Button("+ \(label)") {
                                _ = appState.virtualDisplayService.createVirtualDisplay(
                                    name: "Virtual \(label)",
                                    width: w,
                                    height: h,
                                    hiDPI: true
                                )
                                appState.displayManager.refreshDisplays()
                            }
                            .controlSize(.mini)
                        }
                    }
                    ForEach(appState.virtualDisplayService.activeDisplays) { vDisplay in
                        HStack {
                            Text("\(vDisplay.name) (\(vDisplay.width)×\(vDisplay.height))")
                                .font(.caption)
                            Spacer()
                            Button(role: .destructive) {
                                if let mirrorTarget = vDisplay.mirroredToDisplayID {
                                    appState.displayManager.setMirror(displayID: mirrorTarget, mirrorOf: kCGNullDirectDisplay)
                                }
                                appState.virtualDisplayService.removeVirtualDisplay(id: vDisplay.id)
                                appState.displayManager.refreshDisplays()
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption2)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }

            submenuRow(
                id: .tuning,
                title: "Tuning & Automation",
                badge: "",
                systemImage: "slider.horizontal.3"
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    compactSlider(
                        label: "Min Bright",
                        value: $appState.settings.ambientMinBrightness,
                        range: 0.05...0.8,
                        formatted: "\(Int((appState.settings.ambientMinBrightness * 100).rounded()))%"
                    )
                    compactSlider(
                        label: "Max Bright",
                        value: $appState.settings.ambientMaxBrightness,
                        range: 0.2...1.0,
                        formatted: "\(Int((appState.settings.ambientMaxBrightness * 100).rounded()))%"
                    )
                    compactSlider(
                        label: "Theme Lux",
                        value: $appState.settings.appearanceDarkThresholdLux,
                        range: 5...200,
                        formatted: "\(Int(appState.settings.appearanceDarkThresholdLux.rounded())) lx"
                    )
                    compactSlider(
                        label: "Theme Delay",
                        value: $appState.settings.appearanceDebounceSeconds,
                        range: 1...15,
                        formatted: "\(Int(appState.settings.appearanceDebounceSeconds.rounded())) s"
                    )
                    Divider()
                    HStack {
                        Toggle("Protect Config", isOn: $appState.settings.configProtectionEnabled)
                            .onChange(of: appState.settings.configProtectionEnabled) { _, enabled in
                                if enabled { appState.saveProtectedConfiguration() }
                            }
                        Spacer()
                        Toggle("Hotkeys", isOn: $appState.settings.globalHotkeysEnabled)
                            .onChange(of: appState.settings.globalHotkeysEnabled) { _, _ in
                                appState.syncHotkeySetting()
                            }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.caption)
                }
            }
        }
    }

    private func submenuRow<Content: View>(
        id: Submenu,
        title: String,
        badge: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isExpanded = expandedSubmenu == id
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    expandedSubmenu = isExpanded ? nil : id
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .font(.caption)
                        .foregroundStyle(isExpanded ? Color.accentColor : .secondary)
                        .frame(width: 16)
                    Text(title)
                        .font(.subheadline)
                    Spacer()
                    if !badge.isEmpty {
                        Text(badge)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .appleGlassSurface(in: RoundedRectangle(cornerRadius: 10, style: .continuous), interactive: true)
            }
            .buttonStyle(.plain)

            if isExpanded {
                content()
                    .padding(10)
                    .appleGlassSurface(in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func submenuOptionButton(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.caption)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                Text(label)
                    .font(.caption)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func compactSlider(
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        formatted: String
    ) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            Slider(value: value, in: range)
                .controlSize(.mini)
            Text(formatted)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
        }
    }

    private var footerSection: some View {
        HStack {
            Button("Display Settings…") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
            .keyboardShortcut(",", modifiers: .command)

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .keyboardShortcut("q", modifiers: .command)
        }
    }
}
