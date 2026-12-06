import DS4Core
import Foundation

public enum MagnifyPhase: Int64, Sendable, Equatable {
    case began = 1
    case changed = 2
    case ended = 4
}

public struct MagnifyEvent: Sendable, Equatable {
    public let phase: MagnifyPhase
    public let magnification: Double

    public init(phase: MagnifyPhase, magnification: Double) {
        self.phase = phase
        self.magnification = magnification
    }
}

public enum ScrollPhase: Int64, Sendable, Equatable {
    case none = 0
    case began = 1
    case changed = 2
    case ended = 4
    case cancelled = 8
    case mayBegin = 128
}

public enum MomentumPhase: Int64, Sendable, Equatable {
    case none = 0
    case begin = 1
    case `continue` = 2
    case end = 3
}

public struct ScrollEvent: Sendable, Equatable {
    public let phase: ScrollPhase
    public let momentumPhase: MomentumPhase
    public let dx: Double
    public let dy: Double

    public init(phase: ScrollPhase, momentumPhase: MomentumPhase = .none, dx: Double, dy: Double) {
        self.phase = phase
        self.momentumPhase = momentumPhase
        self.dx = dx
        self.dy = dy
    }
}

public struct TrackpadOutput: Sendable, Equatable {
    public var moveDX: Double = 0
    public var moveDY: Double = 0
    public var scrollEvents: [ScrollEvent] = []
    public var taps: [MouseButton] = []
    public var magnifyEvents: [MagnifyEvent] = []
    public var physicalButtonChange: (button: MouseButton, down: Bool)?

    public init() {}

    public static func == (lhs: TrackpadOutput, rhs: TrackpadOutput) -> Bool {
        lhs.moveDX == rhs.moveDX &&
        lhs.moveDY == rhs.moveDY &&
        lhs.scrollEvents == rhs.scrollEvents &&
        lhs.taps == rhs.taps &&
        lhs.magnifyEvents == rhs.magnifyEvents &&
        lhs.physicalButtonChange?.button == rhs.physicalButtonChange?.button &&
        lhs.physicalButtonChange?.down == rhs.physicalButtonChange?.down
    }
}

public final class TrackpadProcessor {
    public var config: TrackpadConfig

    private var prevFinger0: DS4TouchFinger?
    private var prevFinger1: DS4TouchFinger?
    private var lastTouchCounter: UInt8?
    private var lastTimestamp: Double?

    // Filtered virtual finger coordinates & anchor hysteresis (Magic Trackpad-style stabilization)
    private var filteredFingerX: Double?
    private var filteredFingerY: Double?
    private var filteredFingerID: UInt8?
    private var anchorX: Double = 0
    private var anchorY: Double = 0
    private var isMotionUnlocked: Bool = false
    private var clickFreezeUntilTimestamp: Double = 0

    private var remainderScrollX: Double = 0
    private var remainderScrollY: Double = 0

    // Tap gesture state
    private var gestureStartTime: Double?
    private var gesturePeakFingers: Int = 0
    private var gestureTravelUnits: Double = 0
    private var gestureHadPhysicalClick: Bool = false

    // Physical touchpad click state
    public private(set) var heldPhysicalButton: MouseButton?

    // Two-finger gesture disambiguation (2D scroll/pan vs pinch)
    private enum TwoFingerMode {
        case undecided
        case scroll
        case pinch
    }
    private var twoFingerMode: TwoFingerMode = .undecided
    private var twoFingerScrollAccum: Double = 0
    private var twoFingerPinchAccum: Double = 0
    private var pendingScrollDX: Double = 0
    private var pendingScrollDY: Double = 0
    private var scrollHasEmittedBegan: Bool = false

    // Momentum / inertial 2D scrolling state (px/sec)
    private var scrollVelX: Double = 0
    private var scrollVelY: Double = 0
    private var momentumActive: Bool = false
    private var momentumJustBegan: Bool = false

