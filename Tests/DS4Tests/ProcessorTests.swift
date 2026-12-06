import DS4Core
import Foundation
import InputMapper
import Testing

private final class RecordingSink: InputEventSink {
    var moves: [(Double, Double)] = []
    var scrolls: [ScrollEvent] = []
    var magnifies: [(MagnifyPhase, Double, PinchZoomMode)] = []
    var buttonChanges: [(MouseButton, Bool)] = []
    var clicks: [MouseButton] = []
    var keys: [(UInt16, [KeyModifier], Bool)] = []
    var releaseAllCount = 0

    func moveMouse(dx: Double, dy: Double) { moves.append((dx, dy)) }
    func setMouseButton(_ button: MouseButton, down: Bool) { buttonChanges.append((button, down)) }
    func clickMouse(_ button: MouseButton) { clicks.append(button) }
    func scroll(_ event: ScrollEvent) { scrolls.append(event) }
    func magnify(phase: MagnifyPhase, magnification: Double, mode: PinchZoomMode) {
        magnifies.append((phase, magnification, mode))
    }
    func setKey(keyCode: UInt16, modifiers: [KeyModifier], down: Bool) { keys.append((keyCode, modifiers, down)) }
    func releaseAll() { releaseAllCount += 1 }
}

@Suite("Trackpad & Gyro Processor Tests")
struct ProcessorTests {
    private func makeState(
        time: Double,
        l2: UInt8 = 0,
        r2: UInt8 = 0,
        buttons: DS4Buttons = [],
        pitch: Double = 0,
        yaw: Double = 0,
        roll: Double = 0,
        f0: DS4TouchFinger = DS4TouchFinger(isActive: false, trackingID: 0, x: 0, y: 0),
        f1: DS4TouchFinger = DS4TouchFinger(isActive: false, trackingID: 0, x: 0, y: 0)
    ) -> DS4State {
        let imu = DS4IMU(
            rawGyroPitch: 0, rawGyroYaw: 0, rawGyroRoll: 0,
            rawAccelX: 0, rawAccelY: 0, rawAccelZ: 0,
            gyroPitchDegPerSec: pitch,
            gyroYawDegPerSec: yaw,
            gyroRollDegPerSec: roll,
            accelXG: 0, accelYG: 0, accelZG: 1
        )
        return DS4State(
            reportID: 0x01,
            transport: .usb,
            hostTimestampSeconds: time,
            hardwareTimestamp: 0,
            leftStickX: 128, leftStickY: 128, rightStickX: 128, rightStickY: 128,
            l2Trigger: l2, r2Trigger: r2,
            buttons: buttons,
            imu: imu,
            touchPackets: [DS4TouchPacket(counter: 0, finger0: f0, finger1: f1)],
            batteryLevel: 10,
            isCharging: false
        )
    }

    @Test("Trackpad 1-finger move suppresses resting 1-LSB jitter and moves smoothly without jumping on new tracking ID")
    func trackpadSingleFingerMove() {
        let processor = TrackpadProcessor(config: TrackpadConfig(
            sensitivity: 1.0,
            acceleration: 0.0,
            jitterDeadzoneUnits: 1.6,
            smoothing: 0.6
        ))

        let s1 = makeState(time: 0.0, f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 400))
        let o1 = processor.process(state: s1)
        #expect(o1.moveDX == 0 && o1.moveDY == 0)

