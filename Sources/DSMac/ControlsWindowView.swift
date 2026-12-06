import DS4Core
import InputMapper
import SwiftUI

private enum SettingsSection: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case trackpad = "Trackpad"
    case gyroscope = "Gyroscope"
    case buttons = "Buttons"
    case gameAndSystem = "Game & System"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .trackpad: return "hand.draw.fill"
        case .gyroscope: return "gyroscope"
        case .buttons: return "gamecontroller.fill"
        case .gameAndSystem: return "sparkles.tv.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .overview: return .blue
        case .trackpad: return .cyan
        case .gyroscope: return .purple
        case .buttons: return .indigo
        case .gameAndSystem: return .orange
        }
    }

    var subtitle: String {
        switch self {
        case .overview:
            return "Controller connection, active profile, and macOS permissions."
        case .trackpad:
            return "Configure pointer feel, 2D panning, momentum scrolling, and pinch zoom."
        case .gyroscope:
            return "Tune roll/pitch sensitivity, L2 activation threshold, and drift filtering."
        case .buttons:
            return "Assign clicks and macOS shortcuts to DualShock 4 triggers and buttons."
        case .gameAndSystem:
            return "Manage automatic fullscreen game pass-through and configuration files."
        }
    }
}

private enum ButtonActionPreset: String, CaseIterable, Identifiable {
    case none = "Unassigned"
    case leftClick = "Left Click"
    case rightClick = "Right Click"
    case middleClick = "Middle Click"
    case back = "Navigate Back (⌘[)"
    case forward = "Navigate Forward (⌘])"
    case missionControl = "Mission Control (⌃↑)"
    case space = "Space / Play-Pause"
    case escape = "Escape"
    case undo = "Undo (⌘Z)"

    var id: String { rawValue }

    var action: ButtonAction {
        switch self {
        case .none: return .none
        case .leftClick: return .mouseButton(.left)
        case .rightClick: return .mouseButton(.right)
        case .middleClick: return .mouseButton(.middle)
        case .back: return .key(keyCode: 33, modifiers: [.command])
        case .forward: return .key(keyCode: 30, modifiers: [.command])
        case .missionControl: return .key(keyCode: 126, modifiers: [.control])
        case .space: return .key(keyCode: 49, modifiers: [])
        case .escape: return .key(keyCode: 53, modifiers: [])
        case .undo: return .key(keyCode: 6, modifiers: [.command])
        }
    }

    static func from(action: ButtonAction) -> ButtonActionPreset {
        for preset in Self.allCases where preset.action == action {
            return preset
        }
        return .none
    }
}

struct RemoveSidebarToggleModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.toolbar(removing: .sidebarToggle)
        } else {
            content
        }
    }
}

