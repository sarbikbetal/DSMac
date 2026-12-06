import AppKit
import DS4Core
import Foundation
import InputMapper

struct RunningAppSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let bundleID: String
}

@MainActor
final class DS4ControllerStore: ObservableObject {
    @Published var config: MappingConfig {
        didSet {
            engine.config = config
            if !config.gyro.enabled || config.gyro.mode == .off {
                isGyroActiveNow = false
            }
            saveConfig()
            evaluateFrontmostApplication()
            syncHIDSeizureState()
        }
    }

    @Published var isMappingEnabled: Bool = true {
        didSet {
            if !isMappingEnabled {
                engine.reset()
                isGyroActiveNow = false
            }
        }
    }

    @Published private(set) var connectedDevice: DS4DeviceInfo?
    @Published private(set) var batteryPercent: Int?
    @Published private(set) var isCharging: Bool = false
    @Published private(set) var packetRateHz: Double = 0
    @Published private(set) var activeTouchCount: Int = 0
    @Published private(set) var isGyroActiveNow: Bool = false
    @Published private(set) var permissionStatus: PermissionStatus
    @Published private(set) var lastError: String?
    @Published private(set) var autoTrackpadOnlyAppName: String?

    var effectiveMode: MappingProfileMode {
        engine.effectiveMode
    }

    private let emitter = CGEventEmitter()
    private let engine: MappingEngine
    private var hidManager: DS4HIDManager?
    private var currentHIDSeized: Bool = false
    private var workspaceObservers: [NSObjectProtocol] = []
    private var fullscreenPollTimer: Timer?

    private var packetCount = 0
    private var rateWindowStart = ProcessInfo.processInfo.systemUptime
    private var lastTelemetryUIUpdate: Double = 0

    let configURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        let dir = appSupport.appendingPathComponent("DSMac", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("config.json")
        self.configURL = url

        let loadedConfig = (try? MappingConfig.load(from: url)) ?? MappingConfig()
        self.config = loadedConfig
        self.engine = MappingEngine(config: loadedConfig, sink: emitter)
        self.permissionStatus = PermissionsChecker.status(prompt: false)

        observeFrontmostApplication()
        evaluateFrontmostApplication()
        startHID()
    }

    private func desiredSeizeState() -> Bool {
        // Never seize the HID device while in trackpadOnly / Game Mode so games receive raw controller inputs
        config.seizeDevice && engine.effectiveMode == .full
    }

    private func syncHIDSeizureState() {
        let desired = desiredSeizeState()
        if desired != currentHIDSeized {
            startHID()
        }
    }

    func startHID() {
        stopHID()
        let shouldSeize = desiredSeizeState()
        currentHIDSeized = shouldSeize
        let manager = DS4HIDManager(seizeDevice: shouldSeize)

        manager.onConnect = { [weak self] info in
            Task { @MainActor in
                self?.connectedDevice = info
                self?.lastError = nil
            }
        }

        manager.onDisconnect = { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.connectedDevice = nil
                self.batteryPercent = nil
                self.isCharging = false
                self.packetRateHz = 0
                self.activeTouchCount = 0
                self.isGyroActiveNow = false
                self.engine.reset()
            }
        }

        manager.onState = { [weak self] state in
            // DS4HIDManager runs on CFRunLoopGetMain() -> safe to assume MainActor isolation
            MainActor.assumeIsolated {
                self?.handleState(state)
            }
        }

        do {
            try manager.start()
            self.hidManager = manager
            self.lastError = nil
        } catch {
            self.lastError = error.localizedDescription
        }
    }

    func stopHID() {
        engine.reset()
        hidManager?.stop()
        hidManager = nil
    }

    func shutdown() {
        fullscreenPollTimer?.invalidate()
        fullscreenPollTimer = nil
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()
        stopHID()
    }

    func refreshPermissions(prompt: Bool = false) {
        permissionStatus = PermissionsChecker.status(prompt: prompt)
        if permissionStatus.inputMonitoringGranted && hidManager == nil {
            startHID()
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func resetToDefaults() {
        config = MappingConfig()
    }

    func revealConfigInFinder() {
        saveConfig()
        NSWorkspace.shared.activateFileViewerSelecting([configURL])
    }

    func runningRegularApps() -> [RunningAppSummary] {
        let ownBundleID = Bundle.main.bundleIdentifier
        var seen: Set<String> = []
        var result: [RunningAppSummary] = []

        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  let name = app.localizedName, !name.isEmpty else { continue }
            let bundleID = app.bundleIdentifier ?? name
            guard bundleID != ownBundleID, !seen.contains(bundleID) else { continue }
            seen.insert(bundleID)
            result.append(RunningAppSummary(id: bundleID, name: name, bundleID: bundleID))
        }

        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func addCustomApp(identifier: String) {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !config.gameMode.customAppIdentifiers.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            config.gameMode.customAppIdentifiers.append(trimmed)
        }
    }

    func removeCustomApp(identifier: String) {
        config.gameMode.customAppIdentifiers.removeAll { $0 == identifier }
    }

    private func observeFrontmostApplication() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [NSNotification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
        ]
        workspaceObservers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.evaluateFrontmostApplication()
                }
            }
        }

        // Lightweight 1s check catches apps that transition to/from fullscreen without switching spaces
        fullscreenPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.evaluateFrontmostApplication()
            }
        }
    }

    private func evaluateFrontmostApplication() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication else {
            autoTrackpadOnlyAppName = nil
            engine.effectiveModeOverride = nil
            syncHIDSeizureState()
            return
        }

        if GameAppDetector.shouldUseTrackpadOnly(for: frontmost, config: config.gameMode) {
            autoTrackpadOnlyAppName = frontmost.localizedName ?? frontmost.bundleIdentifier ?? "Fullscreen App"
            engine.effectiveModeOverride = .trackpadOnly
        } else {
            autoTrackpadOnlyAppName = nil
            engine.effectiveModeOverride = nil
        }

        if engine.effectiveMode == .trackpadOnly {
            isGyroActiveNow = false
        }
        syncHIDSeizureState()
    }

    private func saveConfig() {
        try? config.save(to: configURL)
    }

    private func handleState(_ state: DS4State) {
        if isMappingEnabled {
            engine.process(state: state)
        }

        packetCount += 1
        let now = state.hostTimestampSeconds
        let elapsed = now - rateWindowStart
        if elapsed >= 1.0 {
            packetRateHz = Double(packetCount) / elapsed
            packetCount = 0
            rateWindowStart = now
        }

        // Throttle SwiftUI state updates to ~10 Hz so background CPU stays minimal
        guard now - lastTelemetryUIUpdate >= 0.1 else { return }
        lastTelemetryUIUpdate = now

        let level = min(Int(state.batteryLevel) * 10, 100)
        if batteryPercent != level {
            batteryPercent = level
        }
        if isCharging != state.isCharging {
            isCharging = state.isCharging
        }

        let touches = state.latestTouch?.activeCount ?? 0
        if activeTouchCount != touches {
            activeTouchCount = touches
        }

        let gyroNow = isMappingEnabled && engine.effectiveMode == .full && engine.gyroProcessor.isGyroActive(for: state)
        if isGyroActiveNow != gyroNow {
            isGyroActiveNow = gyroNow
        }
    }
}
