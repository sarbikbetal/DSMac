import ApplicationServices
import Foundation
import IOKit.hid

public struct PermissionStatus: Sendable, Equatable {
    public let accessibilityGranted: Bool
    public let inputMonitoringGranted: Bool

    public init(accessibilityGranted: Bool, inputMonitoringGranted: Bool) {
        self.accessibilityGranted = accessibilityGranted
        self.inputMonitoringGranted = inputMonitoringGranted
    }

    public var allGranted: Bool {
        accessibilityGranted && inputMonitoringGranted
    }
}

public enum PermissionsChecker {
    public static func status(prompt: Bool = false) -> PermissionStatus {
        let axOptions: CFDictionary = [
            "AXTrustedCheckOptionPrompt" as CFString: prompt as CFBoolean,
        ] as CFDictionary
        let axGranted = AXIsProcessTrustedWithOptions(axOptions)

        let hidAccess = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        var hidGranted = (hidAccess == kIOHIDAccessTypeGranted)
        if !hidGranted && prompt {
            hidGranted = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        }

        return PermissionStatus(
            accessibilityGranted: axGranted,
            inputMonitoringGranted: hidGranted
        )
    }

    public static func guidanceMessage(for status: PermissionStatus) -> String {
        var lines: [String] = []
        if !status.accessibilityGranted {
            lines.append("• Accessibility: DENIED — required to move the mouse cursor and send key events.")
            lines.append("  Enable your terminal app in: System Settings → Privacy & Security → Accessibility")
        } else {
            lines.append("• Accessibility: GRANTED")
        }

        if !status.inputMonitoringGranted {
            lines.append("• Input Monitoring: DENIED — may be required to read raw HID packets.")
            lines.append("  Enable your terminal app in: System Settings → Privacy & Security → Input Monitoring")
        } else {
            lines.append("• Input Monitoring: GRANTED")
        }
        return lines.joined(separator: "\n")
    }
}
