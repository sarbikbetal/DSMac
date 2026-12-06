import Foundation

public enum GyroActivationMode: String, Codable, Sendable, CaseIterable {
    case l2
    case always
    case off
}

public enum MouseButton: String, Codable, Sendable, Equatable {
    case left
    case right
    case middle
}

public enum KeyModifier: String, Codable, Sendable, Equatable {
    case command
    case shift
    case option
    case control
    case function
}

public enum ButtonAction: Codable, Sendable, Equatable {
    case none
    case mouseButton(MouseButton)
    case key(keyCode: UInt16, modifiers: [KeyModifier])
}

public enum PinchZoomMode: String, Codable, Sendable, CaseIterable {
    case magnify
    case keys
    case off
}

public struct TrackpadConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var sensitivity: Double
    public var accelerationEnabled: Bool
    public var acceleration: Double
    public var stabilizationEnabled: Bool
    public var jitterDeadzoneUnits: Double
    public var smoothing: Double
    public var scrollSensitivity: Double
    public var naturalScrolling: Bool
    public var momentumScrolling: Bool
    public var tapToClick: Bool
    public var tapMaxDurationSeconds: Double
    public var tapMaxTravelUnits: Double
    public var rightClickSplitX: UInt16
    public var pinchMode: PinchZoomMode
    public var pinchSensitivity: Double
    public var pinchActivationThreshold: Double

    public init(
        enabled: Bool = true,
        sensitivity: Double = 0.85,
        accelerationEnabled: Bool = true,
        acceleration: Double = 0.35,
        stabilizationEnabled: Bool = true,
        jitterDeadzoneUnits: Double = 1.6,
        smoothing: Double = 1.0,
        scrollSensitivity: Double = 0.35,
        naturalScrolling: Bool = true,
        momentumScrolling: Bool = true,
        tapToClick: Bool = true,
        tapMaxDurationSeconds: Double = 0.22,
        tapMaxTravelUnits: Double = 35.0,
        rightClickSplitX: UInt16 = 1280,
        pinchMode: PinchZoomMode = .magnify,
        pinchSensitivity: Double = 1.0,
        pinchActivationThreshold: Double = 20.0
    ) {
        self.enabled = enabled
        self.sensitivity = sensitivity
        self.accelerationEnabled = accelerationEnabled
        self.acceleration = acceleration
        self.stabilizationEnabled = stabilizationEnabled
        self.jitterDeadzoneUnits = jitterDeadzoneUnits
        self.smoothing = smoothing
        self.scrollSensitivity = scrollSensitivity
        self.naturalScrolling = naturalScrolling
        self.momentumScrolling = momentumScrolling
        self.tapToClick = tapToClick
        self.tapMaxDurationSeconds = tapMaxDurationSeconds
        self.tapMaxTravelUnits = tapMaxTravelUnits
        self.rightClickSplitX = rightClickSplitX
        self.pinchMode = pinchMode
        self.pinchSensitivity = pinchSensitivity
        self.pinchActivationThreshold = pinchActivationThreshold
    }

    enum CodingKeys: String, CodingKey {
        case enabled, sensitivity, accelerationEnabled, acceleration
        case stabilizationEnabled, jitterDeadzoneUnits, smoothing
        case scrollSensitivity, naturalScrolling, momentumScrolling
        case tapToClick, tapMaxDurationSeconds, tapMaxTravelUnits, rightClickSplitX
        case pinchMode, pinchSensitivity, pinchActivationThreshold
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        self.sensitivity = try container.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 0.85
        self.accelerationEnabled = try container.decodeIfPresent(Bool.self, forKey: .accelerationEnabled) ?? true
        self.acceleration = try container.decodeIfPresent(Double.self, forKey: .acceleration) ?? 0.35
        self.stabilizationEnabled = try container.decodeIfPresent(Bool.self, forKey: .stabilizationEnabled) ?? true
        self.jitterDeadzoneUnits = try container.decodeIfPresent(Double.self, forKey: .jitterDeadzoneUnits) ?? 1.6
        self.smoothing = try container.decodeIfPresent(Double.self, forKey: .smoothing) ?? 1.0
        self.scrollSensitivity = try container.decodeIfPresent(Double.self, forKey: .scrollSensitivity) ?? 0.35
        self.naturalScrolling = try container.decodeIfPresent(Bool.self, forKey: .naturalScrolling) ?? true
        self.momentumScrolling = try container.decodeIfPresent(Bool.self, forKey: .momentumScrolling) ?? true
        self.tapToClick = try container.decodeIfPresent(Bool.self, forKey: .tapToClick) ?? true
        self.tapMaxDurationSeconds = try container.decodeIfPresent(Double.self, forKey: .tapMaxDurationSeconds) ?? 0.22
        self.tapMaxTravelUnits = try container.decodeIfPresent(Double.self, forKey: .tapMaxTravelUnits) ?? 35.0
        self.rightClickSplitX = try container.decodeIfPresent(UInt16.self, forKey: .rightClickSplitX) ?? 1280
        self.pinchMode = try container.decodeIfPresent(PinchZoomMode.self, forKey: .pinchMode) ?? .magnify
        self.pinchSensitivity = try container.decodeIfPresent(Double.self, forKey: .pinchSensitivity) ?? 1.0
        self.pinchActivationThreshold = try container.decodeIfPresent(Double.self, forKey: .pinchActivationThreshold) ?? 20.0
    }
}

