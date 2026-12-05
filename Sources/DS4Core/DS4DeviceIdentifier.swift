import Foundation
import IOKit.hid

public enum DS4Transport: String, Sendable, Equatable {
    case usb = "USB"
    case bluetooth = "Bluetooth"
    case unknown = "Unknown"
}

public struct DS4DeviceInfo: Sendable, Equatable {
    public let vendorID: Int
    public let productID: Int
    public let productName: String
    public let transport: DS4Transport
    public let serialNumber: String?

    public init(
        vendorID: Int,
        productID: Int,
        productName: String,
        transport: DS4Transport,
        serialNumber: String? = nil
    ) {
        self.vendorID = vendorID
        self.productID = productID
        self.productName = productName
        self.transport = transport
        self.serialNumber = serialNumber
    }
}

public enum DS4DeviceIdentifier {
    public static let sonyVendorID: Int = 0x054C

    /// Known DualShock 4 product IDs:
    /// - 0x05C4: DualShock 4 v1 (CUH-ZCT1)
    /// - 0x09CC: DualShock 4 v2 (CUH-ZCT2)
    /// - 0x0BA0: DualShock 4 USB Wireless Adaptor
    public static let supportedProductIDs: [Int] = [0x05C4, 0x09CC, 0x0BA0]

    public static func matchingDictionaries() -> [[String: Any]] {
        supportedProductIDs.map { pid in
            [
                kIOHIDVendorIDKey as String: sonyVendorID,
                kIOHIDProductIDKey as String: pid,
            ]
        }
    }

    public static func deviceInfo(from device: IOHIDDevice) -> DS4DeviceInfo {
        let vid = (IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int) ?? 0
        let pid = (IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int) ?? 0
        let name = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String) ?? "DualShock 4"
        let serial = IOHIDDeviceGetProperty(device, kIOHIDSerialNumberKey as CFString) as? String
        let transportRaw = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String) ?? ""

        let transport: DS4Transport
        let lower = transportRaw.lowercased()
        if lower.contains("bluetooth") {
            transport = .bluetooth
        } else if lower.contains("usb") {
            transport = .usb
        } else {
            transport = .unknown
        }

        return DS4DeviceInfo(
            vendorID: vid,
            productID: pid,
            productName: name,
            transport: transport,
            serialNumber: serial
        )
    }
}