        // Stationary ±1 LSB capacitive sensor chatter is completely suppressed
        let jitter1 = processor.process(state: makeState(time: 0.008, f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 501, y: 399)))
        let jitter2 = processor.process(state: makeState(time: 0.016, f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 400)))
        #expect(jitter1.moveDX == 0 && jitter1.moveDY == 0)
        #expect(jitter2.moveDX == 0 && jitter2.moveDY == 0)

        // Intentional swipe unlocks anchor smoothly in the right direction
        let s2 = makeState(time: 0.024, f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 515, y: 390))
        let o2 = processor.process(state: s2)
        #expect(o2.moveDX > 12 && o2.moveDX <= 15)
        #expect(o2.moveDY < -8 && o2.moveDY >= -10)

        // New tracking ID at far coordinate should not jump
        let s3 = makeState(time: 0.032, f0: DS4TouchFinger(isActive: true, trackingID: 2, x: 1200, y: 100))
        let o3 = processor.process(state: s3)
        #expect(o3.moveDX == 0 && o3.moveDY == 0)
    }

    @Test("Trackpad short 1-finger tap emits left click and 2-finger tap emits right click")
    func trackpadTapToClick() {
        let processor = TrackpadProcessor()

        // 1-finger tap
        _ = processor.process(state: makeState(time: 1.0, f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 400, y: 400)))
        let lift1 = processor.process(state: makeState(time: 1.08))
        #expect(lift1.taps == [.left])

        // 2-finger tap
        _ = processor.process(state: makeState(
            time: 2.0,
            f0: DS4TouchFinger(isActive: true, trackingID: 2, x: 400, y: 400),
            f1: DS4TouchFinger(isActive: true, trackingID: 3, x: 600, y: 400)
        ))
        let lift2 = processor.process(state: makeState(time: 2.09))
        #expect(lift2.taps == [.right])
    }

    @Test("Trackpad 2-finger 2D pan emits phased horizontal + vertical scroll and inertial momentum")
    func trackpadTwoFingerScroll() {
        let processor = TrackpadProcessor(config: TrackpadConfig(
            scrollSensitivity: 1.0,
            naturalScrolling: true,
            momentumScrolling: true,
            pinchActivationThreshold: 15.0
        ))

        _ = processor.process(state: makeState(
            time: 0.0,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 500),
            f1: DS4TouchFinger(isActive: true, trackingID: 2, x: 700, y: 500)
        ))
        // Diagonal 2D pan: +16 horizontal, +20 vertical
        let began = processor.process(state: makeState(
            time: 0.01,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 516, y: 520),
            f1: DS4TouchFinger(isActive: true, trackingID: 2, x: 716, y: 520)
        ))
        #expect(began.moveDX == 0 && began.moveDY == 0)
        #expect(began.scrollEvents.count == 1)
        #expect(began.scrollEvents[0].phase == .began)
        #expect(began.scrollEvents[0].dx == 16)
        #expect(began.scrollEvents[0].dy == 20)
        #expect(began.magnifyEvents.isEmpty)

        // Continue panning
        let changed = processor.process(state: makeState(
            time: 0.02,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 530, y: 535),
            f1: DS4TouchFinger(isActive: true, trackingID: 2, x: 730, y: 535)
        ))
        #expect(changed.scrollEvents.count == 1)
        #expect(changed.scrollEvents[0].phase == .changed)
        #expect(changed.scrollEvents[0].dx == 14)
        #expect(changed.scrollEvents[0].dy == 15)

        // Lift fingers -> ended + momentum begin
        let lift = processor.process(state: makeState(time: 0.03))
        #expect(lift.scrollEvents.first?.phase == .ended)
        #expect(lift.scrollEvents.last?.momentumPhase == .begin)

        // Touch down cancels momentum immediately
        let cancel = processor.process(state: makeState(
            time: 0.04,
            f0: DS4TouchFinger(isActive: true, trackingID: 3, x: 500, y: 500)
        ))
        #expect(cancel.scrollEvents.count == 1)
        #expect(cancel.scrollEvents[0].momentumPhase == .end)
    }

    @Test("Trackpad 2-finger pinch emits began, changed, and ended magnify events without scrolling")
    func trackpadPinchToZoom() {
        let processor = TrackpadProcessor(config: TrackpadConfig(pinchMode: .magnify, pinchSensitivity: 1.0, pinchActivationThreshold: 20.0))

        // Initial 2 fingers 200 units apart
        _ = processor.process(state: makeState(
            time: 0.0,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 500),
            f1: DS4TouchFinger(isActive: true, trackingID: 2, x: 700, y: 500)
        ))

        // Spread fingers apart by 50 units (f0 left 25, f1 right 25 -> dist 250, delta +50)
        let spread = processor.process(state: makeState(
            time: 0.01,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 475, y: 500),
            f1: DS4TouchFinger(isActive: true, trackingID: 2, x: 725, y: 500)
        ))
        #expect(spread.scrollEvents.isEmpty)
        #expect(spread.magnifyEvents.count == 2)
        #expect(spread.magnifyEvents[0].phase == .began)
        #expect(spread.magnifyEvents[1].phase == .changed)
        #expect(abs(spread.magnifyEvents[1].magnification - 0.2) < 1e-6)

        // Lift fingers -> ended
        let ended = processor.process(state: makeState(time: 0.02))
        #expect(ended.magnifyEvents.count == 1)
        #expect(ended.magnifyEvents[0].phase == .ended)
    }

    @Test("Gyro activates only on L2 in default l2 mode and maps roll to X and pitch to Y")
    func gyroGatingAndDeadzone() {
        let config = GyroConfig(
            mode: .l2,
            sensitivityX: 10.0,
            sensitivityY: 10.0,
            invertX: false,
            invertY: false,
            deadzoneDegPerSec: 2.0,
            smoothingAlpha: 1.0,
            l2Threshold: 30,
            autoBiasEnabled: false
        )
        let processor = GyroProcessor(config: config)

        // Inactive when L2 is not held (even if touching trackpad)
        let inactive = processor.process(
            state: makeState(
                time: 0.0,
                l2: 0,
                pitch: 20,
                yaw: 50,
                roll: -30,
                f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 500)
            ),
            dt: 0.01
        )
        #expect(!inactive.isActive)
        #expect(inactive.moveDX == 0 && inactive.moveDY == 0)

        // Active when L2 held: roll = -32 -> gated = -30 -> dx = -(-30) * 0.01 * 10 = +3.0 (yaw ignored)
        let activeL2 = processor.process(state: makeState(time: 0.01, l2: 100, pitch: 22, yaw: 100, roll: -32), dt: 0.01)
        #expect(activeL2.isActive)
        #expect(activeL2.moveDX == 3.0)
        #expect(activeL2.moveDY == -2.0)
    }

    @Test("MappingEngine combines trackpad, gyro, and button bindings and releases cleanly on reset")
    func mappingEngineIntegration() {
        let sink = RecordingSink()
        let engine = MappingEngine(config: MappingConfig(), sink: sink)

        // Press R2 (default left mouse) and L1 (default Cmd+[)
        engine.process(state: makeState(time: 1.0, r2: 200, buttons: [.l1]))
        #expect(sink.buttonChanges.count == 1)
        #expect(sink.buttonChanges[0].0 == .left && sink.buttonChanges[0].1 == true)
        #expect(sink.keys.count == 1)
        #expect(sink.keys[0].0 == 33 && sink.keys[0].1 == [.command] && sink.keys[0].2 == true)

        // Reset calls releaseAll
        engine.reset()
        #expect(sink.releaseAllCount == 1)
    }

    @Test("MappingEngine in trackpadOnly mode releases held buttons and ignores buttons & gyro while keeping trackpad active")
    func mappingEngineTrackpadOnlyGameMode() {
        let sink = RecordingSink()
        let engine = MappingEngine(config: MappingConfig(), sink: sink)

        // Hold R2 (left click) and L1 (Cmd+[) in full mode
        engine.process(state: makeState(time: 1.0, r2: 200, buttons: [.l1]))
        #expect(sink.buttonChanges.last?.0 == .left && sink.buttonChanges.last?.1 == true)
        #expect(sink.keys.last?.0 == 33 && sink.keys.last?.2 == true)

        // Switch to trackpadOnly (Game Mode) -> held buttons & keys should be released immediately
        engine.effectiveModeOverride = .trackpadOnly
        #expect(sink.buttonChanges.last?.0 == .left && sink.buttonChanges.last?.1 == false)
        #expect(sink.keys.last?.0 == 33 && sink.keys.last?.2 == false)

        let prevButtonCount = sink.buttonChanges.count
        let prevKeyCount = sink.keys.count

        // Press Cross, L1, L2+gyro, and move finger on trackpad
        engine.process(state: makeState(
            time: 1.01,
            l2: 200,
            r2: 200,
            buttons: [.cross, .l1],
            pitch: 40,
            roll: -40,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 400)
        ))
        engine.process(state: makeState(
            time: 1.02,
            l2: 200,
            r2: 200,
            buttons: [.cross, .l1],
            pitch: 40,
            roll: -40,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 520, y: 410)
        ))

        // Buttons & keys stayed untouched, gyro was ignored, trackpad still moved the cursor
        #expect(sink.buttonChanges.count == prevButtonCount)
        #expect(sink.keys.count == prevKeyCount)
        #expect(!sink.moves.isEmpty)
        #expect(sink.moves.last!.0 > 0 && sink.moves.last!.1 > 0)
    }

    @Test("Independent feature toggles disable only their own subsystem and release held inputs")
    func independentSubsystemToggles() {
        let sink = RecordingSink()
        var config = MappingConfig()
        config.gyro.mode = .always
        config.gyro.smoothingAlpha = 1.0
        config.gyro.autoBiasEnabled = false
        let engine = MappingEngine(config: config, sink: sink)

        // Hold physical touchpad click and L1 button
        engine.process(state: makeState(
            time: 1.0,
            buttons: [.touchpad, .l1],
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 500, y: 400)
        ))
        #expect(sink.buttonChanges.last?.0 == .left && sink.buttonChanges.last?.1 == true)
        #expect(sink.keys.last?.0 == 33 && sink.keys.last?.2 == true)

        // 1. Disabling trackpad releases held physical click, keeps gyro & buttons active
        engine.config.trackpad.enabled = false
        #expect(sink.buttonChanges.last?.0 == .left && sink.buttonChanges.last?.1 == false)
        let prevMoves = sink.moves.count
        engine.process(state: makeState(
            time: 1.01,
            buttons: [.l1],
            roll: -30,
            f0: DS4TouchFinger(isActive: true, trackingID: 1, x: 540, y: 400)
        ))
        // Gyro moved cursor even though trackpad was disabled
        #expect(sink.moves.count > prevMoves)

        // 2. Disabling buttons releases held L1 key, keeps gyro active
        engine.config.buttons.enabled = false
        #expect(sink.keys.last?.0 == 33 && sink.keys.last?.2 == false)
        let prevKeys = sink.keys.count
        engine.process(state: makeState(time: 1.02, r2: 200, buttons: [.cross], roll: -30))
        #expect(sink.keys.count == prevKeys)
        #expect(sink.buttonChanges.last?.0 == .left && sink.buttonChanges.last?.1 == false)

        // 3. Disabling gyro stops cursor movement while re-enabled trackpad works alone
        engine.config.gyro.enabled = false
        let movesBeforeDisabledGyro = sink.moves.count
        engine.process(state: makeState(time: 1.03, pitch: 50, roll: -50))
        #expect(sink.moves.count == movesBeforeDisabledGyro)
    }
}
