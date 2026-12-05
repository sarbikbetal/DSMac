import Foundation

public struct DS4Buttons: OptionSet, Sendable, Equatable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let square      = DS4Buttons(rawValue: 1 << 0)
    public static let cross       = DS4Buttons(rawValue: 1 << 1)
    public static let circle      = DS4Buttons(rawValue: 1 << 2)
    public static let triangle    = DS4Buttons(rawValue: 1 << 3)
    public static let l1          = DS4Buttons(rawValue: 1 << 4)
    public static let r1          = DS4Buttons(rawValue: 1 << 5)
    public static let l2Digital   = DS4Buttons(rawValue: 1 << 6)
    public static let r2Digital   = DS4Buttons(rawValue: 1 << 7)
    public static let share       = DS4Buttons(rawValue: 1 << 8)
    public static let options     = DS4Buttons(rawValue: 1 << 9)
    public static let l3          = DS4Buttons(rawValue: 1 << 10)
    public static let r3          = DS4Buttons(rawValue: 1 << 11)
    public static let ps          = DS4Buttons(rawValue: 1 << 12)
    public static let touchpad    = DS4Buttons(rawValue: 1 << 13)
    public static let dpadUp      = DS4Buttons(rawValue: 1 << 14)
    public static let dpadRight   = DS4Buttons(rawValue: 1 << 15)
    public static let dpadDown    = DS4Buttons(rawValue: 1 << 16)
    public static let dpadLeft    = DS4Buttons(rawValue: 1 << 17)
}

public struct DS4TouchFinger: Sendable, Equatable {
    /// Touchpad physical resolution is 1920 x 942 (0...1919, 0...941).
    public static let maxX: UInt16 = 1919
    public static let maxY: UInt16 = 941

    public let isActive: Bool
    public let trackingID: UInt8
    public let x: UInt16
    public let y: UInt16

    public init(isActive: Bool, trackingID: UInt8, x: UInt16, y: UInt16) {
        self.isActive = isActive
        self.trackingID = trackingID
        self.x = x
        self.y = y
    }
}

public struct DS4TouchPacket: Sendable, Equatable {
    public let counter: UInt8
    public let finger0: DS4TouchFinger
    public let finger1: DS4TouchFinger

    public init(counter: UInt8, finger0: DS4TouchFinger, finger1: DS4TouchFinger) {
        self.counter = counter
        self.finger0 = finger0
        self.finger1 = finger1
    }

    public var activeCount: Int {
        (finger0.isActive ? 1 : 0) + (finger1.isActive ? 1 : 0)
    }
}

public struct DS4IMU: Sendable, Equatable {
    /// Raw signed 16-bit gyro values.
    public let rawGyroPitch: Int16
    public let rawGyroYaw: Int16
    public let rawGyroRoll: Int16

    /// Raw signed 16-bit accelerometer values.
    public let rawAccelX: Int16
    public let rawAccelY: Int16
    public let rawAccelZ: Int16

    /// Calibrated angular velocity in degrees per second.
    public let gyroPitchDegPerSec: Double
    public let gyroYawDegPerSec: Double
    public let gyroRollDegPerSec: Double

    /// Calibrated linear acceleration in g.
    public let accelXG: Double
    public let accelYG: Double
    public let accelZG: Double

    public init(
        rawGyroPitch: Int16,
        rawGyroYaw: Int16,
        rawGyroRoll: Int16,
        rawAccelX: Int16,
        rawAccelY: Int16,
        rawAccelZ: Int16,
        gyroPitchDegPerSec: Double,
        gyroYawDegPerSec: Double,
        gyroRollDegPerSec: Double,
        accelXG: Double,
        accelYG: Double,
        accelZG: Double
    ) {
        self.rawGyroPitch = rawGyroPitch
        self.rawGyroYaw = rawGyroYaw
        self.rawGyroRoll = rawGyroRoll
        self.rawAccelX = rawAccelX
        self.rawAccelY = rawAccelY
        self.rawAccelZ = rawAccelZ
        self.gyroPitchDegPerSec = gyroPitchDegPerSec
        self.gyroYawDegPerSec = gyroYawDegPerSec
        self.gyroRollDegPerSec = gyroRollDegPerSec
        self.accelXG = accelXG
        self.accelYG = accelYG
        self.accelZG = accelZG
    }
}

public struct DS4State: Sendable, Equatable {
    public let reportID: UInt8
    public let transport: DS4Transport
    public let hostTimestampSeconds: Double
    public let hardwareTimestamp: UInt16

    public let leftStickX: UInt8
    public let leftStickY: UInt8
    public let rightStickX: UInt8
    public let rightStickY: UInt8

    public let l2Trigger: UInt8
    public let r2Trigger: UInt8
    public let buttons: DS4Buttons

    public let imu: DS4IMU
    public let touchPackets: [DS4TouchPacket]

    public let batteryLevel: UInt8
    public let isCharging: Bool

    public init(
        reportID: UInt8,
        transport: DS4Transport,
        hostTimestampSeconds: Double,
        hardwareTimestamp: UInt16,
        leftStickX: UInt8,
        leftStickY: UInt8,
        rightStickX: UInt8,
        rightStickY: UInt8,
        l2Trigger: UInt8,
        r2Trigger: UInt8,
        buttons: DS4Buttons,
        imu: DS4IMU,
        touchPackets: [DS4TouchPacket],
        batteryLevel: UInt8,
        isCharging: Bool
    ) {
        self.reportID = reportID
        self.transport = transport
        self.hostTimestampSeconds = hostTimestampSeconds
        self.hardwareTimestamp = hardwareTimestamp
        self.leftStickX = leftStickX
        self.leftStickY = leftStickY
        self.rightStickX = rightStickX
        self.rightStickY = rightStickY
        self.l2Trigger = l2Trigger
        self.r2Trigger = r2Trigger
        self.buttons = buttons
        self.imu = imu
        self.touchPackets = touchPackets
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
    }

    public var latestTouch: DS4TouchPacket? {
        touchPackets.last
    }

    public var isTouchingTrackpad: Bool {
        guard let latest = latestTouch else { return false }
        return latest.finger0.isActive || latest.finger1.isActive
    }
}