    public init(config: TrackpadConfig = TrackpadConfig()) {
        self.config = config
    }

    public func reset() {
        prevFinger0 = nil
        prevFinger1 = nil
        lastTouchCounter = nil
        lastTimestamp = nil
        filteredFingerX = nil
        filteredFingerY = nil
        filteredFingerID = nil
        anchorX = 0
        anchorY = 0
        isMotionUnlocked = false
        clickFreezeUntilTimestamp = 0
        remainderScrollX = 0
        remainderScrollY = 0
        gestureStartTime = nil
        gesturePeakFingers = 0
        gestureTravelUnits = 0
        gestureHadPhysicalClick = false
        heldPhysicalButton = nil
        twoFingerMode = .undecided
        twoFingerScrollAccum = 0
        twoFingerPinchAccum = 0
        pendingScrollDX = 0
        pendingScrollDY = 0
        scrollHasEmittedBegan = false
        scrollVelX = 0
        scrollVelY = 0
        momentumActive = false
        momentumJustBegan = false
    }

    public func process(state: DS4State) -> TrackpadOutput {
        var output = TrackpadOutput()
        guard config.enabled else { return output }

        let now = state.hostTimestampSeconds
        let dt: Double
        if let prev = lastTimestamp {
            dt = min(max(now - prev, 0.0005), 0.05)
        } else {
            dt = 0.004
        }
        lastTimestamp = now

        let physicalPressed = state.buttons.contains(.touchpad)

        // Handle physical touchpad click transitions
        if physicalPressed && heldPhysicalButton == nil {
            let latest = state.latestTouch
            let isRightClick: Bool
            if let latest, latest.activeCount >= 2 {
                isRightClick = true
            } else if let latest, latest.finger0.isActive, latest.finger0.x >= config.rightClickSplitX {
                isRightClick = true
            } else if let latest, latest.finger1.isActive, latest.finger1.x >= config.rightClickSplitX {
                isRightClick = true
            } else {
                isRightClick = false
            }
            let button: MouseButton = isRightClick ? .right : .left
            heldPhysicalButton = button
            gestureHadPhysicalClick = true
            // Briefly freeze cursor during mechanical pad click-down (~45ms) so thumb deformation doesn't nudge the pointer
            clickFreezeUntilTimestamp = now + 0.045
            output.physicalButtonChange = (button, true)
        } else if !physicalPressed, let held = heldPhysicalButton {
            heldPhysicalButton = nil
            clickFreezeUntilTimestamp = now + 0.025
            output.physicalButtonChange = (held, false)
        }

        // Process only new touch frames (DS4 polls IMU at 250–800 Hz, while the capacitive
        // sensor updates at ~100–120 Hz and increments packet.counter on each fresh sample).
        let packetDT = dt / Double(max(state.touchPackets.count, 1))
        for packet in state.touchPackets {
            if let lastCounter = lastTouchCounter,
               packet.counter == lastCounter,
               packet.finger0 == prevFinger0,
               packet.finger1 == prevFinger1 {
                continue
            }
            lastTouchCounter = packet.counter
            processTouchPacket(packet, timestamp: now, dt: packetDT, output: &output)
        }

        // Advance inertial 2D momentum scrolling when fingers are off the pad
        if momentumActive && !state.isTouchingTrackpad {
            advanceMomentum(dt: dt, output: &output)
        }

        return output
    }