public struct GyroConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var mode: GyroActivationMode
    public var sensitivityX: Double
    public var sensitivityY: Double
    public var invertX: Bool
    public var invertY: Bool
    public var deadzoneDegPerSec: Double
    public var smoothingAlpha: Double
    public var l2Threshold: UInt8
    public var autoBiasEnabled: Bool

    public init(
        enabled: Bool = true,
        mode: GyroActivationMode = .l2,
        sensitivityX: Double = 10.0,
        sensitivityY: Double = 10.0,
        invertX: Bool = false,
        invertY: Bool = false,
        deadzoneDegPerSec: Double = 1.5,
        smoothingAlpha: Double = 0.35,
        l2Threshold: UInt8 = 30,
        autoBiasEnabled: Bool = true
    ) {
        self.enabled = enabled
        self.mode = mode
        self.sensitivityX = sensitivityX
        self.sensitivityY = sensitivityY
        self.invertX = invertX
        self.invertY = invertY
        self.deadzoneDegPerSec = deadzoneDegPerSec
        self.smoothingAlpha = smoothingAlpha
        self.l2Threshold = l2Threshold
        self.autoBiasEnabled = autoBiasEnabled
    }

    enum CodingKeys: String, CodingKey {
        case enabled, mode, sensitivityX, sensitivityY
        case invertX, invertY, deadzoneDegPerSec, smoothingAlpha
        case l2Threshold, autoBiasEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        self.mode = try container.decodeIfPresent(GyroActivationMode.self, forKey: .mode) ?? .l2
        self.sensitivityX = try container.decodeIfPresent(Double.self, forKey: .sensitivityX) ?? 10.0
        self.sensitivityY = try container.decodeIfPresent(Double.self, forKey: .sensitivityY) ?? 10.0
        self.invertX = try container.decodeIfPresent(Bool.self, forKey: .invertX) ?? false
        self.invertY = try container.decodeIfPresent(Bool.self, forKey: .invertY) ?? false
        self.deadzoneDegPerSec = try container.decodeIfPresent(Double.self, forKey: .deadzoneDegPerSec) ?? 1.5
        self.smoothingAlpha = try container.decodeIfPresent(Double.self, forKey: .smoothingAlpha) ?? 0.35
        self.l2Threshold = try container.decodeIfPresent(UInt8.self, forKey: .l2Threshold) ?? 30
        self.autoBiasEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoBiasEnabled) ?? true
    }
}

