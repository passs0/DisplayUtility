import CoreGraphics
import SwiftUI
import UniformTypeIdentifiers

struct MainWindowView: View {
    enum SidebarTab: String, CaseIterable, Identifiable {
        case displays = "Displays"
        case arrangement = "Arrangement"
        case virtualScreens = "Virtual Screens"
        case streaming = "PiP & Filters"
        case ambient = "Ambient & Theme"

        var id: String { rawValue }
        var systemImage: String {
            switch self {
            case .displays: "display"
            case .arrangement: "rectangle.3.group"
            case .virtualScreens: "plus.rectangle.on.rectangle"
            case .streaming: "pip"
            case .ambient: "circle.lefthalf.filled"
            }
        }
    }

    @Bindable var appState: AppState
    @State private var selectedTab: SidebarTab? = .displays
    @State private var selectedDisplayID: CGDirectDisplayID?

    // Virtual Screen creation state
    @State private var newVirtualName = "Virtual Display"
    @State private var newVirtualWidth = 1920
    @State private var newVirtualHeight = 1080
    @State private var newVirtualHiDPI = true

    // PiP / Stream state
    @State private var selectedStreamTargetID: String?
    @State private var showingLUTImporter = false

    var body: some View {
        NavigationSplitView {
            List(SidebarTab.allCases, selection: $selectedTab) { tab in
                Label(tab.rawValue, systemImage: tab.systemImage)
                    .tag(tab)
            }
            .navigationSplitViewColumnWidth(min: 195, ideal: 215)
        } detail: {
            Group {
                switch selectedTab ?? .displays {
                case .displays:
                    displaysDetail
                case .arrangement:
                    arrangementDetail
                case .virtualScreens:
                    virtualScreensDetail
                case .streaming:
                    streamingDetail
                case .ambient:
                    ambientAndThemeDetail
                }
            }
            .navigationTitle((selectedTab ?? .displays).rawValue)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        appState.displayManager.refreshDisplays()
                        Task { await appState.streamManager.refreshTargets() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .keyboardShortcut("r", modifiers: .command)
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 760, minHeight: 560)
        .onAppear {
            if selectedDisplayID == nil {
                selectedDisplayID = appState.displayManager.displays.first?.id
            }
        }
        .onChange(of: appState.displayManager.displays.map(\.id)) { _, ids in
            if let current = selectedDisplayID, ids.contains(current) { return }
            selectedDisplayID = ids.first
        }
        .fileImporter(
            isPresented: $showingLUTImporter,
            allowedContentTypes: [UTType(filenameExtension: "cube") ?? .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                appState.streamManager.loadLUT(from: url)
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
        }
    }

    private var selectedDisplay: DisplayInfo? {
        appState.displayManager.displays.first(where: { $0.id == selectedDisplayID })
            ?? appState.displayManager.displays.first
    }

    // MARK: - Displays Pane

    private var displaysDetail: some View {
        VStack(spacing: 0) {
            if appState.displayManager.displays.isEmpty {
                ContentUnavailableView(
                    "No Displays Detected",
                    systemImage: "display.trianglebadge.exclamationmark",
                    description: Text("Connect a display or click Refresh to scan.")
                )
            } else {
                displaySelectorStrip
                Divider()
                if let display = selectedDisplay {
                    displaySettingsForm(for: display)
                }
            }
        }
    }

    private var displaySelectorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(appState.displayManager.displays) { display in
                    let isSelected = display.id == selectedDisplay?.id
                    Button {
                        selectedDisplayID = display.id
                    } label: {
                        VStack(spacing: 8) {
                            ZStack(alignment: .top) {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.accentColor.opacity(0.45), Color.indigo.opacity(0.35)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: display.isBuiltIn ? 74 : 90, height: 52)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.25), lineWidth: isSelected ? 2.5 : 1)
                                    )

                                if display.isMain {
                                    RoundedRectangle(cornerRadius: 1)
                                        .fill(.white.opacity(0.85))
                                        .frame(width: display.isBuiltIn ? 68 : 84, height: 3)
                                        .padding(.top, 3)
                                }
                            }

                            VStack(spacing: 1) {
                                Text(display.name)
                                    .font(.caption.weight(isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                                    .lineLimit(1)
                                if let mode = display.currentMode {
                                    Text(mode.resolutionLabel)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }

    private func displaySettingsForm(for display: DisplayInfo) -> some View {
        Form {
            Section("Brightness & Dimming") {
                LabeledContent("Brightness") {
                    HStack(spacing: 10) {
                        Image(systemName: "sun.min")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { display.brightness },
                                set: { appState.displayManager.setBrightness($0, for: display.id) }
                            ),
                            in: 0.05...1.0
                        )
                        Image(systemName: "sun.max.fill")
                            .foregroundStyle(.secondary)
                        Text("\(Int((display.brightness * 100).rounded()))%")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 42, alignment: .trailing)
                    }
                    .frame(maxWidth: 320)
                }

                if !display.isBuiltIn {
                    Toggle("Software Gamma Dimming", isOn: Binding(
                        get: { display.usesSoftwareDimming },
                        set: { appState.displayManager.setSoftwareDimming($0, for: display.id) }
                    ))
                    .help("Dims the display via CoreGraphics gamma tables instead of hardware DDC/CI.")
                }

                if appState.edrOverlayService.supportsEDR(displayID: display.id) {
                    Toggle("XDR / EDR Brightness Boost", isOn: Binding(
                        get: { appState.edrOverlayService.enabledDisplayIDs.contains(display.id) },
                        set: { appState.edrOverlayService.setEnabled($0, for: display.id) }
                    ))
                    if appState.edrOverlayService.enabledDisplayIDs.contains(display.id) {
                        let maxHeadroom = appState.edrOverlayService.maxHeadroom(for: display.id)
                        LabeledContent("EDR Headroom") {
                            sliderRow(
                                value: $appState.edrOverlayService.headroomMultiplier,
                                range: 1.0...max(1.2, maxHeadroom),
                                suffix: "×",
                                scale: 1.0,
                                decimals: 1
                            )
                        }
                    }
                }
            }

            if !display.isBuiltIn && display.supportsDDC {
                Section("Display Audio (DDC/CI)") {
                    LabeledContent("Volume") {
                        HStack(spacing: 10) {
                            Button {
                                appState.displayManager.toggleMute(for: display.id)
                            } label: {
                                Image(systemName: display.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .foregroundStyle(display.isMuted ? .red : .secondary)
                            }
                            .buttonStyle(.plain)

                            Slider(
                                value: Binding(
                                    get: { Double(display.ddcVolume) },
                                    set: { appState.displayManager.setDDCVolume(Int($0.rounded()), for: display.id) }
                                ),
                                in: 0...100
                            )
                            .disabled(display.isMuted)

                            Text("\(display.ddcVolume)%")
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 42, alignment: .trailing)
                        }
                        .frame(maxWidth: 320)
                    }
                }
            }

            Section("Resolution & Refresh Rate") {
                if let current = display.currentMode {
                    Picker("Display Mode", selection: Binding(
                        get: { current },
                        set: { appState.displayManager.applyDisplayMode($0, for: display.id) }
                    )) {
                        ForEach(display.availableModes) { mode in
                            Text(mode.detailLabel).tag(mode)
                        }
                    }
                } else {
                    LabeledContent("Display Mode", value: "Unavailable")
                }
            }

            Section("Hardware Details") {
                LabeledContent("Control Protocol", value: display.isBuiltIn ? "Apple DisplayServices" : (display.supportsDDC ? "DDC/CI (IOAVService)" : "Software Gamma"))
                LabeledContent("Display ID", value: "\(display.id)")
                LabeledContent("Vendor / Model", value: String(format: "0x%04X / 0x%04X", display.vendorNumber, display.modelNumber))
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Arrangement Pane

    private var arrangementDetail: some View {
        ArrangementCanvasView(
            displays: appState.displayManager.displays,
            onApplyOrigins: { origins in
                appState.displayManager.applyOrigins(origins)
            }
        )
        .padding(20)
    }

    // MARK: - Virtual Screens Pane

    private var virtualScreensDetail: some View {
        Form {
            Section {
                TextField("Name", text: $newVirtualName)
                LabeledContent("Width") {
                    TextField("Width", value: $newVirtualWidth, format: .number)
                        .frame(width: 100)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Height") {
                    TextField("Height", value: $newVirtualHeight, format: .number)
                        .frame(width: 100)
                        .multilineTextAlignment(.trailing)
                }
                Toggle("HiDPI (Retina 2×)", isOn: $newVirtualHiDPI)

                HStack {
                    Menu("Presets") {
                        ForEach(VirtualDisplayConfig.presets, id: \.label) { preset in
                            Button(preset.label) {
                                newVirtualWidth = preset.width
                                newVirtualHeight = preset.height
                                newVirtualHiDPI = preset.hiDPI
                            }
                        }
                    }
                    Spacer()
                    Button("Create Virtual Screen") {
                        _ = appState.virtualDisplayService.createVirtualDisplay(
                            name: newVirtualName.isEmpty ? "Virtual Display" : newVirtualName,
                            width: max(640, newVirtualWidth),
                            height: max(480, newVirtualHeight),
                            hiDPI: newVirtualHiDPI
                        )
                        appState.displayManager.refreshDisplays()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!appState.virtualDisplayService.isSupported)
                }
            } header: {
                Text("New Virtual Display")
            } footer: {
                Text("Creates a native macOS virtual display for headless setups, Sidecar, or PiP streaming.")
            }

            Section("Active Virtual Displays") {
                if appState.virtualDisplayService.activeDisplays.isEmpty {
                    Text("No active virtual displays.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.virtualDisplayService.activeDisplays) { vDisplay in
                        LabeledContent(vDisplay.name) {
                            HStack(spacing: 12) {
                                Text("\(vDisplay.width)×\(vDisplay.height)\(vDisplay.hiDPI ? " HiDPI" : "")")
                                    .font(.callout.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Button(role: .destructive) {
                                    appState.virtualDisplayService.removeVirtualDisplay(id: vDisplay.id)
                                    appState.displayManager.refreshDisplays()
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - PiP & Filters Pane

    private var streamingDetail: some View {
        Form {
            Section {
                Picker("Target", selection: $selectedStreamTargetID) {
                    Text("Select a display or window…").tag(String?.none)
                    ForEach(appState.streamManager.availableTargets) { target in
                        Text("\(target.title) (\(target.subtitle))").tag(Optional(target.id))
                    }
                }

                Picker("Frame Rate", selection: $appState.streamManager.targetFPS) {
                    Text("30 fps").tag(30)
                    Text("60 fps").tag(60)
                    Text("120 fps").tag(120)
                }

                HStack {
                    Button("Refresh Targets") {
                        Task { await appState.streamManager.refreshTargets() }
                    }
                    Spacer()
                    if appState.streamManager.isStreaming {
                        Button("Stop PiP") {
                            Task { await appState.streamManager.stopStreaming() }
                        }
                    } else {
                        Button("Start PiP Stream") {
                            if let id = selectedStreamTargetID,
                               let target = appState.streamManager.availableTargets.first(where: { $0.id == id }) {
                                Task { await appState.streamManager.startStreaming(target: target) }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(selectedStreamTargetID == nil)
                    }
                }

                if let error = appState.streamManager.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Picture-in-Picture Stream (ScreenCaptureKit)")
            } footer: {
                Text("Streams any display, virtual screen, or window into a floating Metal-accelerated PiP window.")
            }

            Section("Real-Time Metal Image Adjustments") {
                LabeledContent("Brightness") {
                    sliderRow(value: $appState.streamManager.filterSettings.brightness, range: -0.5...0.5, suffix: "", scale: 1.0, decimals: 2)
                }
                LabeledContent("Contrast") {
                    sliderRow(value: $appState.streamManager.filterSettings.contrast, range: 0.5...1.8, suffix: "×", scale: 1.0, decimals: 2)
                }
                LabeledContent("Saturation") {
                    sliderRow(value: $appState.streamManager.filterSettings.saturation, range: 0.0...2.0, suffix: "×", scale: 1.0, decimals: 2)
                }
                LabeledContent("Sharpness") {
                    sliderRow(value: $appState.streamManager.filterSettings.sharpness, range: 0.0...2.0, suffix: "", scale: 1.0, decimals: 2)
                }

                HStack {
                    LabeledContent("3D LUT (.cube)") {
                        Text(appState.streamManager.activeLUTName ?? "None")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if appState.streamManager.activeLUTName != nil {
                        Button("Clear") {
                            appState.streamManager.clearLUT()
                        }
                    }
                    Button("Import .cube…") {
                        showingLUTImporter = true
                    }
                }
            }
        }
        .formStyle(.grouped)
        .task {
            await appState.streamManager.refreshTargets()
        }
    }

    // MARK: - Ambient & Theme Pane

    private var ambientAndThemeDetail: some View {
        Form {
            Section("Ambient Light Sensor") {
                LabeledContent("Status") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(appState.ambientLightService.sensorAvailable ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(appState.ambientLightService.sensorAvailable ? "Active" : "Unavailable")
                    }
                }
                if let rawLux = appState.ambientLightService.currentLux {
                    LabeledContent("Perceived Illuminance") {
                        Text("\(String(format: "%.1f", rawLux)) lux (smoothed \(String(format: "%.1f", appState.ambientLightService.smoothedLux)) lux)")
                            .monospacedDigit()
                    }
                }
            }

            Section {
                Toggle("Dim External Monitors Automatically", isOn: $appState.settings.ambientDimmingEnabled)

                LabeledContent("Minimum Brightness") {
                    sliderRow(value: $appState.settings.ambientMinBrightness, range: 0.05...0.8, suffix: "%", scale: 100)
                }
                LabeledContent("Maximum Brightness") {
                    sliderRow(value: $appState.settings.ambientMaxBrightness, range: 0.2...1.0, suffix: "%", scale: 100)
                }
                LabeledContent("Dark Room Lux") {
                    sliderRow(value: $appState.settings.ambientMinLux, range: 0...100, suffix: " lx", scale: 1)
                }
                LabeledContent("Bright Room Lux") {
                    sliderRow(value: $appState.settings.ambientMaxLux, range: 50...1000, suffix: " lx", scale: 1)
                }

                let externals = appState.displayManager.displays.filter { !$0.isBuiltIn }
                ForEach(externals) { display in
                    Toggle("Control \(display.name)", isOn: Binding(
                        get: { !appState.settings.excludedExternalDisplayIDs.contains(display.id) },
                        set: { included in
                            if included {
                                appState.settings.excludedExternalDisplayIDs.remove(display.id)
                            } else {
                                appState.settings.excludedExternalDisplayIDs.insert(display.id)
                            }
                        }
                    ))
                }
            } header: {
                Text("External Monitor Auto-Dimming")
            } footer: {
                Text("Maps the Mac's perceived ambient light to external display brightness using DDC/CI or software gamma dimming.")
            }

            Section {
                Toggle("Switch Dark & Light Mode Automatically", isOn: $appState.settings.autoAppearanceEnabled)

                LabeledContent("Current Appearance") {
                    Picker("Appearance", selection: Binding(
                        get: { appState.appearanceService.currentAppearance },
                        set: { appState.appearanceService.setAppearance($0) }
                    )) {
                        Text("Light").tag(AppearanceService.SystemAppearance.light)
                        Text("Dark").tag(AppearanceService.SystemAppearance.dark)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 160)
                }

                LabeledContent("Switch Threshold") {
                    sliderRow(value: $appState.settings.appearanceDarkThresholdLux, range: 5...200, suffix: " lx", scale: 1)
                }
                LabeledContent("Hysteresis Band") {
                    sliderRow(value: $appState.settings.appearanceHysteresisLux, range: 2...60, suffix: " lx", scale: 1)
                }
                LabeledContent("Switch Delay") {
                    sliderRow(value: $appState.settings.appearanceDebounceSeconds, range: 1...15, suffix: " s", scale: 1)
                }

                if let pending = appState.appearanceService.pendingTarget {
                    LabeledContent("Pending Transition") {
                        Text("Switching to \(pending.rawValue) Mode…")
                            .foregroundStyle(Color.accentColor)
                    }
                }
            } header: {
                Text("Automatic Appearance (DarkModeBuddy)")
            } footer: {
                Text("Uses hysteresis and a sustain delay around the lux threshold to prevent rapid theme switching.")
            }
        }
        .formStyle(.grouped)
    }

    private func sliderRow(
        value: Binding<Double>,
        range: ClosedRange<Double>,
        suffix: String,
        scale: Double,
        decimals: Int = 0
    ) -> some View {
        HStack(spacing: 10) {
            Slider(value: value, in: range)
                .frame(width: 190)
            let scaled = value.wrappedValue * scale
            let formatted = decimals == 0
                ? "\(Int(scaled.rounded()))\(suffix)"
                : String(format: "%.\(decimals)f%@", scaled, suffix)
            Text(formatted)
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .trailing)
        }
    }
}
