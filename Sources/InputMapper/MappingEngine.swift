import DS4Core
import Foundation

public final class MappingEngine {
    public var config: MappingConfig {
        didSet {
            trackpadProcessor.config = config.trackpad
            gyroProcessor.config = config.gyro

            if oldValue.trackpad.enabled && !config.trackpad.enabled {
                if let held = trackpadProcessor.heldPhysicalButton {
                    sink.setMouseButton(held, down: false)
                }
                trackpadProcessor.reset()
            }

            if (oldValue.gyro.enabled && !config.gyro.enabled) ||
                (oldValue.gyro.mode != .off && config.gyro.mode == .off) {
                gyroProcessor.reset()
            }

            if oldValue.buttons.enabled && !config.buttons.enabled {
                releaseButtonBindings()
            }

            if effectiveModeOverride == nil {
                applyModeTransition(to: config.mode)
            }
        }
    }

    /// Optional runtime override (e.g., auto-detected Game Mode) that takes precedence over `config.mode`.
    public var effectiveModeOverride: MappingProfileMode? {
        didSet {
            applyModeTransition(to: effectiveMode)
        }
    }

    public var effectiveMode: MappingProfileMode {
        effectiveModeOverride ?? config.mode
    }

    public let sink: InputEventSink
    public let trackpadProcessor: TrackpadProcessor
    public let gyroProcessor: GyroProcessor

    private var lastTimestamp: Double?
    private var previousButtonStates: [String: Bool] = [:]
    private var activeAppliedMode: MappingProfileMode

    public init(config: MappingConfig = MappingConfig(), sink: InputEventSink) {
        self.config = config
        self.sink = sink
        self.trackpadProcessor = TrackpadProcessor(config: config.trackpad)
        self.gyroProcessor = GyroProcessor(config: config.gyro)
        self.activeAppliedMode = config.mode
    }

    private func applyModeTransition(to newMode: MappingProfileMode) {
        guard newMode != activeAppliedMode else { return }
        activeAppliedMode = newMode
        if newMode == .trackpadOnly {
            releaseButtonBindings()
            gyroProcessor.reset()
        }
    }

    private func releaseButtonBindings() {
        let bindings: [(String, ButtonAction)] = [
            ("r2", config.buttons.r2),
            ("cross", config.buttons.cross),
            ("circle", config.buttons.circle),
            ("l1", config.buttons.l1),
            ("r1", config.buttons.r1),
            ("options", config.buttons.options),
            ("share", config.buttons.share),
        ]
        for (id, action) in bindings where previousButtonStates[id] == true {
            previousButtonStates[id] = false
            switch action {
            case .none:
                break
            case .mouseButton(let button):
                sink.setMouseButton(button, down: false)
            case .key(let keyCode, let modifiers):
                sink.setKey(keyCode: keyCode, modifiers: modifiers, down: false)
            }
        }
    }

    public func reset() {
        lastTimestamp = nil
        previousButtonStates.removeAll()
        trackpadProcessor.reset()
        gyroProcessor.reset()
        sink.releaseAll()
    }

    public func process(state: DS4State) {
        let dt: Double
        if let prev = lastTimestamp {
            dt = max(state.hostTimestampSeconds - prev, 0.0005)
        } else {
            dt = 0.004
        }
        lastTimestamp = state.hostTimestampSeconds

        let trackpadOut = trackpadProcessor.process(state: state)
        let isFullMode = (effectiveMode == .full)
        let gyroOut = isFullMode
            ? gyroProcessor.process(state: state, dt: dt)
            : GyroOutput(isActive: false, moveDX: 0, moveDY: 0)

        // 1. Physical touchpad click down/up
        if let physical = trackpadOut.physicalButtonChange {
            sink.setMouseButton(physical.button, down: physical.down)
        }

        // 2. Combined cursor movement (trackpad + gyro in full mode; trackpad only in game mode)
        let totalDX = trackpadOut.moveDX + gyroOut.moveDX
        let totalDY = trackpadOut.moveDY + gyroOut.moveDY
        if totalDX != 0 || totalDY != 0 {
            sink.moveMouse(dx: totalDX, dy: totalDY)
        }

        // 3. Two-finger 2D pan/scroll & pinch-to-zoom
        for scrollEvent in trackpadOut.scrollEvents {
            sink.scroll(scrollEvent)
        }
        for mag in trackpadOut.magnifyEvents {
            sink.magnify(phase: mag.phase, magnification: mag.magnification, mode: config.trackpad.pinchMode)
        }

        // 4. Tap-to-click
        for tap in trackpadOut.taps {
            sink.clickMouse(tap)
        }

        // 5. Configurable button bindings (disabled in trackpadOnly / Game Mode or when buttons are disabled)
        guard isFullMode && config.buttons.enabled else { return }
        processButtonBinding(
            id: "r2",
            pressed: state.r2Trigger >= config.buttons.r2Threshold,
            action: config.buttons.r2
        )
        processButtonBinding(
            id: "cross",
            pressed: state.buttons.contains(.cross),
            action: config.buttons.cross
        )
        processButtonBinding(
            id: "circle",
            pressed: state.buttons.contains(.circle),
            action: config.buttons.circle
        )
        processButtonBinding(
            id: "l1",
            pressed: state.buttons.contains(.l1),
            action: config.buttons.l1
        )
        processButtonBinding(
            id: "r1",
            pressed: state.buttons.contains(.r1),
            action: config.buttons.r1
        )
        processButtonBinding(
            id: "options",
            pressed: state.buttons.contains(.options),
            action: config.buttons.options
        )
        processButtonBinding(
            id: "share",
            pressed: state.buttons.contains(.share),
            action: config.buttons.share
        )
    }

    private func processButtonBinding(id: String, pressed: Bool, action: ButtonAction) {
        let wasPressed = previousButtonStates[id] ?? false
        guard pressed != wasPressed else { return }
        previousButtonStates[id] = pressed

        switch action {
        case .none:
            break
        case .mouseButton(let button):
            sink.setMouseButton(button, down: pressed)
        case .key(let keyCode, let modifiers):
            sink.setKey(keyCode: keyCode, modifiers: modifiers, down: pressed)
        }
    }
}
