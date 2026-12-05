import CoreFoundation
import Dispatch
import DS4Core
import Foundation
import InputMapper

private final class DryRunSink: InputEventSink {
    func moveMouse(dx: Double, dy: Double) {
        print(String(format: "[dry-run] moveMouse(dx: %.1f, dy: %.1f)", dx, dy))
    }

    func setMouseButton(_ button: MouseButton, down: Bool) {
        print("[dry-run] mouseButton(\(button.rawValue), down: \(down))")
    }

    func clickMouse(_ button: MouseButton) {
        print("[dry-run] clickMouse(\(button.rawValue))")
    }

    func scroll(_ event: ScrollEvent) {
        print(String(
            format: "[dry-run] scroll(phase: %@, momentum: %@, dx: %.1f, dy: %.1f)",
            String(describing: event.phase),
            String(describing: event.momentumPhase),
            event.dx,
            event.dy
        ))
    }

    func magnify(phase: MagnifyPhase, magnification: Double, mode: PinchZoomMode) {
        print(String(format: "[dry-run] magnify(phase: %@, delta: %+.3f, mode: %@)", String(describing: phase), magnification, mode.rawValue))
    }

    func setKey(keyCode: UInt16, modifiers: [KeyModifier], down: Bool) {
        let mods = modifiers.map(\.rawValue).joined(separator: "+")
        print("[dry-run] key(code: \(keyCode), mods: [\(mods)], down: \(down))")
    }

    func releaseAll() {
        print("[dry-run] releaseAll()")
    }
}

@main
@MainActor
struct DS4CLI {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let subcommand = args.first else {
            printUsage()
            exit(0)
        }

