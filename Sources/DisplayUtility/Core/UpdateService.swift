import AppKit
import Foundation
import Observation

/// Checks GitHub Releases for newer versions of Display Utility using native URLSession.
@MainActor
@Observable
final class UpdateService {
    private(set) var isChecking = false
    private(set) var statusMessage: String?

    private struct GitHubRelease: Decodable {
        let tag_name: String
        let html_url: String
    }

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    func checkForUpdates() async {
        guard !isChecking,
              let url = URL(string: "https://api.github.com/repos/passs0/DisplayUtility/releases/latest") else {
            return
        }

        isChecking = true
        statusMessage = nil
        defer { isChecking = false }

        do {
            var request = URLRequest(url: url)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, _) = try await URLSession.shared.data(for: request)
            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let latest = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))

            if isNewerVersion(latest, than: currentVersion), let releaseURL = URL(string: release.html_url) {
                statusMessage = "Update available: v\(latest)"
                let alert = NSAlert()
                alert.messageText = "Display Utility v\(latest) Available"
                alert.informativeText = "You are currently running v\(currentVersion). Would you like to open the release page to download the update?"
                alert.addButton(withTitle: "Download…")
                alert.addButton(withTitle: "Later")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    NSWorkspace.shared.open(releaseURL)
                }
            } else {
                statusMessage = "Up to date (v\(currentVersion))"
            }
        } catch {
            statusMessage = "Unable to check for updates"
        }
    }

    private func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        let cParts = candidate.split(separator: ".").compactMap { Int($0) }
        let curParts = current.split(separator: ".").compactMap { Int($0) }
        let count = max(cParts.count, curParts.count)
        for i in 0..<count {
            let lhs = i < cParts.count ? cParts[i] : 0
            let rhs = i < curParts.count ? curParts[i] : 0
            if lhs != rhs { return lhs > rhs }
        }
        return false
    }
}