public struct ButtonBindingsConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var r2Threshold: UInt8
    public var r2: ButtonAction
    public var cross: ButtonAction
    public var circle: ButtonAction
    public var l1: ButtonAction
    public var r1: ButtonAction
    public var options: ButtonAction
    public var share: ButtonAction

    public init(
        enabled: Bool = true,
        r2Threshold: UInt8 = 40,
        r2: ButtonAction = .mouseButton(.left),
        cross: ButtonAction = .mouseButton(.left),
        circle: ButtonAction = .mouseButton(.right),
        // Cmd+[ (keyCode 33) and Cmd+] (keyCode 30) for macOS Back / Forward
        l1: ButtonAction = .key(keyCode: 33, modifiers: [.command]),
        r1: ButtonAction = .key(keyCode: 30, modifiers: [.command]),
        // Ctrl+Up (keyCode 126) for Mission Control
        options: ButtonAction = .key(keyCode: 126, modifiers: [.control]),
        share: ButtonAction = .none
    ) {
        self.enabled = enabled
        self.r2Threshold = r2Threshold
        self.r2 = r2
        self.cross = cross
        self.circle = circle
        self.l1 = l1
        self.r1 = r1
        self.options = options
        self.share = share
    }

    enum CodingKeys: String, CodingKey {
        case enabled, r2Threshold, r2, cross, circle, l1, r1, options, share
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        self.r2Threshold = try container.decodeIfPresent(UInt8.self, forKey: .r2Threshold) ?? 40
        self.r2 = try container.decodeIfPresent(ButtonAction.self, forKey: .r2) ?? .mouseButton(.left)
        self.cross = try container.decodeIfPresent(ButtonAction.self, forKey: .cross) ?? .mouseButton(.left)
        self.circle = try container.decodeIfPresent(ButtonAction.self, forKey: .circle) ?? .mouseButton(.right)
        self.l1 = try container.decodeIfPresent(ButtonAction.self, forKey: .l1) ?? .key(keyCode: 33, modifiers: [.command])
        self.r1 = try container.decodeIfPresent(ButtonAction.self, forKey: .r1) ?? .key(keyCode: 30, modifiers: [.command])
        self.options = try container.decodeIfPresent(ButtonAction.self, forKey: .options) ?? .key(keyCode: 126, modifiers: [.control])
        self.share = try container.decodeIfPresent(ButtonAction.self, forKey: .share) ?? .none
    }
}

public enum MappingProfileMode: String, Codable, Sendable, CaseIterable {
    case full
    case trackpadOnly
}

public struct GameModeConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var autoTrackpadOnlyInFullscreen: Bool
    public var customAppIdentifiers: [String]

    public init(
        enabled: Bool = true,
        autoTrackpadOnlyInFullscreen: Bool = true,
        customAppIdentifiers: [String] = []
    ) {
        self.enabled = enabled
        self.autoTrackpadOnlyInFullscreen = autoTrackpadOnlyInFullscreen
        self.customAppIdentifiers = customAppIdentifiers
    }

    enum CodingKeys: String, CodingKey {
        case enabled
        case autoTrackpadOnlyInFullscreen
        case customAppIdentifiers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        self.autoTrackpadOnlyInFullscreen = try container.decodeIfPresent(Bool.self, forKey: .autoTrackpadOnlyInFullscreen) ?? true
        self.customAppIdentifiers = try container.decodeIfPresent([String].self, forKey: .customAppIdentifiers) ?? []
    }
}

public struct MappingConfig: Codable, Sendable, Equatable {
    public var mode: MappingProfileMode
    public var gameMode: GameModeConfig
    public var trackpad: TrackpadConfig
    public var gyro: GyroConfig
    public var buttons: ButtonBindingsConfig
    public var seizeDevice: Bool

    public init(
        mode: MappingProfileMode = .full,
        gameMode: GameModeConfig = GameModeConfig(),
        trackpad: TrackpadConfig = TrackpadConfig(),
        gyro: GyroConfig = GyroConfig(),
        buttons: ButtonBindingsConfig = ButtonBindingsConfig(),
        seizeDevice: Bool = false
    ) {
        self.mode = mode
        self.gameMode = gameMode
        self.trackpad = trackpad
        self.gyro = gyro
        self.buttons = buttons
        self.seizeDevice = seizeDevice
    }

    enum CodingKeys: String, CodingKey {
        case mode, gameMode, trackpad, gyro, buttons, seizeDevice
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.mode = try container.decodeIfPresent(MappingProfileMode.self, forKey: .mode) ?? .full
        self.gameMode = try container.decodeIfPresent(GameModeConfig.self, forKey: .gameMode) ?? GameModeConfig()
        self.trackpad = try container.decodeIfPresent(TrackpadConfig.self, forKey: .trackpad) ?? TrackpadConfig()
        self.gyro = try container.decodeIfPresent(GyroConfig.self, forKey: .gyro) ?? GyroConfig()
        self.buttons = try container.decodeIfPresent(ButtonBindingsConfig.self, forKey: .buttons) ?? ButtonBindingsConfig()
        self.seizeDevice = try container.decodeIfPresent(Bool.self, forKey: .seizeDevice) ?? false
    }

    public static func load(from url: URL) throws -> MappingConfig {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(MappingConfig.self, from: data)
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }
}
