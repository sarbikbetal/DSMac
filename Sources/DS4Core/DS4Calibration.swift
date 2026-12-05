import Foundation
import IOKit.hid

public struct DS4CalibrationAxis: Sendable, Equatable {
    public let bias: Double
    public let scale: Double

    public init(bias: Double, scale: Double) {
        self.bias = bias
        self.scale = scale
    }

    @inline(__always)
    public func apply(raw: Int16) -> Double {
        (Double(raw) - bias) * scale
    }
}

public struct DS4Calibration: Sendable, Equatable {
    /// Default uncalibrated DS4 scales (~16.0 LSB/(deg/s) for gyro, 8192 LSB/g for accel).
    public static let `default` = DS4Calibration(
        gyroPitch: DS4CalibrationAxis(bias: 0, scale: 1.0 / 16.0),
        gyroYaw: DS4CalibrationAxis(bias: 0, scale: 1.0 / 16.0),
        gyroRoll: DS4CalibrationAxis(bias: 0, scale: 1.0 / 16.0),
        accelX: DS4CalibrationAxis(bias: 0, scale: 1.0 / 8192.0),
        accelY: DS4CalibrationAxis(bias: 0, scale: 1.0 / 8192.0),
        accelZ: DS4CalibrationAxis(bias: 0, scale: 1.0 / 8192.0)
    )

    public let gyroPitch: DS4CalibrationAxis
    public let gyroYaw: DS4CalibrationAxis
    public let gyroRoll: DS4CalibrationAxis

    public let accelX: DS4CalibrationAxis
    public let accelY: DS4CalibrationAxis
    public let accelZ: DS4CalibrationAxis

    public init(
        gyroPitch: DS4CalibrationAxis,
        gyroYaw: DS4CalibrationAxis,
        gyroRoll: DS4CalibrationAxis,
        accelX: DS4CalibrationAxis,
        accelY: DS4CalibrationAxis,
        accelZ: DS4CalibrationAxis
    ) {
        self.gyroPitch = gyroPitch
        self.gyroYaw = gyroYaw
        self.gyroRoll = gyroRoll
        self.accelX = accelX
        self.accelY = accelY
        self.accelZ = accelZ
    }

    /// Reads the DS4 factory IMU calibration feature report via IOKit.
    /// Over Bluetooth, reading feature report `0x05` (or `0x02`) also switches the
    /// controller out of 10-byte legacy `0x01` mode into extended 78-byte `0x11` mode.
    public static func read(from device: IOHIDDevice, transport: DS4Transport) -> DS4Calibration {
        switch transport {
        case .bluetooth:
            if let report = fetchFeatureReport(device: device, reportID: 0x05, length: 41),
               let parsed = parseBluetoothReport05(report) {
                return parsed
            }
            // Fallback: requesting 0x02 can also trigger extended mode on some revisions.
            if let report = fetchFeatureReport(device: device, reportID: 0x02, length: 37),
               let parsed = parseUSBReport02(report) {
                return parsed
            }
            return .default

        case .usb, .unknown:
            if let report = fetchFeatureReport(device: device, reportID: 0x02, length: 37),
               let parsed = parseUSBReport02(report) {
                return parsed
            }
            return .default
        }
    }