        let rest = Array(args.dropFirst())
        switch subcommand {
        case "run":
            runMapper(args: rest)
        case "monitor":
            runMonitor(args: rest)
        case "permissions":
            runPermissions(args: rest)
        case "init-config":
            runInitConfig(args: rest)
        case "-h", "--help", "help":
            printUsage()
        default:
            fputs("Unknown command: \(subcommand)\n\n", stderr)
            printUsage()
            exit(1)
        }
    }

    private static func printUsage() {
        let text = """
        ds4-cli — DualShock 4 Trackpad & Gyro to macOS Input Mapper

        USAGE:
          ds4-cli <command> [options]

        COMMANDS:
          run           Start mapping DualShock 4 trackpad & gyro to native macOS mouse/keys
          monitor       Print live DualShock 4 USB/BT telemetry (read-only, no mouse control)
          permissions   Check Accessibility & Input Monitoring permissions
          init-config   Write a default JSON config file to the given path

        RUN OPTIONS:
          --gyro-mode <l2|always|off>              Gyro activation mode (default: l2)
          --gyro-sensitivity <float>               Gyro cursor speed in px/deg (default: 10.0)
          --trackpad-sensitivity <float>           Trackpad pointer speed (default: 0.85)
          --pinch-mode <magnify|keys|off>          Pinch-to-zoom mode (default: magnify)
          --invert-x                               Invert gyro horizontal (roll) axis
          --invert-y                               Invert gyro vertical (pitch) axis
          --seize                                  Seize HID device exclusively
          --config <path>                          Load MappingConfig JSON file
          --dry-run                                Log events instead of posting CGEvents

        PERMISSIONS OPTIONS:
          --prompt                                 Trigger macOS permission prompts
        """
        print(text)
    }

    private static func runPermissions(args: [String]) {
        let prompt = args.contains("--prompt")
        let status = PermissionsChecker.status(prompt: prompt)
        print("macOS Permission Status:")
        print(PermissionsChecker.guidanceMessage(for: status))
        if !status.allGranted && !prompt {
            print("\nTip: Run `ds4-cli permissions --prompt` to open macOS permission dialogs.")
        }
    }

    private static func runInitConfig(args: [String]) {
        let path = args.first ?? "ds4-config.json"
        let url = URL(fileURLWithPath: path)
        do {
            try MappingConfig().save(to: url)
            print("Wrote default configuration to \(url.path)")
        } catch {
            fputs("Failed to write config: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runMonitor(args: [String]) {
        let seize = args.contains("--seize")
        let hidManager = DS4HIDManager(seizeDevice: seize)

        var packetCount = 0
        var windowStart = ProcessInfo.processInfo.systemUptime
        var currentHz = 0.0
        var lastPrint = 0.0

        hidManager.onConnect = { info in
            print("\nConnected: \(info.productName) [\(info.transport.rawValue)] (VID: 0x\(String(info.vendorID, radix: 16)), PID: 0x\(String(info.productID, radix: 16)))")
        }

        hidManager.onDisconnect = { info in
            print("\nDisconnected: \(info.productName)")
        }

        hidManager.onLegacyBluetoothReport = {
            print("\n[info] Received 10-byte legacy BT report 0x01; requested feature report 0x05 to unlock 0x11 gyro/trackpad stream.")
        }

        hidManager.onState = { state in
            packetCount += 1
            let now = state.hostTimestampSeconds
            let elapsed = now - windowStart
            if elapsed >= 1.0 {
                currentHz = Double(packetCount) / elapsed
                packetCount = 0
                windowStart = now
            }

            // Throttle terminal output to ~20 Hz for readability
            guard now - lastPrint >= 0.05 else { return }
            lastPrint = now

            let touch = state.latestTouch
            let f0Str: String
            if let f0 = touch?.finger0, f0.isActive {
                f0Str = String(format: "F0(%4u,%3u)", f0.x, f0.y)
            } else {
                f0Str = "F0(   -,  -)"
            }
            let f1Str: String
            if let f1 = touch?.finger1, f1.isActive {
                f1Str = String(format: "F1(%4u,%3u)", f1.x, f1.y)
            } else {
                f1Str = "F1(   -,  -)"
            }

            let padClick = state.buttons.contains(.touchpad) ? "CLICK" : "     "
            let line = String(
                format: "\r[%@ 0x%02X %5.0fHz] %@ %@ %@ | L2:%3u R2:%3u | Gyro P:%+6.1f Y:%+6.1f R:%+6.1f deg/s",
                state.transport.rawValue,
                state.reportID,
                currentHz,
                f0Str,
                f1Str,
                padClick,
                state.l2Trigger,
                state.r2Trigger,
                state.imu.gyroPitchDegPerSec,
                state.imu.gyroYawDegPerSec,
                state.imu.gyroRollDegPerSec
            )
            fputs(line, stdout)
            fflush(stdout)
        }

        let sources = installSignalHandlers {
            print("\nStopping monitor...")
            hidManager.stop()
            CFRunLoopStop(CFRunLoopGetMain())
        }
        defer { sources.forEach { $0.cancel() } }

        do {
            try hidManager.start()
            print("Listening for DualShock 4 controller (USB or Bluetooth)... Press Ctrl+C to quit.")
            CFRunLoopRun()
        } catch {
            fputs("Error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runMapper(args: [String]) {
        var config = MappingConfig()
        var dryRun = false

        var i = 0
        while i < args.count {
            let arg = args[i]
            switch arg {
            case "--config":
                guard i + 1 < args.count else {
                    fputs("Missing value for --config\n", stderr)
                    exit(1)
                }
                i += 1
                let url = URL(fileURLWithPath: args[i])
                do {
                    config = try MappingConfig.load(from: url)
                } catch {
                    fputs("Failed to load config at \(url.path): \(error.localizedDescription)\n", stderr)
                    exit(1)
                }
            case "--gyro-mode":
                guard i + 1 < args.count, let mode = GyroActivationMode(rawValue: args[i + 1]) else {
                    fputs("Invalid --gyro-mode. Expected: l2, always, off\n", stderr)
                    exit(1)
                }
                i += 1
                config.gyro.mode = mode
            case "--gyro-sensitivity":
                guard i + 1 < args.count, let value = Double(args[i + 1]) else {
                    fputs("Invalid --gyro-sensitivity value\n", stderr)
                    exit(1)
                }
                i += 1
                config.gyro.sensitivityX = value
                config.gyro.sensitivityY = value
            case "--trackpad-sensitivity":
                guard i + 1 < args.count, let value = Double(args[i + 1]) else {
                    fputs("Invalid --trackpad-sensitivity value\n", stderr)
                    exit(1)
                }
                i += 1
                config.trackpad.sensitivity = value
            case "--pinch-mode":
                guard i + 1 < args.count, let mode = PinchZoomMode(rawValue: args[i + 1]) else {
                    fputs("Invalid --pinch-mode. Expected: magnify, keys, off\n", stderr)
                    exit(1)
                }
                i += 1
                config.trackpad.pinchMode = mode
            case "--invert-x":
                config.gyro.invertX = true
            case "--invert-y":
                config.gyro.invertY = true
            case "--seize":
                config.seizeDevice = true
            case "--dry-run":
                dryRun = true
            default:
                fputs("Unknown option: \(arg)\n", stderr)
                exit(1)
            }
            i += 1
        }

        if !dryRun {
            let perms = PermissionsChecker.status(prompt: false)
            if !perms.accessibilityGranted {
                print("Warning: Accessibility permission is not granted; macOS will ignore mouse/key events.")
                print(PermissionsChecker.guidanceMessage(for: perms))
                print("Run `ds4-cli permissions --prompt` or enable your terminal in System Settings.\n")
            }
        }

        let sink: InputEventSink = dryRun ? DryRunSink() : CGEventEmitter()
        let engine = MappingEngine(config: config, sink: sink)
        let hidManager = DS4HIDManager(seizeDevice: config.seizeDevice)

        hidManager.onConnect = { info in
            print("Connected: \(info.productName) [\(info.transport.rawValue)] — mapping active (gyro mode: \(config.gyro.mode.rawValue))")
        }

        hidManager.onDisconnect = { info in
            print("Disconnected: \(info.productName) — releasing held inputs")
            engine.reset()
        }

        hidManager.onLegacyBluetoothReport = {
            print("[info] Unlocking Bluetooth extended report 0x11 for gyro & trackpad...")
        }

        hidManager.onState = { state in
            engine.process(state: state)
        }

        let sources = installSignalHandlers {
            print("\nShutting down cleanly and releasing any held inputs...")
            engine.reset()
            hidManager.stop()
            CFRunLoopStop(CFRunLoopGetMain())
        }
        defer { sources.forEach { $0.cancel() } }

        do {
            try hidManager.start()
            print("DS4 mapper running (gyro: \(config.gyro.mode.rawValue), dry-run: \(dryRun)). Press Ctrl+C to quit.")
            CFRunLoopRun()
        } catch {
            fputs("Error: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func installSignalHandlers(onSignal: @escaping @MainActor () -> Void) -> [DispatchSourceSignal] {
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)

        let signals: [Int32] = [SIGINT, SIGTERM]
        return signals.map { sig in
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler {
                MainActor.assumeIsolated {
                    onSignal()
                }
            }
            source.resume()
            return source
        }
    }
}
