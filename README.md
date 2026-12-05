# ds4-darwin

A native macOS input mapper for the PlayStation 4 **DualShock 4 (DS4)** controller over **USB** and **Bluetooth**. It reads raw HID packets directly via `IOKit` and maps the capacitive trackpad, calibrated gyroscope, and controller buttons to native macOS `CoreGraphics` mouse, trackpad gesture, and keyboard events.

Includes both a **SwiftUI Menu Bar app (`DS4Bar`)** and a **CLI tool (`ds4-cli`)**, with zero third-party dependencies.

## Features

- **USB & Bluetooth Support**
  - Supports DualShock 4 v1 (`0x05C4`), v2 (`0x09CC`), and the USB Wireless Adaptor (`0x0BA0`).
  - Automatically requests factory IMU calibration feature reports (`0x02` over USB, `0x05` over Bluetooth), unlocking extended 78-byte `0x11` Bluetooth reports for full gyro and trackpad telemetry.
- **Native macOS Trackpad Gestures**
  - **1-finger pointer control** with velocity acceleration and sub-pixel accumulation.
  - **Tap-to-click** (1-finger left click, 2-finger right click) and **physical pad click / drag** (left click or right-side/2-finger right click).
  - **2-finger 2D panning & horizontal scrolling** with native macOS scroll phases (`began`/`changed`/`ended`), rubber-banding, swipe navigation, and inertial momentum coasting.
  - **Pinch-to-zoom** via native macOS continuous magnify gestures (or `Cmd + =` / `Cmd + -` fallback mode).
- **Gyroscope Cursor Control**
  - **Roll → X axis**, **Pitch → Y axis** (both independently invertible).
  - Activated by holding **L2** by default (or `Always` / `Off`), with soft deadzone, EMA smoothing, and automatic stationary drift compensation.
- **Button Bindings**
  - Configurable mappings for `R2`, `Cross`, `Circle`, `L1`, `R1`, `Options`, and `Share` (clicks, browser Back/Forward, Mission Control, keyboard shortcuts).
- **Menu Bar App (`DS4Bar`) & CLI (`ds4-cli`)**
  - Live connection status, battery percentage, polling rate (Hz), quick toggles, and a full tabbed Controls window with automatic JSON config persistence.

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 6.0+ / Xcode Command Line Tools
- macOS Privacy permissions (for `DS4Bar.app` or your terminal app when using `ds4-cli`):
  - **System Settings → Privacy & Security → Accessibility** (required to move the cursor and send clicks/keys)
  - **System Settings → Privacy & Security → Input Monitoring** (required to read raw HID reports)

## Quick Start

### Option 1: Menu Bar App (`DS4Bar`) — Recommended

Build and launch as a standalone `.app` bundle (gives macOS a stable bundle ID so permissions persist across launches):

```bash
./scripts/bundle-app.sh
open build/DS4Bar.app
```

Or run directly from SwiftPM:

```bash
swift run DS4Bar
```

Settings are automatically saved to `~/Library/Application Support/DS4Bar/config.json`.

### Option 2: Command-Line Tool (`ds4-cli`)

1. Check or prompt for macOS permissions:
   ```bash
   swift run ds4-cli permissions --prompt
   ```
2. Monitor live USB/Bluetooth packets, touch coordinates, and calibrated gyro values (read-only):
   ```bash
   swift run ds4-cli monitor
   ```
3. Start mapping inputs:
   ```bash
   swift run ds4-cli run
   ```
4. Generate a customizable JSON config file:
   ```bash
   swift run ds4-cli init-config ds4-config.json
   swift run ds4-cli run --config ds4-config.json
   ```

#### `ds4-cli run` Options

| Flag | Description | Default |
|---|---|---|
| `--gyro-mode <l2\|always\|off>` | Gyro activation mode | `l2` |
| `--gyro-sensitivity <float>` | Gyro cursor speed (px/deg) | `10.0` |
| `--trackpad-sensitivity <float>` | Trackpad pointer speed | `0.85` |
| `--pinch-mode <magnify\|keys\|off>` | Pinch-to-zoom method | `magnify` |
| `--invert-x` | Invert gyro horizontal (roll) axis | `false` |
| `--invert-y` | Invert gyro vertical (pitch) axis | `false` |
| `--seize` | Exclusively seize HID device from other apps | `false` |
| `--config <path>` | Load a `MappingConfig` JSON file | — |
| `--dry-run` | Print events to stdout instead of posting `CGEvent`s | `false` |

## Default Controls

| DS4 Input | Default Action |
|---|---|
| 1-finger drag on trackpad | Move cursor |
| 1-finger tap / physical click | Left click (hold click + drag to drag) |
| 2-finger tap / right-side click | Right click |
| 2-finger drag | 2D pan / horizontal & vertical scroll with momentum |
| 2-finger pinch / spread | Pinch-to-zoom (`magnify` gesture) |
| Hold `L2` + tilt (Roll/Pitch) | Gyro cursor movement |
| `R2` / `Cross (✕)` | Left click |
| `Circle (○)` | Right click |
| `L1` / `R1` | Back (`Cmd+[`) / Forward (`Cmd+]`) |
| `Options` | Mission Control (`Ctrl+Up`) |

## Project Structure

```text
├── Package.swift
├── scripts/
│   └── bundle-app.sh          # Packages release build into build/DS4Bar.app
├── Sources/
│   ├── DS4Core/               # IOKit HID discovery, USB/BT calibration, report parser
│   ├── InputMapper/           # Trackpad & gyro processors, MappingEngine, CGEventEmitter
│   ├── ds4-cli/               # Command-line runner & telemetry monitor
│   └── DS4Bar/                # SwiftUI Menu Bar app & Controls window
└── Tests/
    └── DS4Tests/              # Unit tests for packet parsing & gesture/gyro state machines
```

## Development & Testing

```bash
swift build
swift test
```