    private static func fetchFeatureReport(device: IOHIDDevice, reportID: UInt8, length: Int) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: length)
        buffer[0] = reportID
        var reportLength: CFIndex = length
        let result = IOHIDDeviceGetReport(
            device,
            kIOHIDReportTypeFeature,
            CFIndex(reportID),
            &buffer,
            &reportLength
        )
        guard result == kIOReturnSuccess, reportLength >= 35 else {
            return nil
        }
        return Array(buffer.prefix(reportLength))
    }

    /// Parses USB feature report `0x02` (37 bytes).
    public static func parseUSBReport02(_ bytes: [UInt8]) -> DS4Calibration? {
        guard bytes.count >= 35, bytes[0] == 0x02 else { return nil }

        let pitchBias = readInt16LE(bytes, 1)
        let yawBias = readInt16LE(bytes, 3)
        let rollBias = readInt16LE(bytes, 5)

        let pitchPlus = readInt16LE(bytes, 7)
        let pitchMinus = readInt16LE(bytes, 9)
        let yawPlus = readInt16LE(bytes, 11)
        let yawMinus = readInt16LE(bytes, 13)
        let rollPlus = readInt16LE(bytes, 15)
        let rollMinus = readInt16LE(bytes, 17)

        let speedPlus = readInt16LE(bytes, 19)
        let speedMinus = readInt16LE(bytes, 21)

        let accelXPlus = readInt16LE(bytes, 23)
        let accelXMinus = readInt16LE(bytes, 25)
        let accelYPlus = readInt16LE(bytes, 27)
        let accelYMinus = readInt16LE(bytes, 29)
        let accelZPlus = readInt16LE(bytes, 31)
        let accelZMinus = readInt16LE(bytes, 33)

        return buildCalibration(
            pitchBias: pitchBias, yawBias: yawBias, rollBias: rollBias,
            pitchPlus: pitchPlus, pitchMinus: pitchMinus,
            yawPlus: yawPlus, yawMinus: yawMinus,
            rollPlus: rollPlus, rollMinus: rollMinus,
            speedPlus: speedPlus, speedMinus: speedMinus,
            accelXPlus: accelXPlus, accelXMinus: accelXMinus,
            accelYPlus: accelYPlus, accelYMinus: accelYMinus,
            accelZPlus: accelZPlus, accelZMinus: accelZMinus
        )
    }

    /// Parses Bluetooth feature report `0x05` (41 bytes).
    /// Note: Bluetooth `0x05` orders gyro plus values together, then minus values together.
    public static func parseBluetoothReport05(_ bytes: [UInt8]) -> DS4Calibration? {
        guard bytes.count >= 35, bytes[0] == 0x05 else { return nil }

        let pitchBias = readInt16LE(bytes, 1)
        let yawBias = readInt16LE(bytes, 3)
        let rollBias = readInt16LE(bytes, 5)

        let pitchPlus = readInt16LE(bytes, 7)
        let yawPlus = readInt16LE(bytes, 9)
        let rollPlus = readInt16LE(bytes, 11)
        let pitchMinus = readInt16LE(bytes, 13)
        let yawMinus = readInt16LE(bytes, 15)
        let rollMinus = readInt16LE(bytes, 17)

        let speedPlus = readInt16LE(bytes, 19)
        let speedMinus = readInt16LE(bytes, 21)

        let accelXPlus = readInt16LE(bytes, 23)
        let accelXMinus = readInt16LE(bytes, 25)
        let accelYPlus = readInt16LE(bytes, 27)
        let accelYMinus = readInt16LE(bytes, 29)
        let accelZPlus = readInt16LE(bytes, 31)
        let accelZMinus = readInt16LE(bytes, 33)

        return buildCalibration(
            pitchBias: pitchBias, yawBias: yawBias, rollBias: rollBias,
            pitchPlus: pitchPlus, pitchMinus: pitchMinus,
            yawPlus: yawPlus, yawMinus: yawMinus,
            rollPlus: rollPlus, rollMinus: rollMinus,
            speedPlus: speedPlus, speedMinus: speedMinus,
            accelXPlus: accelXPlus, accelXMinus: accelXMinus,
            accelYPlus: accelYPlus, accelYMinus: accelYMinus,
            accelZPlus: accelZPlus, accelZMinus: accelZMinus
        )
    }

    private static func buildCalibration(
        pitchBias: Int16, yawBias: Int16, rollBias: Int16,
        pitchPlus: Int16, pitchMinus: Int16,
        yawPlus: Int16, yawMinus: Int16,
        rollPlus: Int16, rollMinus: Int16,
        speedPlus: Int16, speedMinus: Int16,
        accelXPlus: Int16, accelXMinus: Int16,
        accelYPlus: Int16, accelYMinus: Int16,
        accelZPlus: Int16, accelZMinus: Int16
    ) -> DS4Calibration {
        let speed2x = Double(Int32(speedPlus) + Int32(speedMinus))

        func makeGyroAxis(bias: Int16, plus: Int16, minus: Int16) -> DS4CalibrationAxis {
            let denom = Double(Int32(plus) - Int32(minus))
            guard denom > 0, speed2x > 0 else {
                return DS4CalibrationAxis(bias: Double(bias), scale: 1.0 / 16.0)
            }
            return DS4CalibrationAxis(bias: Double(bias), scale: speed2x / denom)
        }

        func makeAccelAxis(plus: Int16, minus: Int16) -> DS4CalibrationAxis {
            let range2g = Double(Int32(plus) - Int32(minus))
            let bias = Double(Int32(plus) + Int32(minus)) * 0.5
            guard range2g > 0 else {
                return DS4CalibrationAxis(bias: 0, scale: 1.0 / 8192.0)
            }
            return DS4CalibrationAxis(bias: bias, scale: 2.0 / range2g)
        }

        return DS4Calibration(
            gyroPitch: makeGyroAxis(bias: pitchBias, plus: pitchPlus, minus: pitchMinus),
            gyroYaw: makeGyroAxis(bias: yawBias, plus: yawPlus, minus: yawMinus),
            gyroRoll: makeGyroAxis(bias: rollBias, plus: rollPlus, minus: rollMinus),
            accelX: makeAccelAxis(plus: accelXPlus, minus: accelXMinus),
            accelY: makeAccelAxis(plus: accelYPlus, minus: accelYMinus),
            accelZ: makeAccelAxis(plus: accelZPlus, minus: accelZMinus)
        )
    }

    @inline(__always)
    private static func readInt16LE(_ bytes: [UInt8], _ offset: Int) -> Int16 {
        let lo = UInt16(bytes[offset])
        let hi = UInt16(bytes[offset + 1]) << 8
        return Int16(bitPattern: lo | hi)
    }
}
