import DS4Core
import Foundation
import Testing

@Suite("DS4 Report Parser Tests")
struct DS4ReportParserTests {
    private func encodeFinger(active: Bool, trackingID: UInt8, x: UInt16, y: UInt16) -> [UInt8] {
        let b0: UInt8 = (active ? 0x00 : 0x80) | (trackingID & 0x7F)
        let b1: UInt8 = UInt8(x & 0xFF)
        let b2: UInt8 = UInt8((x >> 8) & 0x0F) | UInt8((y & 0x0F) << 4)
        let b3: UInt8 = UInt8((y >> 4) & 0xFF)
        return [b0, b1, b2, b3]
    }

    private func writeInt16LE(_ value: Int16, into bytes: inout [UInt8], at offset: Int) {
        let bits = UInt16(bitPattern: value)
        bytes[offset] = UInt8(bits & 0xFF)
        bytes[offset + 1] = UInt8((bits >> 8) & 0xFF)
    }

    @Test("Parses USB 0x01 report with 12-bit touch coordinates and signed gyro")
    func parsesUSBReport01() throws {
        var bytes = [UInt8](repeating: 0, count: 64)
        bytes[0] = 0x01
        bytes[1] = 128 // LX
        bytes[2] = 127 // LY
        bytes[5] = 0x20 | 0x02 // Cross + D-pad Right
        bytes[6] = 0x01 // L1
        bytes[7] = 0x02 // Touchpad click
        bytes[8] = 200 // L2
        bytes[9] = 150 // R2

        // Gyro: pitch=+160, yaw=-320, roll=+80 (default scale 1/16 -> +10, -20, +5 deg/s)
        writeInt16LE(160, into: &bytes, at: 13)
        writeInt16LE(-320, into: &bytes, at: 15)
        writeInt16LE(80, into: &bytes, at: 17)

        bytes[33] = 1 // 1 touch packet
        bytes[34] = 42 // packet counter
        let f0 = encodeFinger(active: true, trackingID: 7, x: 1919, y: 941)
        let f1 = encodeFinger(active: false, trackingID: 8, x: 123, y: 456)
        bytes.replaceSubrange(35...38, with: f0)
        bytes.replaceSubrange(39...42, with: f1)

        let state = try #require(DS4ReportParser.parse(bytes: bytes, calibration: .default, hostTimestampSeconds: 1.0))
        #expect(state.reportID == 0x01)
        #expect(state.transport == .usb)
        #expect(state.buttons.contains(.cross))
        #expect(state.buttons.contains(.dpadRight))
        #expect(state.buttons.contains(.l1))
        #expect(state.buttons.contains(.touchpad))
        #expect(state.l2Trigger == 200)
        #expect(state.r2Trigger == 150)

        #expect(state.imu.gyroPitchDegPerSec == 10.0)
        #expect(state.imu.gyroYawDegPerSec == -20.0)
        #expect(state.imu.gyroRollDegPerSec == 5.0)

        #expect(state.touchPackets.count == 1)
        let tp = try #require(state.latestTouch)
        #expect(tp.counter == 42)
        #expect(tp.finger0 == DS4TouchFinger(isActive: true, trackingID: 7, x: 1919, y: 941))
        #expect(tp.finger1 == DS4TouchFinger(isActive: false, trackingID: 8, x: 123, y: 456))
    }