struct ControlsWindowView: View {
    @ObservedObject var store: DS4ControllerStore
    @State private var selectedSection: SettingsSection = .overview
    @State private var linkGyroAxes: Bool = true

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            sidebar
                .navigationSplitViewColumnWidth(min: 205, ideal: 220, max: 250)
                .modifier(RemoveSidebarToggleModifier())
        } detail: {
            detailContent(for: selectedSection)
        }
        .navigationSplitViewStyle(.balanced)
        .background(SidebarToggleRemover())
        .frame(minWidth: 720, idealWidth: 760, minHeight: 500, idealHeight: 560)
        .onAppear {
            linkGyroAxes = abs(store.config.gyro.sensitivityX - store.config.gyro.sensitivityY) < 0.01
        }
    }

    @ViewBuilder
    private func detailContent(for section: SettingsSection) -> some View {
        detailBody(for: section)
            .navigationTitle("")
            .modifier(RemoveSidebarToggleModifier())
            .toolbar {
                detailToolbar(for: section)
            }
    }

    @ToolbarContentBuilder
    private func detailToolbar(for section: SettingsSection) -> some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: 21, height: 1)
                    Text(section.rawValue)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.primary)
                }
            }
            .sharedBackgroundVisibility(.hidden)

            ToolbarSpacer(.flexible)

            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 0) {
                    sectionToggle(for: section)
                    Color.clear.frame(width: 22, height: 1)
                }
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) {
                Text(section.rawValue)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
            }

            ToolbarItem(placement: .primaryAction) {
                sectionToggle(for: section)
            }
        }
    }

    private func subtitleHeaderSection(for section: SettingsSection) -> some View {
        Section {
            EmptyView()
        } header: {
            Text(section.subtitle)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    private func sectionToggle(for section: SettingsSection) -> some View {
        Toggle(section.rawValue, isOn: toggleBinding(for: section))
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
            .help(toggleHelp(for: section))
    }

    private var isGyroEnabled: Bool {
        store.config.gyro.enabled && store.config.gyro.mode != .off
    }

    private func toggleBinding(for section: SettingsSection) -> Binding<Bool> {
        switch section {
        case .overview:
            return $store.isMappingEnabled
        case .trackpad:
            return $store.config.trackpad.enabled
        case .gyroscope:
            return Binding(
                get: { store.config.gyro.enabled && store.config.gyro.mode != .off },
                set: { enabled in
                    store.config.gyro.enabled = enabled
                    if enabled && store.config.gyro.mode == .off {
                        store.config.gyro.mode = .l2
                    }
                }
            )
        case .buttons:
            return $store.config.buttons.enabled
        case .gameAndSystem:
            return $store.config.gameMode.enabled
        }
    }

    private func toggleHelp(for section: SettingsSection) -> String {
        switch section {
        case .overview:
            return store.isMappingEnabled ? "All controller mapping enabled" : "All controller mapping paused"
        case .trackpad:
            return store.config.trackpad.enabled ? "Trackpad enabled" : "Trackpad disabled"
        case .gyroscope:
            return isGyroEnabled ? "Gyroscope enabled" : "Gyroscope disabled"
        case .buttons:
            return store.config.buttons.enabled ? "Button bindings enabled" : "Button bindings disabled"
        case .gameAndSystem:
            return store.config.gameMode.enabled ? "Automatic Game Pass-Through enabled" : "Automatic Game Pass-Through disabled"
        }
    }

    private var sidebar: some View {
        List(selection: $selectedSection) {
            Section("Controls") {
                ForEach([SettingsSection.overview, .trackpad, .gyroscope, .buttons]) { section in
                    Label(section.rawValue, systemImage: section.icon)
                        .tag(section)
                }
            }

            Section("System") {
                Label(SettingsSection.gameAndSystem.rawValue, systemImage: SettingsSection.gameAndSystem.icon)
                    .tag(SettingsSection.gameAndSystem)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            sidebarStatusFooter
        }
    }

    private var sidebarStatusFooter: some View {
        let row = HStack(spacing: 9) {
            Circle()
                .fill(store.connectedDevice != nil ? (store.isMappingEnabled ? Color.green : Color.orange) : Color.secondary.opacity(0.45))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(store.connectedDevice?.productName ?? "No Controller")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                if let dev = store.connectedDevice {
                    Text("\(dev.transport.rawValue) • \(Int(store.packetRateHz.rounded())) Hz")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Waiting for USB or BT")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)

        return Group {
            if #available(macOS 26.0, *) {
                row.glassEffect(.regular, in: Capsule())
            } else {
                row
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private func detailBody(for section: SettingsSection) -> some View {
        switch section {
        case .overview:
            overviewForm
        case .trackpad:
            trackpadForm
        case .gyroscope:
            gyroForm
        case .buttons:
            buttonsForm
        case .gameAndSystem:
            gameAndSystemForm
        }
    }

    // MARK: - Overview

    private var overviewForm: some View {
        Form {
            subtitleHeaderSection(for: .overview)

            Section("Controller Status") {
                if let device = store.connectedDevice {
                    LabeledContent("Device") {
                        Text(device.productName)
                            .fontWeight(.medium)
                    }
                    LabeledContent("Connection") {
                        StatusPill(
                            text: device.transport.rawValue,
                            icon: device.transport == .bluetooth ? "wave.3.right" : "cable.connector",
                            tint: .blue
                        )
                    }
                    LabeledContent("Battery") {
                        if let battery = store.batteryPercent {
                            StatusPill(
                                text: store.isCharging ? "\(battery)% (Charging)" : "\(battery)%",
                                icon: store.isCharging ? "bolt.fill" : "battery.75",
                                tint: store.isCharging ? .green : .secondary
                            )
                        } else {
                            Text("—").foregroundStyle(.secondary)
                        }
                    }
                    LabeledContent("Polling Rate") {
                        ValueBadge(text: "\(Int(store.packetRateHz.rounded())) Hz")
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "gamecontroller")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("No DualShock 4 Connected")
                                .fontWeight(.medium)
                            Text("Plug in via USB or pair Wireless Controller in macOS Bluetooth Settings.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Active Input Profile") {
                Picker("Default Profile", selection: $store.config.mode) {
                    Text("Full Desktop (Trackpad + Gyro + Buttons)").tag(MappingProfileMode.full)
                    Text("Trackpad Only (Pass Buttons to Games)").tag(MappingProfileMode.trackpadOnly)
                }

                if let appName = store.autoTrackpadOnlyAppName {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundStyle(.indigo)
                        Text("Automatically switched to **Trackpad Only** because **\(appName)** is active.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("macOS Privacy Permissions") {
                permissionRow(
                    title: "Accessibility",
                    subtitle: "Required to move the cursor, click, scroll, and send shortcuts",
                    granted: store.permissionStatus.accessibilityGranted,
                    action: store.openAccessibilitySettings
                )
                permissionRow(
                    title: "Input Monitoring",
                    subtitle: "Required to read DualShock 4 USB & Bluetooth HID packets",
                    granted: store.permissionStatus.inputMonitoringGranted,
                    action: store.openInputMonitoringSettings
                )

                HStack {
                    Button("Prompt macOS Dialogs") {
                        store.refreshPermissions(prompt: true)
                    }
                    Button("Refresh Status") {
                        store.refreshPermissions(prompt: false)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func permissionRow(
        title: String,
        subtitle: String,
        granted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: granted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(granted ? .green : .orange)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.medium)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if granted {
                StatusPill(text: "Granted", tint: .green)
            } else {
                Button("Open Settings", action: action)
                    .controlSize(.small)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Trackpad

    private var trackpadForm: some View {
        Form {
            subtitleHeaderSection(for: .trackpad)

            Section("Pointer & Clicking") {
                QuantizedSliderRow(
                    title: "Pointer Speed",
                    subtitle: "Base cursor movement multiplier",
                    icon: "cursorarrow.motionlines",
                    value: $store.config.trackpad.sensitivity,
                    range: 0.2...2.5,
                    step: 0.05,
                    format: "%.2f",
                    unit: "x"
                )

                ToggleWithSliderRow(
                    title: "Pointer Acceleration",
                    subtitle: "Extra speed boost on fast finger swipes",
                    icon: "hare.fill",
                    isOn: $store.config.trackpad.accelerationEnabled,
                    sliderTitle: "Strength",
                    value: $store.config.trackpad.acceleration,
                    range: 0.05...1.5,
                    step: 0.05,
                    format: "%.2f"
                )

                ToggleWithSliderRow(
                    title: "Pointer Stabilization",
                    subtitle: "Filters micro-jitter at low speeds while keeping fast swipes snappy",
                    icon: "wand.and.stars",
                    isOn: $store.config.trackpad.stabilizationEnabled,
                    sliderTitle: "Strength",
                    value: $store.config.trackpad.smoothing,
                    range: 0.1...2.0,
                    step: 0.1,
                    format: "%.1f"
                )

                Toggle(isOn: $store.config.trackpad.tapToClick) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Tap to Click")
                        Text("1-finger tap for Left Click, 2-finger tap for Right Click")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("2D Panning & Scrolling") {
                QuantizedSliderRow(
                    title: "Scroll & Pan Speed",
                    subtitle: "2-finger horizontal and vertical scroll speed",
                    icon: "arrow.up.and.down.and.arrow.left.and.right",
                    value: $store.config.trackpad.scrollSensitivity,
                    range: 0.1...1.5,
                    step: 0.05,
                    format: "%.2f",
                    unit: "x"
                )

                Toggle("Natural Scrolling", isOn: $store.config.trackpad.naturalScrolling)

                Toggle(isOn: $store.config.trackpad.momentumScrolling) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Inertial Momentum")
                        Text("Continue coasting smoothly after lifting two fingers")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Pinch to Zoom") {
                Picker("Zoom Method", selection: $store.config.trackpad.pinchMode) {
                    Text("Native Trackpad Magnify").tag(PinchZoomMode.magnify)
                    Text("Keyboard Zoom (⌘+ / ⌘-)").tag(PinchZoomMode.keys)
                    Text("Disabled").tag(PinchZoomMode.off)
                }

                if store.config.trackpad.pinchMode != .off {
                    QuantizedSliderRow(
                        title: "Pinch Sensitivity",
                        icon: "arrow.up.left.and.arrow.down.right",
                        value: $store.config.trackpad.pinchSensitivity,
                        range: 0.2...3.0,
                        step: 0.1,
                        format: "%.1f",
                        unit: "x"
                    )
                }
            }
        }
        .formStyle(.grouped)
        .opacity(store.config.trackpad.enabled ? 1.0 : 0.55)
        .disabled(!store.config.trackpad.enabled)
    }

    // MARK: - Gyroscope

    private var gyroForm: some View {
        Form {
            subtitleHeaderSection(for: .gyroscope)

            Section("Activation") {
                Picker(
                    "Activation Mode",
                    selection: Binding(
                        get: { store.config.gyro.mode == .off ? .l2 : store.config.gyro.mode },
                        set: { store.config.gyro.mode = $0 }
                    )
                ) {
                    Text("Hold L2 Trigger").tag(GyroActivationMode.l2)
                    Text("Always Active").tag(GyroActivationMode.always)
                }
                .pickerStyle(.segmented)

                if store.config.gyro.mode == .l2 {
                    QuantizedSliderRow(
                        title: "L2 Pull Threshold",
                        subtitle: "How far L2 must be pressed (0–255) before gyro engages",
                        icon: "l2.rectangle.roundedtop.fill",
                        value: Binding(
                            get: { Double(store.config.gyro.l2Threshold) },
                            set: { store.config.gyro.l2Threshold = UInt8($0.rounded()) }
                        ),
                        range: 5...200,
                        step: 5,
                        format: "%.0f"
                    )
                }
            }

            Section("Sensitivity & Orientation") {
                Toggle(
                    "Link Horizontal & Vertical Speed",
                    isOn: Binding(
                        get: { linkGyroAxes },
                        set: { linked in
                            linkGyroAxes = linked
                            if linked {
                                store.config.gyro.sensitivityY = store.config.gyro.sensitivityX
                            }
                        }
                    )
                )

                if linkGyroAxes {
                    QuantizedSliderRow(
                        title: "Gyro Cursor Speed",
                        subtitle: "Roll controls X, Pitch controls Y",
                        icon: "dial.medium.fill",
                        value: Binding(
                            get: { store.config.gyro.sensitivityX },
                            set: { newVal in
                                store.config.gyro.sensitivityX = newVal
                                store.config.gyro.sensitivityY = newVal
                            }
                        ),
                        range: 1.0...30.0,
                        step: 0.5,
                        format: "%.1f",
                        unit: " px/°"
                    )
                } else {
                    QuantizedSliderRow(
                        title: "Horizontal Speed (Roll → X)",
                        icon: "arrow.left.and.right",
                        value: $store.config.gyro.sensitivityX,
                        range: 1.0...30.0,
                        step: 0.5,
                        format: "%.1f",
                        unit: " px/°"
                    )
                    QuantizedSliderRow(
                        title: "Vertical Speed (Pitch → Y)",
                        icon: "arrow.up.and.down",
                        value: $store.config.gyro.sensitivityY,
                        range: 1.0...30.0,
                        step: 0.5,
                        format: "%.1f",
                        unit: " px/°"
                    )
                }

                Toggle("Invert Horizontal (Roll)", isOn: $store.config.gyro.invertX)
                Toggle("Invert Vertical (Pitch)", isOn: $store.config.gyro.invertY)
            }

            Section("Signal Conditioning") {
                QuantizedSliderRow(
                    title: "Noise Deadzone",
                    subtitle: "Ignores tiny hand tremors below this angular speed",
                    icon: "waveform.path.ecg",
                    value: $store.config.gyro.deadzoneDegPerSec,
                    range: 0.0...6.0,
                    step: 0.1,
                    format: "%.1f",
                    unit: " °/s"
                )

                QuantizedSliderRow(
                    title: "Response Crispness",
                    subtitle: "Lower values smooth jitter; 1.00 gives raw zero-latency input",
                    icon: "bolt.horizontal.fill",
                    value: $store.config.gyro.smoothingAlpha,
                    range: 0.05...1.0,
                    step: 0.05,
                    format: "%.2f"
                )

                Toggle(isOn: $store.config.gyro.autoBiasEnabled) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Automatic Drift Calibration")
                        Text("Continuously zeroes gyro bias whenever the controller rests still")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .opacity(isGyroEnabled ? 1.0 : 0.55)
        .disabled(!isGyroEnabled)
    }

    // MARK: - Buttons

    private var buttonsForm: some View {
        Form {
            subtitleHeaderSection(for: .buttons)

            Section("Triggers & Bumpers") {
                buttonRow("R2 Trigger", symbol: "r2.rectangle.roundedtop.fill", action: $store.config.buttons.r2)
                buttonRow("L1 Bumper", symbol: "l1.rectangle.roundedbottom.fill", action: $store.config.buttons.l1)
                buttonRow("R1 Bumper", symbol: "r1.rectangle.roundedbottom.fill", action: $store.config.buttons.r1)
            }

            Section("Face Buttons") {
                buttonRow("Cross", symbol: "xmark.circle.fill", action: $store.config.buttons.cross)
                buttonRow("Circle", symbol: "circle.circle.fill", action: $store.config.buttons.circle)
            }

            Section("System Buttons") {
                buttonRow("Options", symbol: "capsule.fill", action: $store.config.buttons.options)
                buttonRow("Share", symbol: "square.and.arrow.up.fill", action: $store.config.buttons.share)
            }
        }
        .formStyle(.grouped)
        .opacity(store.config.buttons.enabled ? 1.0 : 0.55)
        .disabled(!store.config.buttons.enabled)
    }

    private func buttonRow(_ title: String, symbol: String, action: Binding<ButtonAction>) -> some View {
        Picker(selection: Binding(
            get: { ButtonActionPreset.from(action: action.wrappedValue) },
            set: { action.wrappedValue = $0.action }
        )) {
            ForEach(ButtonActionPreset.allCases) { preset in
                Text(preset.rawValue).tag(preset)
            }
        } label: {
            Label(title, systemImage: symbol)
        }
    }

    // MARK: - Game & System

    private var gameAndSystemForm: some View {
        Form {
            subtitleHeaderSection(for: .gameAndSystem)

            Section("Automatic Game / Fullscreen Pass-Through") {
                Toggle(isOn: $store.config.gameMode.autoTrackpadOnlyInFullscreen) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-Switch to Trackpad Only in Fullscreen")
                        Text("Releases button bindings and gyro whenever the active app is fullscreen so games receive clean controller inputs without overlap.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let appName = store.autoTrackpadOnlyAppName {
                    HStack {
                        StatusPill(text: "Currently Active: \(appName)", icon: "sparkles", tint: .indigo)
                        Spacer()
                    }
                }
            }
            .opacity(store.config.gameMode.enabled ? 1.0 : 0.55)
            .disabled(!store.config.gameMode.enabled)

            Section("Windowed App Rules (Always Trackpad-Only)") {
                HStack {
                    Text("Force Trackpad-Only for specific windowed apps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        let apps = store.runningRegularApps()
                        if apps.isEmpty {
                            Text("No regular apps detected")
                        } else {
                            ForEach(apps) { app in
                                Button("\(app.name) (\(app.bundleID))") {
                                    store.addCustomApp(identifier: app.bundleID)
                                }
                            }
                        }
                    } label: {
                        Label("Add Running App", systemImage: "plus")
                    }
                    .controlSize(.small)
                }

                if store.config.gameMode.customAppIdentifiers.isEmpty {
                    Text("No custom windowed app rules added.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(store.config.gameMode.customAppIdentifiers, id: \.self) { identifier in
                        HStack {
                            Image(systemName: "app.badge.checkmark")
                                .foregroundStyle(.secondary)
                            Text(identifier)
                                .font(.system(size: 12, design: .monospaced))
                                .lineLimit(1)
                            Spacer()
                            Button(role: .destructive) {
                                store.removeCustomApp(identifier: identifier)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.red.opacity(0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .opacity(store.config.gameMode.enabled ? 1.0 : 0.55)
            .disabled(!store.config.gameMode.enabled)

            Section("Advanced HID & Configuration") {
                Toggle(isOn: $store.config.seizeDevice) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Exclusive HID Seizure in Desktop Mode")
                        Text("Hides raw DualShock 4 events from background browsers/apps during desktop use. Automatically released in Trackpad-Only mode.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack {
                    Button {
                        store.revealConfigInFinder()
                    } label: {
                        Label("Show config.json in Finder", systemImage: "folder")
                    }

                    Spacer()

                    Button("Reset All Settings", role: .destructive) {
                        store.resetToDefaults()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
