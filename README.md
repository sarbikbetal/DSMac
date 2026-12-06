# DSMac

A native macOS Menu Bar app for the PlayStation 4 **DualShock 4 (DS4)** controller over **USB** and **Bluetooth**. It reads raw HID packets directly via `IOKit` and maps the capacitive trackpad, calibrated gyroscope, and controller buttons to native macOS `CoreGraphics` mouse, trackpad gesture, and keyboard events—with zero third-party dependencies.

## Features

- **USB & Bluetooth Support**
  - Supports DualShock 4 v1 (`0x05C4`), v2 (`0x09CC`), and the USB Wireless Adaptor (`0x0BA0`).
  - Automatically requests factory IMU calibration feature reports (`0x02` over USB, `0x05` over Bluetooth), unlocking extended 78-byte `0x11` Bluetooth reports for full gyro and trackpad telemetry.
- **Native macOS Trackpad Gestures**
  - **1-finger pointer control** with toggleable velocity acceleration, adaptive low-speed pointer stabilization (1-Euro filter + micro-anchor deadzone), and sub-pixel floating-point positioning.
  - **Tap-to-click** (1-finger left click, 2-finger right click) and **physical pad click / drag** (left click or right-side/2-finger right click).
  - **2-finger 2D panning & horizontal scrolling** with native macOS scroll phases (`began`/`changed`/`ended`), rubber-banding, swipe navigation, and inertial momentum coasting.
  - **Pinch-to-zoom** via native macOS continuous magnify gestures (or `⌘+` / `⌘-` fallback mode).
- **Gyroscope Cursor Control**
  - **Roll → X axis**, **Pitch → Y axis** (both independently invertible).
  - Activated by holding **L2** by default (or `Always` / `Off`), with soft deadzone, response crispness smoothing, and automatic stationary drift calibration.
- **Automatic Game / Fullscreen Pass-Through**
  - Switches to **Trackpad Only** mode (releasing button bindings, gyro, and HID seizure) automatically whenever the frontmost app enters fullscreen—or for specific user-selected windowed apps—so games receive clean controller inputs with zero overlap.
- **Liquid Glass macOS UI (`DSMac`)**
  - Menu bar Control Center popover with live connection status, battery %, polling rate (Hz), profile switcher, and quick speed sliders.
  - Full Settings window featuring a native Liquid Glass Finder-style sidebar on macOS 26+ (with graceful vibrancy fallback on macOS 13–15) and independent per-section enable toggles.

## Requirements

- macOS 13.0 (Ventura) or later (Liquid Glass UI automatically enabled on macOS 26+)
- Swift 6.2+ / Xcode Command Line Tools
- macOS Privacy permissions for `DSMac.app`:
  - **System Settings → Privacy & Security → Accessibility** (required to move the cursor and send clicks/keys)
  - **System Settings → Privacy & Security → Input Monitoring** (required to read raw HID reports)

## Installation

### Download DMG (Recommended)

1. Download the latest `DSMac-<version>.dmg` from [**GitHub Releases**](../../releases).
2. Open the `.dmg` and drag **`DSMac.app`** into **`Applications`**.
3. If macOS Gatekeeper blocks the unsigned open-source build on first launch, either:
   - **Right-click** `DSMac.app` → **Open**, or go to **System Settings → Privacy & Security → Open Anyway**, or
   - Run once in Terminal: `xattr -cr /Applications/DSMac.app`
4. Grant **Accessibility** and **Input Monitoring** permissions when prompted.

### Build from Source

Build a universal (`arm64` + `x86_64`) `.dmg` installer or `.app` bundle locally:

```bash
# Build compressed DSMac-0.1.0.dmg (includes DSMac.app + Applications shortcut)
./scripts/build-dmg.sh

# Or build just build/DSMac.app
./scripts/bundle-app.sh
open build/DSMac.app
```

Or run directly during development via SwiftPM:

```bash
swift run DSMac
```

Settings are automatically saved to `~/Library/Application Support/DSMac/config.json`.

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
| `L1` / `R1` | Back (`⌘[`) / Forward (`⌘]`) |
| `Options` | Mission Control (`⌃↑`) |

## Project Structure

```text
├── .github/workflows/
│   └── release.yml            # Builds Universal DMG & publishes GitHub Releases on v* tags
├── Package.swift
├── scripts/
│   ├── build-dmg.sh           # Packages universal DSMac.app + /Applications into a .dmg
│   ├── bundle-app.sh          # Builds universal release DSMac.app with icon & Info.plist
│   └── generate-icon.swift    # Generates multi-resolution AppIcon.icns via CoreGraphics
├── Sources/
│   ├── DS4Core/               # IOKit HID discovery, USB/BT calibration, report parser
│   ├── InputMapper/           # Trackpad & gyro processors, MappingEngine, CGEventEmitter
│   └── DSMac/                 # SwiftUI Menu Bar app & Settings window
└── Tests/
    └── DS4Tests/              # Unit tests for packet parsing & gesture/gyro state machines
```

## Development & Testing

```bash
swift build
swift test
```
