import AppKit
import SwiftUI

struct MenuBarView: View {
    @Bindable var appState: AppState
    @Environment(\.openWindow) private var openWindow
    @State private var showTuning = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection
            controlCenterToggles
            displaysSection
            tuningDisclosure
            Divider()
            footerSection
        }
        .padding(14)
        .frame(width: 340)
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
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: display.symbolName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(display.name)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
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

    private var tuningDisclosure: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    showTuning.toggle()
                }
            } label: {
                HStack {
                    Label("Tuning & Automation", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Image(systemName: showTuning ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .appleGlassSurface(in: RoundedRectangle(cornerRadius: 10, style: .continuous), interactive: true)
            }
            .buttonStyle(.plain)

            if showTuning {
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
                .padding(10)
                .appleGlassSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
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