    private func processTouchPacket(
        _ packet: DS4TouchPacket,
        timestamp: Double,
        dt: Double,
        output: inout TrackpadOutput
    ) {
        let f0 = packet.finger0
        let f1 = packet.finger1
        let activeCount = packet.activeCount

        // Any touch immediately stops ongoing momentum scrolling (native macOS behavior)
        if activeCount > 0 && momentumActive {
            output.scrollEvents.append(ScrollEvent(phase: .none, momentumPhase: .end, dx: 0, dy: 0))
            momentumActive = false
            momentumJustBegan = false
            scrollVelX = 0
            scrollVelY = 0
            remainderScrollX = 0
            remainderScrollY = 0
        }

        if activeCount > 0 {
            if gestureStartTime == nil {
                gestureStartTime = timestamp
                gesturePeakFingers = activeCount
                gestureTravelUnits = 0
                gestureHadPhysicalClick = (heldPhysicalButton != nil)
            } else {
                gesturePeakFingers = max(gesturePeakFingers, activeCount)
            }
        }

        if activeCount != 1 {
            filteredFingerX = nil
            filteredFingerY = nil
            filteredFingerID = nil
            isMotionUnlocked = false
        }

        if activeCount != 2 {
            if twoFingerMode == .pinch {
                output.magnifyEvents.append(MagnifyEvent(phase: .ended, magnification: 0))
            } else if twoFingerMode == .scroll && scrollHasEmittedBegan {
                output.scrollEvents.append(ScrollEvent(phase: .ended, momentumPhase: .none, dx: 0, dy: 0))
                let speed = hypot(scrollVelX, scrollVelY)
                if config.momentumScrolling && speed >= 80.0 {
                    momentumActive = true
                    momentumJustBegan = true
                } else {
                    scrollVelX = 0
                    scrollVelY = 0
                }
            }
            twoFingerMode = .undecided
            twoFingerScrollAccum = 0
            twoFingerPinchAccum = 0
            pendingScrollDX = 0
            pendingScrollDY = 0
            scrollHasEmittedBegan = false
        }

        if activeCount == 2 {
            // Two-finger 2D pan/scroll or pinch-to-zoom
            let hasP0 = prevFinger0?.isActive == true && f0.isActive && prevFinger0?.trackingID == f0.trackingID
            let hasP1 = prevFinger1?.isActive == true && f1.isActive && prevFinger1?.trackingID == f1.trackingID

            if hasP0 && hasP1, let p0 = prevFinger0, let p1 = prevFinger1 {
                let dx0 = Double(Int(f0.x) - Int(p0.x))
                let dy0 = Double(Int(f0.y) - Int(p0.y))
                let dx1 = Double(Int(f1.x) - Int(p1.x))
                let dy1 = Double(Int(f1.y) - Int(p1.y))

                let avgDX = (dx0 + dx1) * 0.5
                let avgDY = (dy0 + dy1) * 0.5
                let scrollStep = hypot(avgDX, avgDY)

                let prevDist = hypot(Double(Int(p1.x) - Int(p0.x)), Double(Int(p1.y) - Int(p0.y)))
                let currDist = hypot(Double(Int(f1.x) - Int(f0.x)), Double(Int(f1.y) - Int(f0.y)))
                let pinchDelta = currDist - prevDist

                gestureTravelUnits += max(scrollStep, abs(pinchDelta))

                let sign = config.naturalScrolling ? 1.0 : -1.0
                let scaledDX = avgDX * config.scrollSensitivity * sign
                let scaledDY = avgDY * config.scrollSensitivity * sign

                var justFlushedPending = false

                if config.pinchMode == .off {
                    twoFingerMode = .scroll
                } else if twoFingerMode == .undecided {
                    twoFingerScrollAccum += scrollStep
                    twoFingerPinchAccum += abs(pinchDelta)
                    pendingScrollDX += scaledDX
                    pendingScrollDY += scaledDY

                    if max(twoFingerScrollAccum, twoFingerPinchAccum) >= config.pinchActivationThreshold {
                        if twoFingerPinchAccum > twoFingerScrollAccum * 1.15 {
                            twoFingerMode = .pinch
                            pendingScrollDX = 0
                            pendingScrollDY = 0
                            output.magnifyEvents.append(MagnifyEvent(phase: .began, magnification: 0))
                        } else {
                            twoFingerMode = .scroll
                            emitPhasedScroll(
                                dx: pendingScrollDX,
                                dy: pendingScrollDY,
                                dt: dt,
                                output: &output
                            )
                            pendingScrollDX = 0
                            pendingScrollDY = 0
                            justFlushedPending = true
                        }
                    }
                }

                switch twoFingerMode {
                case .pinch:
                    if pinchDelta != 0 {
                        let magnification = (pinchDelta / 250.0) * config.pinchSensitivity
                        output.magnifyEvents.append(MagnifyEvent(phase: .changed, magnification: magnification))
                    }
                case .scroll:
                    if !justFlushedPending && (scaledDX != 0 || scaledDY != 0) {
                        emitPhasedScroll(dx: scaledDX, dy: scaledDY, dt: dt, output: &output)
                    }
                case .undecided:
                    break
                }
            }
        } else if activeCount == 1 {
            // Single-finger pointer movement with adaptive speed-based smoothing + stationary anchor deadzone
            let activeFinger = f0.isActive ? f0 : f1
            let rawX = Double(activeFinger.x)
            let rawY = Double(activeFinger.y)

            if filteredFingerID != activeFinger.trackingID || filteredFingerX == nil || filteredFingerY == nil {
                filteredFingerID = activeFinger.trackingID
                filteredFingerX = rawX
                filteredFingerY = rawY
                anchorX = rawX
                anchorY = rawY
                isMotionUnlocked = false
            } else if let prevFX = filteredFingerX, let prevFY = filteredFingerY {
                let rawJump = hypot(rawX - prevFX, rawY - prevFY)

                let newFX: Double
                let newFY: Double
                let deadzone: Double

                if config.stabilizationEnabled {
                    // Adaptive low-pass filter (1-Euro style): heavy smoothing at slow/resting speeds
                    // to kill 12-bit capacitive LSB chatter, ramping up to ~1.0 on fast swipes for zero lag.
                    // Supports extended range 0.0...2.0 (at 1.0 -> minAlpha ≈ 0.18; at 2.0 -> minAlpha ≈ 0.04).
                    let smoothingStrength = min(max(config.smoothing, 0.0), 2.0)
                    let minAlpha: Double
                    if smoothingStrength <= 1.0 {
                        minAlpha = 1.0 - smoothingStrength * 0.82
                    } else {
                        let extra = smoothingStrength - 1.0 // 0.0...1.0
                        minAlpha = 0.18 - extra * 0.14      // smoothly scales 0.18 -> 0.04
                    }
                    let speedRampThreshold = 14.0 + max(smoothingStrength - 1.0, 0.0) * 14.0
                    let speedNormalized = min(rawJump / speedRampThreshold, 1.0)
                    let alpha = minAlpha + (1.0 - minAlpha) * speedNormalized

                    newFX = prevFX + (rawX - prevFX) * alpha
                    newFY = prevFY + (rawY - prevFY) * alpha

                    let deadzoneScale = 1.0 + max(smoothingStrength - 1.0, 0.0) * 0.75
                    deadzone = max(config.jitterDeadzoneUnits * deadzoneScale, 0.0)
                } else {
                    newFX = rawX
                    newFY = rawY
                    deadzone = 0.0
                }

                filteredFingerX = newFX
                filteredFingerY = newFY

                // Stationary hysteresis anchor: keep cursor rock-steady when resting a thumb
                let distFromAnchor = hypot(newFX - anchorX, newFY - anchorY)

                if deadzone == 0.0 {
                    isMotionUnlocked = (distFromAnchor > 0)
                } else if !isMotionUnlocked {
                    if distFromAnchor > deadzone {
                        isMotionUnlocked = true
                        // Step smoothly from the edge of the deadzone so there is no initial jump
                        let scaleFromEdge = (distFromAnchor - deadzone) / distFromAnchor
                        anchorX = newFX - (newFX - anchorX) * scaleFromEdge
                        anchorY = newFY - (newFY - anchorY) * scaleFromEdge
                    }
                } else if rawJump < deadzone * 0.35 {
                    // Re-engage micro-anchor if finger comes back to a complete rest
                    isMotionUnlocked = false
                    anchorX = newFX
                    anchorY = newFY
                }

                if isMotionUnlocked {
                    let dx = newFX - anchorX
                    let dy = newFY - anchorY
                    anchorX = newFX
                    anchorY = newFY

                    let distance = hypot(dx, dy)
                    gestureTravelUnits += distance

                    if timestamp >= clickFreezeUntilTimestamp {
                        let speedFactor: Double
                        if config.accelerationEnabled {
                            // Smooth S-curve pointer acceleration (avoids abrupt step changes at low speed)
                            let normalizedSpeed = min(distance / 18.0, 2.5)
                            let curvedSpeed = normalizedSpeed * normalizedSpeed / (1.0 + normalizedSpeed)
                            speedFactor = 1.0 + config.acceleration * curvedSpeed
                        } else {
                            speedFactor = 1.0
                        }
                        let scale = config.sensitivity * speedFactor

                        output.moveDX += dx * scale
                        output.moveDY += dy * scale
                    }
                }
            }
        } else if activeCount == 0, let startTime = gestureStartTime {
            // All fingers lifted: check for tap-to-click
            let duration = timestamp - startTime
            if config.tapToClick &&
                !gestureHadPhysicalClick &&
                duration <= config.tapMaxDurationSeconds &&
                gestureTravelUnits <= config.tapMaxTravelUnits {
                if gesturePeakFingers == 1 {
                    output.taps.append(.left)
                } else if gesturePeakFingers >= 2 {
                    output.taps.append(.right)
                }
            }
            gestureStartTime = nil
            gesturePeakFingers = 0
            gestureTravelUnits = 0
            gestureHadPhysicalClick = false
        }

        prevFinger0 = f0
        prevFinger1 = f1
    }

