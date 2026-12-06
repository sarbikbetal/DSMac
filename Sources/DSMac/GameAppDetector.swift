import AppKit
import CoreGraphics
import Foundation
import InputMapper

enum GameAppDetector {
    /// Returns true if the given frontmost app should trigger Trackpad-Only mode,
    /// either because it is in the user's custom app list or because it currently
    /// has a fullscreen window covering any active display.
    static func shouldUseTrackpadOnly(for app: NSRunningApplication, config: GameModeConfig) -> Bool {
        guard config.enabled else { return false }

        let bundleID = app.bundleIdentifier?.lowercased() ?? ""
        let appName = app.localizedName?.lowercased() ?? ""

        // Never auto-switch for DSMac itself
        if !bundleID.isEmpty && bundleID == Bundle.main.bundleIdentifier?.lowercased() {
            return false
        }

        // 1. User-configured apps (works even in windowed mode)
        for rawEntry in config.customAppIdentifiers {
            let entry = rawEntry.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !entry.isEmpty else { continue }
            if bundleID == entry || appName == entry {
                return true
            }
        }

        // 2. Automatic fullscreen detection (works for native Spaces fullscreen & borderless/exclusive games)
        guard config.autoTrackpadOnlyInFullscreen else { return false }
        return isApplicationFullscreen(pid: app.processIdentifier)
    }

    static func isApplicationFullscreen(pid: pid_t) -> Bool {
        let displayBoundsList = activeDisplayBounds()
        guard !displayBoundsList.isEmpty else { return false }

        guard let windowInfoList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return false
        }

        for window in windowInfoList {
            guard let ownerPID = window[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid else {
                continue
            }

            // Standard app/game windows sit at layer 0 (or above for exclusive fullscreen overlays)
            let layer = (window[kCGWindowLayer as String] as? Int) ?? 0
            guard layer >= 0 else { continue }

            guard let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else {
                continue
            }

            for displayBounds in displayBoundsList {
                let widthMatches = abs(bounds.width - displayBounds.width) <= 2.0
                let heightMatches = abs(bounds.height - displayBounds.height) <= 2.0
                let originMatches = abs(bounds.origin.x - displayBounds.origin.x) <= 2.0 &&
                    abs(bounds.origin.y - displayBounds.origin.y) <= 2.0
                if widthMatches && heightMatches && originMatches {
                    return true
                }
            }
        }

        return false
    }

    private static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else {
            return []
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else {
            return []
        }
        return displays.prefix(Int(count)).map { CGDisplayBounds($0) }
    }
}
