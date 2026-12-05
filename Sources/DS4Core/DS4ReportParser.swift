import Foundation

public enum DS4ReportParser {
    /// Parses a raw DS4 HID input report from either USB (`0x01`, 64 bytes)
    /// or Bluetooth extended mode (`0x11`, 78 bytes).
    /// Returns `nil` for unsupported report IDs or truncated packets (e.g., 10-byte BT `0x01`).
    public static func parse(
        report: UnsafeBufferPointer<UInt8>,
        calibration: DS4Calibration = .default,
        hostTimestampSeconds: Double = ProcessInfo.processInfo.systemUptime
    ) -> DS4State? {
        guard !report.isEmpty else { return nil }

        let reportID = report[0]
        let payloadOffset: Int
        let transport: DS4Transport

        switch reportID {
        case 0x01:
            // Full USB report is 64 bytes (at least 43 bytes needed for 1 touch packet).
            // Legacy Bluetooth 0x01 is only 10 bytes and has no gyro or touchpad data.
            guard report.count >= 43 else { return nil }
            payloadOffset = 0
            transport = .usb
        case 0x11:
            // Extended Bluetooth report is 78 bytes; payload mirrors USB starting at +2.
            guard report.count >= 45 else { return nil }
            payloadOffset = 2
            transport = .bluetooth
        default:
            return nil
        }

        let lx = report[payloadOffset + 1]
        let ly = report[payloadOffset + 2]
        let rx = report[payloadOffset + 3]
        let ry = report[payloadOffset + 4]

        let b5 = report[payloadOffset + 5]
        let b6 = report[payloadOffset + 6]
        let b7 = report[payloadOffset + 7]

        var buttons = DS4Buttons()
        let dpad = b5 & 0x0F
        switch dpad {
        case 0: buttons.insert(.dpadUp)
        case 1: buttons.insert([.dpadUp, .dpadRight])
        case 2: buttons.insert(.dpadRight)
        case 3: buttons.insert([.dpadRight, .dpadDown])
        case 4: buttons.insert(.dpadDown)
        case 5: buttons.insert([.dpadDown, .dpadLeft])
        case 6: buttons.insert(.dpadLeft)
        case 7: buttons.insert([.dpadLeft, .dpadUp])
        default: break
        }

        if (b5 & 0x10) != 0 { buttons.insert(.square) }
        if (b5 & 0x20) != 0 { buttons.insert(.cross) }
        if (b5 & 0x40) != 0 { buttons.insert(.circle) }
        if (b5 & 0x80) != 0 { buttons.insert(.triangle) }

        if (b6 & 0x01) != 0 { buttons.insert(.l1) }
        if (b6 & 0x02) != 0 { buttons.insert(.r1) }
        if (b6 & 0x04) != 0 { buttons.insert(.l2Digital) }
        if (b6 & 0x08) != 0 { buttons.insert(.r2Digital) }
        if (b6 & 0x10) != 0 { buttons.insert(.share) }
        if (b6 & 0x20) != 0 { buttons.insert(.options) }
        if (b6 & 0x40) != 0 { buttons.insert(.l3) }
        if (b6 & 0x80) != 0 { buttons.insert(.r3) }

        if (b7 & 0x01) != 0 { buttons.insert(.ps) }
        if (b7 & 0x02) != 0 { buttons.insert(.touchpad) }

        let l2 = report[payloadOffset + 8]
        let r2 = report[payloadOffset + 9]

        let hwTimestamp = readUInt16LE(report, payloadOffset + 10)

        let rawPitch = readInt16LE(report, payloadOffset + 13)
        let rawYaw = readInt16LE(report, payloadOffset + 15)
        let rawRoll = readInt16LE(report, payloadOffset + 17)

        let rawAccelX = readInt16LE(report, payloadOffset + 19)
        let rawAccelY = readInt16LE(report, payloadOffset + 21)
        let rawAccelZ = readInt16LE(report, payloadOffset + 23)

        let imu = DS4IMU(
            rawGyroPitch: rawPitch,
            rawGyroYaw: rawYaw,
            rawGyroRoll: rawRoll,
            rawAccelX: rawAccelX,
            rawAccelY: rawAccelY,
            rawAccelZ: rawAccelZ,
            gyroPitchDegPerSec: calibration.gyroPitch.apply(raw: rawPitch),
            gyroYawDegPerSec: calibration.gyroYaw.apply(raw: rawYaw),
            gyroRollDegPerSec: calibration.gyroRoll.apply(raw: rawRoll),
            accelXG: calibration.accelX.apply(raw: rawAccelX),
            accelYG: calibration.accelY.apply(raw: rawAccelY),
            accelZG: calibration.accelZ.apply(raw: rawAccelZ)
        )

        let statusByte = report[payloadOffset + 30]
        let batteryLevel = statusByte & 0x0F
        let isCharging = (statusByte & 0x10) != 0

        let rawTouchCount = Int(report[payloadOffset + 33])
        let maxTouchPackets = min(max(rawTouchCount, 1), 4)
        var touchPackets: [DS4TouchPacket] = []
        touchPackets.reserveCapacity(maxTouchPackets)

        for i in 0..<maxTouchPackets {
            let base = payloadOffset + 34 + (i * 9)
            guard base + 8 < report.count else { break }
            let counter = report[base]
            let finger0 = decodeFinger(report, offset: base + 1)
            let finger1 = decodeFinger(report, offset: base + 5)
            touchPackets.append(DS4TouchPacket(counter: counter, finger0: finger0, finger1: finger1))
        }

        return DS4State(
            reportID: reportID,
            transport: transport,
            hostTimestampSeconds: hostTimestampSeconds,
            hardwareTimestamp: hwTimestamp,
            leftStickX: lx,
            leftStickY: ly,
            rightStickX: rx,
            rightStickY: ry,
            l2Trigger: l2,
            r2Trigger: r2,
            buttons: buttons,
            imu: imu,
            touchPackets: touchPackets,
            batteryLevel: batteryLevel,
            isCharging: isCharging
        )
    }

    public static func parse(
        bytes: [UInt8],
        calibration: DS4Calibration = .default,
        hostTimestampSeconds: Double = ProcessInfo.processInfo.systemUptime
    ) -> DS4State? {
        bytes.withUnsafeBufferPointer { buffer in
            parse(report: buffer, calibration: calibration, hostTimestampSeconds: hostTimestampSeconds)
        }
    }

    @inline(__always)
    public static func decodeFinger(_ report: UnsafeBufferPointer<UInt8>, offset: Int) -> DS4TouchFinger {
        let b0 = report[offset]
        let b1 = report[offset + 1]
        let b2 = report[offset + 2]
        let b3 = report[offset + 3]

        let active = (b0 & 0x80) == 0
        let trackingID = b0 & 0x7F
        let x = UInt16(b1) | (UInt16(b2 & 0x0F) << 8)
        let y = UInt16(b2 >> 4) | (UInt16(b3) << 4)
        return DS4TouchFinger(isActive: active, trackingID: trackingID, x: x, y: y)
    }

    @inline(__always)
    private static func readUInt16LE(_ report: UnsafeBufferPointer<UInt8>, _ offset: Int) -> UInt16 {
        UInt16(report[offset]) | (UInt16(report[offset + 1]) << 8)
    }

    @inline(__always)
    private static func readInt16LE(_ report: UnsafeBufferPointer<UInt8>, _ offset: Int) -> Int16 {
        Int16(bitPattern: readUInt16LE(report, offset))
    }
}
