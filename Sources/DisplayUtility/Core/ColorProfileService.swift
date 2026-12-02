import ColorSync
import CoreGraphics
import Foundation
import Observation

struct ColorProfileItem: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let name: String
    let url: URL
}

/// Manages ColorSync ICC profiles per display.
@MainActor
@Observable
final class ColorProfileService {
    private enum Keys {
        static let profileDescription = "com.apple.ColorSync.ProfileDescription"
        static let profileURL = "com.apple.ColorSync.ProfileURL"
        static let profileClass = "com.apple.ColorSync.ProfileClass"
        static let displayClass = "mntr"
        static let customProfiles = "CustomProfiles"
        static let defaultProfileID = "DeviceDefaultProfileID"
    }

    private(set) var installedProfiles: [ColorProfileItem] = []

    init() {
        refreshInstalledProfiles()
    }

    func refreshInstalledProfiles() {
        var collected: [ColorProfileItem] = []

        let callback: ColorSyncProfileIterateCallback = { dict, userInfo in
            guard let userInfo,
                  let dict = dict as? [String: Any],
                  let desc = dict[Keys.profileDescription] as? String,
                  let url = dict[Keys.profileURL] as? URL,
                  let cls = dict[Keys.profileClass] as? String,
                  cls == Keys.displayClass else {
                return true
            }
            let listPtr = userInfo.assumingMemoryBound(to: [ColorProfileItem].self)
            listPtr.pointee.append(ColorProfileItem(name: desc, url: url))
            return true
        }

        var seed: UInt32 = 0
        withUnsafeMutablePointer(to: &collected) { ptr in
            ColorSyncIterateInstalledProfiles(callback, &seed, UnsafeMutableRawPointer(ptr), nil)
        }

        var seen = Set<URL>()
        installedProfiles = collected
            .filter { seen.insert($0.url).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func currentProfileURL(for displayID: CGDirectDisplayID) -> URL? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
              let info = ColorSyncDeviceCopyDeviceInfo(Keys.displayClass as CFString, uuid)?.takeRetainedValue() as? [String: Any],
              let customProfiles = info[Keys.customProfiles] as? [String: Any],
              let url = customProfiles["1"] as? URL else {
            return nil
        }
        return url
    }

    func setProfile(_ url: URL?, for displayID: CGDirectDisplayID) {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return }
        let profileValue: Any = url ?? kCFNull!
        let dict = [Keys.defaultProfileID: profileValue] as CFDictionary
        ColorSyncDeviceSetCustomProfiles(Keys.displayClass as CFString, uuid, dict)
    }
}
