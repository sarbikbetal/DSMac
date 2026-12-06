import DS4Core
import Foundation

public struct GyroOutput: Sendable, Equatable {
    public let isActive: Bool
    public let moveDX: Double
    public let moveDY: Double

    public init(isActive: Bool, moveDX: Double, moveDY: Double) {
        self.isActive = isActive
        self.moveDX = moveDX
        self.moveDY = moveDY
    }
}

public final class GyroProcessor {
    public var config: GyroConfig

    private var smoothedPitch: Double = 0
    private var smoothedYaw: Double = 0
    private var smoothedRoll: Double = 0

    private var remainderX: Double = 0
    private var remainderY: Double = 0

    // Dynamic stationary bias estimation to cancel slow thermal drift
    private var autoPitchBias: Double = 0
    private var autoYawBias: Double = 0
    private var autoRollBias: Double = 0
    private var stationaryDuration: Double = 0

    private var wasActive: Bool = false

    public init(config: GyroConfig = GyroConfig()) {
        self.config = config
    }

    public func reset() {
        smoothedPitch = 0
        smoothedYaw = 0
        smoothedRoll = 0
        remainderX = 0
        remainderY = 0
        stationaryDuration = 0
        wasActive = false
    }

    public func isGyroActive(for state: DS4State) -> Bool {
        guard config.enabled else { return false }
        switch config.mode {
        case .off:
            return false
        case .always:
            return true
        case .l2:
            return state.l2Trigger >= config.l2Threshold
        }
    }

    public func process(state: DS4State, dt: Double) -> GyroOutput {
        // Clamp dt to protect against pauses or first-packet spikes
        let clampedDT = min(max(dt, 0.0005), 0.05)

        let rawPitch = state.imu.gyroPitchDegPerSec
        let rawYaw = state.imu.gyroYawDegPerSec
        let rawRoll = state.imu.gyroRollDegPerSec

        // Update stationary drift bias when controller is resting still
        if config.autoBiasEnabled {
            let speed = sqrt(rawPitch * rawPitch + rawYaw * rawYaw + rawRoll * rawRoll)
            if speed < 2.5 {
                stationaryDuration += clampedDT
                if stationaryDuration >= 0.4 {
                    let rate = min(clampedDT * 2.0, 0.05)
                    autoPitchBias += (rawPitch - autoPitchBias) * rate
                    autoYawBias += (rawYaw - autoYawBias) * rate
                    autoRollBias += (rawRoll - autoRollBias) * rate
                }
            } else {
                stationaryDuration = 0
            }
        }

        let active = isGyroActive(for: state)
        guard active else {
            if wasActive {
                smoothedPitch = 0
                smoothedYaw = 0
                smoothedRoll = 0
                remainderX = 0
                remainderY = 0
                wasActive = false
            }
            return GyroOutput(isActive: false, moveDX: 0, moveDY: 0)
        }
        wasActive = true

        let pitch = rawPitch - autoPitchBias
        let yaw = rawYaw - autoYawBias
        let roll = rawRoll - autoRollBias

        let alpha = min(max(config.smoothingAlpha, 0.05), 1.0)
        smoothedPitch += (pitch - smoothedPitch) * alpha
        smoothedYaw += (yaw - smoothedYaw) * alpha
        smoothedRoll += (roll - smoothedRoll) * alpha

        // Map roll to horizontal (X) and pitch to vertical (Y)
        let gatedRoll = applySoftDeadzone(smoothedRoll, deadzone: config.deadzoneDegPerSec)
        let gatedPitch = applySoftDeadzone(smoothedPitch, deadzone: config.deadzoneDegPerSec)

        // DS4 axes: +roll = tilt left (-X), +pitch = tilt up (-Y in screen coords)
        let xSign = config.invertX ? 1.0 : -1.0
        let deltaX = xSign * gatedRoll * clampedDT * config.sensitivityX
        let ySign = config.invertY ? 1.0 : -1.0
        let deltaY = ySign * gatedPitch * clampedDT * config.sensitivityY

        remainderX += deltaX
        remainderY += deltaY

        let intX = remainderX.rounded(.towardZero)
        let intY = remainderY.rounded(.towardZero)
        remainderX -= intX
        remainderY -= intY

        return GyroOutput(isActive: true, moveDX: intX, moveDY: intY)
    }

    @inline(__always)
    private func applySoftDeadzone(_ value: Double, deadzone: Double) -> Double {
        let absVal = abs(value)
        guard absVal > deadzone else { return 0 }
        return (value > 0 ? 1.0 : -1.0) * (absVal - deadzone)
    }
}