    @Test("Parses Bluetooth 0x11 extended report with +2 payload offset and multiple touch packets")
    func parsesBluetoothReport11() throws {
        var bytes = [UInt8](repeating: 0, count: 78)
        bytes[0] = 0x11
        bytes[1] = 0xC0
        bytes[2] = 0x00

        // Payload starts at +2
        bytes[2 + 5] = 0x48 // Circle + neutral dpad (8)
        bytes[2 + 8] = 180 // L2
        writeInt16LE(-160, into: &bytes, at: 2 + 13) // pitch -10 deg/s
        writeInt16LE(480, into: &bytes, at: 2 + 15)  // yaw +30 deg/s

        bytes[2 + 33] = 2 // 2 touch packets bundled
        // Packet 0
        bytes[2 + 34] = 10
        bytes.replaceSubrange((2 + 35)...(2 + 38), with: encodeFinger(active: true, trackingID: 3, x: 500, y: 300))
        bytes.replaceSubrange((2 + 39)...(2 + 42), with: encodeFinger(active: false, trackingID: 0, x: 0, y: 0))
        // Packet 1
        bytes[2 + 43] = 11
        bytes.replaceSubrange((2 + 44)...(2 + 47), with: encodeFinger(active: true, trackingID: 3, x: 520, y: 310))
        bytes.replaceSubrange((2 + 48)...(2 + 51), with: encodeFinger(active: true, trackingID: 4, x: 800, y: 400))

        let state = try #require(DS4ReportParser.parse(bytes: bytes, calibration: .default, hostTimestampSeconds: 2.0))
        #expect(state.reportID == 0x11)
        #expect(state.transport == .bluetooth)
        #expect(state.buttons.contains(.circle))
        #expect(state.l2Trigger == 180)
        #expect(state.imu.gyroPitchDegPerSec == -10.0)
        #expect(state.imu.gyroYawDegPerSec == 30.0)

        #expect(state.touchPackets.count == 2)
        #expect(state.touchPackets[0].finger0.x == 500)
        #expect(state.touchPackets[1].finger0.x == 520)
        #expect(state.touchPackets[1].finger1.isActive)
        #expect(state.touchPackets[1].finger1.x == 800)
        #expect(state.touchPackets[1].finger1.y == 400)
    }

    @Test("Rejects 10-byte legacy Bluetooth 0x01 report")
    func rejectsTruncatedLegacyBTReport() {
        let bytes = [UInt8](repeating: 0, count: 10)
        var legacy = bytes
        legacy[0] = 0x01
        #expect(DS4ReportParser.parse(bytes: legacy) == nil)
    }

    @Test("Parses USB 0x02 and BT 0x05 calibration reports consistently")
    func parsesCalibrationReports() throws {
        var usb = [UInt8](repeating: 0, count: 37)
        usb[0] = 0x02
        writeInt16LE(10, into: &usb, at: 1)     // pitch bias
        writeInt16LE(-5, into: &usb, at: 3)     // yaw bias
        writeInt16LE(0, into: &usb, at: 5)      // roll bias
        writeInt16LE(8640, into: &usb, at: 7)   // pitch plus
        writeInt16LE(-8640, into: &usb, at: 9)  // pitch minus
        writeInt16LE(8640, into: &usb, at: 11)  // yaw plus
        writeInt16LE(-8640, into: &usb, at: 13) // yaw minus
        writeInt16LE(8640, into: &usb, at: 15)  // roll plus
        writeInt16LE(-8640, into: &usb, at: 17) // roll minus
        writeInt16LE(540, into: &usb, at: 19)   // speed plus
        writeInt16LE(540, into: &usb, at: 21)   // speed minus

        let usbCal = try #require(DS4Calibration.parseUSBReport02(usb))
        #expect(usbCal.gyroPitch.bias == 10.0)
        #expect(abs(usbCal.gyroPitch.scale - 0.0625) < 1e-6)
        #expect(usbCal.gyroYaw.bias == -5.0)

        var bt = [UInt8](repeating: 0, count: 41)
        bt[0] = 0x05
        writeInt16LE(10, into: &bt, at: 1)      // pitch bias
        writeInt16LE(-5, into: &bt, at: 3)      // yaw bias
        writeInt16LE(0, into: &bt, at: 5)       // roll bias
        writeInt16LE(8640, into: &bt, at: 7)    // pitch plus
        writeInt16LE(8640, into: &bt, at: 9)    // yaw plus
        writeInt16LE(8640, into: &bt, at: 11)   // roll plus
        writeInt16LE(-8640, into: &bt, at: 13)  // pitch minus
        writeInt16LE(-8640, into: &bt, at: 15)  // yaw minus
        writeInt16LE(-8640, into: &bt, at: 17)  // roll minus
        writeInt16LE(540, into: &bt, at: 19)    // speed plus
        writeInt16LE(540, into: &bt, at: 21)    // speed minus

        let btCal = try #require(DS4Calibration.parseBluetoothReport05(bt))
        #expect(btCal.gyroPitch == usbCal.gyroPitch)
        #expect(btCal.gyroYaw == usbCal.gyroYaw)
        #expect(btCal.gyroRoll == usbCal.gyroRoll)
    }
}