    private func emitPhasedScroll(dx: Double, dy: Double, dt: Double, output: inout TrackpadOutput) {
        // Track smoothed 2D velocity for momentum scrolling
        let instVelX = dx / dt
        let instVelY = dy / dt
        let velAlpha = 0.35
        scrollVelX += (instVelX - scrollVelX) * velAlpha
        scrollVelY += (instVelY - scrollVelY) * velAlpha

        remainderScrollX += dx
        remainderScrollY += dy
        let intX = remainderScrollX.rounded(.towardZero)
        let intY = remainderScrollY.rounded(.towardZero)
        remainderScrollX -= intX
        remainderScrollY -= intY

        guard intX != 0 || intY != 0 else { return }

        let phase: ScrollPhase
        if !scrollHasEmittedBegan {
            scrollHasEmittedBegan = true
            phase = .began
        } else {
            phase = .changed
        }
        output.scrollEvents.append(ScrollEvent(phase: phase, momentumPhase: .none, dx: intX, dy: intY))
    }

    private func advanceMomentum(dt: Double, output: inout TrackpadOutput) {
        let friction = 5.5
        let decay = exp(-friction * dt)
        scrollVelX *= decay
        scrollVelY *= decay

        let speed = hypot(scrollVelX, scrollVelY)
        if speed < 15.0 {
            output.scrollEvents.append(ScrollEvent(phase: .none, momentumPhase: .end, dx: 0, dy: 0))
            momentumActive = false
            momentumJustBegan = false
            scrollVelX = 0
            scrollVelY = 0
            remainderScrollX = 0
            remainderScrollY = 0
            return
        }

        remainderScrollX += scrollVelX * dt
        remainderScrollY += scrollVelY * dt
        let intX = remainderScrollX.rounded(.towardZero)
        let intY = remainderScrollY.rounded(.towardZero)
        remainderScrollX -= intX
        remainderScrollY -= intY

        guard intX != 0 || intY != 0 else { return }

        let mPhase: MomentumPhase = momentumJustBegan ? .begin : .continue
        momentumJustBegan = false
        output.scrollEvents.append(ScrollEvent(phase: .none, momentumPhase: mPhase, dx: intX, dy: intY))
    }
}
