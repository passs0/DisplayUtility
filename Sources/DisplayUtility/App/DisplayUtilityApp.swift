import AppKit
import SwiftUI

@main
struct DisplayUtilityApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Display Utility", systemImage: "display.2") {
            MenuBarView(appState: appState)
        }
        .menuBarExtraStyle(.window)

        Window("Display Utility", id: "main") {
            MainWindowView(appState: appState)
        }
        .handlesExternalEvents(matching: ["*"])
        .windowToolbarStyle(.unified)
        .defaultSize(width: 780, height: 560)
    }
}
