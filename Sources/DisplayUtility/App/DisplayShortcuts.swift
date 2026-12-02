import AppIntents
import Foundation

@MainActor
enum SharedAppStateRef {
    static weak var current: AppState?
}

struct SetExternalBrightnessIntent: AppIntent {
    static let title: LocalizedStringResource = "Set External Display Brightness"
    static let description = IntentDescription("Sets brightness (0–100%) on connected external displays.")

    @Parameter(title: "Brightness (%)", default: 75, inclusiveRange: (5, 100))
    var percentage: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let state = SharedAppStateRef.current else {
            return .result(dialog: "Open Display Utility to adjust displays.")
        }
        let target = Double(max(5, min(100, percentage))) / 100.0
        let externals = state.displayManager.displays.filter { !$0.isBuiltIn }
        for display in externals {
            state.displayManager.setBrightness(target, for: display.id)
        }
        return .result(dialog: "Set external display brightness to \(percentage)%.")
    }
}

struct ToggleAmbientDimmingIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Ambient External Dimming"
    static let description = IntentDescription("Turns automatic ambient light dimming for external monitors on or off.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let state = SharedAppStateRef.current else {
            return .result(dialog: "Open Display Utility to toggle ambient dimming.")
        }
        state.settings.ambientDimmingEnabled.toggle()
        let status = state.settings.ambientDimmingEnabled ? "enabled" : "disabled"
        return .result(dialog: "Ambient external dimming \(status).")
    }
}

struct ToggleAutoAppearanceIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Auto Dark/Light Mode"
    static let description = IntentDescription("Turns ambient-light-based Dark/Light Mode switching on or off.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let state = SharedAppStateRef.current else {
            return .result(dialog: "Open Display Utility to toggle auto appearance.")
        }
        state.settings.autoAppearanceEnabled.toggle()
        let status = state.settings.autoAppearanceEnabled ? "enabled" : "disabled"
        return .result(dialog: "Automatic Dark/Light mode \(status).")
    }
}

struct CreateVirtualDisplayIntent: AppIntent {
    static let title: LocalizedStringResource = "Create Virtual Display"
    static let description = IntentDescription("Creates a HiDPI virtual display with the given resolution.")

    @Parameter(title: "Width", default: 1920)
    var width: Int

    @Parameter(title: "Height", default: 1080)
    var height: Int

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let state = SharedAppStateRef.current else {
            return .result(dialog: "Open Display Utility to create a virtual display.")
        }
        if let created = state.virtualDisplayService.createVirtualDisplay(
            name: "Virtual Display",
            width: max(640, width),
            height: max(480, height),
            hiDPI: true
        ) {
            state.displayManager.refreshDisplays()
            return .result(dialog: "Created \(created.width)×\(created.height) HiDPI virtual display.")
        }
        return .result(dialog: "Unable to create virtual display.")
    }
}

struct DisplayUtilityShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SetExternalBrightnessIntent(),
            phrases: ["Set external display brightness in \(.applicationName)"],
            shortTitle: "Set External Brightness",
            systemImageName: "sun.max.fill"
        )
        AppShortcut(
            intent: ToggleAmbientDimmingIntent(),
            phrases: ["Toggle ambient dimming in \(.applicationName)"],
            shortTitle: "Toggle Ambient Dimming",
            systemImageName: "sun.min.fill"
        )
        AppShortcut(
            intent: ToggleAutoAppearanceIntent(),
            phrases: ["Toggle auto appearance in \(.applicationName)"],
            shortTitle: "Toggle Auto Theme",
            systemImageName: "circle.lefthalf.filled"
        )
        AppShortcut(
            intent: CreateVirtualDisplayIntent(),
            phrases: ["Create a virtual display in \(.applicationName)"],
            shortTitle: "Create Virtual Display",
            systemImageName: "plus.rectangle.on.rectangle"
        )
    }
}
