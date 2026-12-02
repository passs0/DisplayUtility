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
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Display Utility") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(nil)
                }

                Button("Check for Updates…") {
                    Task { await appState.updateService.checkForUpdates(presentIfUpToDate: true) }
                }
            }
            CommandMenu("Navigate") {
                Button("Displays") { appState.selectedTab = .displays }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Arrangement") { appState.selectedTab = .arrangement }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Virtual Screens") { appState.selectedTab = .virtualScreens }
                    .keyboardShortcut("3", modifiers: .command)
                Button("PiP & Filters") { appState.selectedTab = .streaming }
                    .keyboardShortcut("4", modifiers: .command)
                Button("Ambient & Theme") { appState.selectedTab = .ambient }
                    .keyboardShortcut("5", modifiers: .command)
            }
        }
    }
}
