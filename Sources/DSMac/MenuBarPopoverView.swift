import AppKit
import DS4Core
import InputMapper
import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var store: DS4ControllerStore
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @State private var popoverWindow: NSWindow?

    private var isTrackpadOnlyEffective: Bool {
        store.effectiveMode == .trackpadOnly
    }

    var body: some View {
        VStack(spacing: 10) {
            deviceStatusCard

            if !store.permissionStatus.allGranted {
                permissionsBanner
            }

            if let error = store.lastError {
                PopoverCard {
                    Label(error, systemImage: "exclamationmark.octagon.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            modeAndSensitivityCard
                .opacity(store.isMappingEnabled ? 1.0 : 0.5)
                .disabled(!store.isMappingEnabled)

            footerBar
        }
        .padding(12)
        .frame(width: 348)
        .background(PopoverWindowReader(window: $popoverWindow))
    }

    private var deviceStatusCard: some View {
        PopoverCard {
            HStack(spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: store.connectedDevice != nil ? "gamecontroller.fill" : "gamecontroller")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(store.connectedDevice != nil ? .white : .secondary)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(
                                    store.connectedDevice != nil
                                        ? AnyShapeStyle(Color.accentColor.gradient)
                                        : AnyShapeStyle(Color.primary.opacity(0.08))
                                )
                        )

                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 1.5))
                        .offset(x: 2, y: 2)
                }

                VStack(alignment: .leading, spacing: 3) {
                    if let device = store.connectedDevice {
                        Text(device.productName)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)

                        HStack(spacing: 5) {
                            StatusPill(
                                text: device.transport == .bluetooth ? "BT" : device.transport.rawValue,
                                icon: device.transport == .bluetooth ? "wave.3.right" : "cable.connector",
                                tint: .blue
                            )
                            if let battery = store.batteryPercent {
                                StatusPill(
                                    text: "\(battery)%",
                                    icon: store.isCharging ? "bolt.fill" : "battery.75",
                                    tint: store.isCharging ? .green : .secondary
                                )
                            }
                            if store.packetRateHz > 0 {
                                Text("\(Int(store.packetRateHz.rounded())) Hz")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    } else {
                        Text("DualShock 4")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Connect via USB or Bluetooth")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                Toggle("Enable Mapping", isOn: $store.isMappingEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .help(store.isMappingEnabled ? "Mapping enabled" : "Mapping paused")
            }
        }
    }

    private var statusDotColor: Color {
        guard store.connectedDevice != nil else { return .secondary.opacity(0.5) }
        return store.isMappingEnabled ? .green : .orange
    }

    private var permissionsBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Permissions Required", systemImage: "lock.shield.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer()
                Button("Refresh") {
                    store.refreshPermissions(prompt: false)
                }
                .buttonStyle(.borderless)
                .font(.caption2.weight(.medium))
            }

            if !store.permissionStatus.accessibilityGranted {
                HStack {
                    Text("Accessibility (Cursor & Keys)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Grant") { store.openAccessibilitySettings() }
                        .controlSize(.mini)
                }
            }

            if !store.permissionStatus.inputMonitoringGranted {
                HStack {
                    Text("Input Monitoring (HID)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Grant") { store.openInputMonitoringSettings() }
                        .controlSize(.mini)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 0.75)
        )
    }

    private var modeAndSensitivityCard: some View {
        PopoverCard {
            // Profile mode
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Profile")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let appName = store.autoTrackpadOnlyAppName {
                        StatusPill(text: "Fullscreen: \(appName)", icon: "sparkles", tint: .indigo)
                    }
                }

                Picker("Profile", selection: $store.config.mode) {
                    Text("Full Desktop").tag(MappingProfileMode.full)
                    Text("Trackpad Only").tag(MappingProfileMode.trackpadOnly)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Divider()
                .opacity(0.5)

            // Trackpad quick speed
            CompactSliderRow(
                title: "Trackpad Speed",
                icon: "hand.point.up.left.fill",
                value: $store.config.trackpad.sensitivity,
                range: 0.2...2.5,
                step: 0.05,
                format: "%.2fx",
                isDisabled: !store.config.trackpad.enabled
            )

            Divider()
                .opacity(0.5)

            // Gyro quick controls (dimmed when in Trackpad-Only / Fullscreen game mode)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Gyro Aim", systemImage: "gyroscope")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isTrackpadOnlyEffective ? .tertiary : .secondary)
                    Spacer()
                    if isTrackpadOnlyEffective {
                        StatusPill(text: "Paused in Trackpad Only", tint: .secondary)
                    } else if store.isGyroActiveNow {
                        StatusPill(text: "Active", icon: "circle.fill", tint: .green)
                    }
                }

                Picker(
                    "Gyro Activation",
                    selection: Binding(
                        get: { store.config.gyro.enabled ? store.config.gyro.mode : .off },
                        set: { newMode in
                            if newMode == .off {
                                store.config.gyro.enabled = false
                            } else {
                                store.config.gyro.enabled = true
                                store.config.gyro.mode = newMode
                            }
                        }
                    )
                ) {
                    Text("L2 Hold").tag(GyroActivationMode.l2)
                    Text("Always").tag(GyroActivationMode.always)
                    Text("Off").tag(GyroActivationMode.off)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .disabled(isTrackpadOnlyEffective)

                CompactSliderRow(
                    title: "Gyro Speed",
                    icon: "dial.medium.fill",
                    value: Binding(
                        get: { store.config.gyro.sensitivityX },
                        set: { newValue in
                            store.config.gyro.sensitivityX = newValue
                            store.config.gyro.sensitivityY = newValue
                        }
                    ),
                    range: 1.0...30.0,
                    step: 0.5,
                    format: "%.1f",
                    isDisabled: isTrackpadOnlyEffective || !store.config.gyro.enabled || store.config.gyro.mode == .off
                )
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                let panelToClose = popoverWindow ?? NSApp.keyWindow
                openWindow(id: "controls")
                dismiss()
                DispatchQueue.main.async {
                    panelToClose?.orderOut(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    for window in NSApp.windows where window !== panelToClose && window.canBecomeMain {
                        window.makeKeyAndOrderFront(nil)
                    }
                }
            } label: {
                Label("Settings...", systemImage: "gearshape.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)

            Button(role: .destructive) {
                store.shutdown()
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit DSMac", systemImage: "power")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .keyboardShortcut("q")
        }
        .padding(.top, 2)
    }
}

private struct PopoverWindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            if let win = view?.window {
                window = win
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let win = nsView.window, window !== win {
            DispatchQueue.main.async {
                window = win
            }
        }
    }
}
