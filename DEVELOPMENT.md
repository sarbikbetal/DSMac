# DSMac Development Guide

DSMac is written in pure **Swift 6** using **Swift Package Manager** and native macOS frameworks (`IOKit`, `CoreGraphics`, `ApplicationServices`, `AppKit`, and `SwiftUI`), with **zero third-party dependencies**.

---

## Prerequisites

- **macOS 13.0 (Ventura)** or later (macOS 26+ SDK recommended for building native Liquid Glass UI)
- **Swift 6.2+** / Xcode Command Line Tools (`xcode-select --install`)

---

## Repository Layout

```text
├── .github/workflows/
│   └── release.yml            # CI workflow: runs tests, builds Universal DMG, publishes GitHub Releases
├── Package.swift              # SwiftPM manifest (DS4Core, InputMapper, DSMac, DS4Tests)
├── assets/
│   ├── icon.png               # Rendered macOS squircle app icon for documentation
│   └── logo-foreground.png    # Cropped holographic gamepad foreground layer for AppIcon
├── scripts/
│   ├── build-dmg.sh           # Builds Universal DSMac.app + /Applications symlink into a compressed UDZO .dmg
│   ├── bundle-app.sh          # Compiles release binary, generates AppIcon.icns & Info.plist, ad-hoc signs .app
│   └── generate-icon.swift    # Composites dark grainy squircle + logo-foreground.png into AppIcon.iconset
├── Sources/
│   ├── DS4Core/               # Low-level IOKit HID discovery, USB/BT IMU calibration, packet parser
│   ├── InputMapper/           # Trackpad gesture state machine, gyro filter, MappingEngine, CGEventEmitter
│   └── DSMac/                 # SwiftUI menu bar popover, Settings window, fullscreen game detector, store
└── Tests/
    └── DS4Tests/              # Swift Testing suite for HID report parsing, trackpad gestures & gyro mapping
```

### Module Architecture

1. **`DS4Core`**
   - Discovers DualShock 4 v1 (`0x05C4`), v2 (`0x09CC`), and Wireless Adaptor (`0x0BA0`) devices via `IOHIDManager`.
   - Requests factory IMU calibration feature reports (`0x02` over USB, `0x05` over Bluetooth). Reading `0x05` over Bluetooth automatically switches the controller from legacy 10-byte `0x01` reports into extended 78-byte `0x11` reports containing 12-bit dual-finger touch frames and 6-axis IMU samples.
   - Parses raw HID packets into value-type `DS4State` snapshots.

2. **`InputMapper`**
   - `TrackpadProcessor`: Deduplicates ~120 Hz capacitive touch frames from faster IMU packets, applies adaptive 1-Euro low-speed smoothing and micro-anchor hysteresis, disambiguates 2-finger 2D scrolling vs. pinch-to-zoom, and simulates inertial momentum after lift-off.
   - `GyroProcessor`: Applies stationary thermal drift auto-calibration, soft deadzone gating, EMA response smoothing, and sub-pixel remainder accumulation (mapping Roll → X and Pitch → Y).
   - `MappingEngine` & `CGEventEmitter`: Combines subsystem outputs, manages `full` vs. `trackpadOnly` transitions (cleanly releasing any held mouse buttons or keys), and posts native `CGEvent`s (including undocumented continuous scroll/magnify gesture fields).

3. **`DSMac`**
   - Menu bar `MenuBarExtra` app (`LSUIElement = true`) backed by `DS4ControllerStore`.
   - Persists user configuration automatically to `~/Library/Application Support/DSMac/config.json`.
   - `GameAppDetector` monitors `NSWorkspace` app/space activations and `CGWindowListCopyWindowInfo` bounds to automatically switch into `trackpadOnly` pass-through mode when games enter fullscreen.

---

## Building & Running Locally

### Run directly in debug mode

```bash
swift build
swift run DSMac
```

> **Note on macOS TCC Permissions:** When running via `swift run DSMac`, macOS attributes Accessibility and Input Monitoring permissions to your **Terminal / IDE** rather than a standalone app bundle. To test standalone bundle permissions, build `DSMac.app` below.

### Run the unit test suite

```bash
swift test
```

---

## Packaging `DSMac.app` and `DSMac.dmg`

### Build the `.app` bundle

```bash
./scripts/bundle-app.sh
open build/DSMac.app
```

By default, `bundle-app.sh` compiles a **Universal (`arm64` + `x86_64`)** release binary, generates `AppIcon.icns`, writes `Contents/Info.plist` (`com.sarbik.DSMac`), and applies an ad-hoc code signature.

For faster single-architecture local builds during UI iteration:

```bash
UNIVERSAL=0 ./scripts/bundle-app.sh
```

### Build the distributable `.dmg`

```bash
./scripts/build-dmg.sh
```

Produces `build/DSMac.dmg` (compressed `UDZO` image containing `DSMac.app` and an `/Applications` drag-and-drop shortcut) and prints its SHA-256 checksum.

Environment variables supported by `bundle-app.sh` / `build-dmg.sh`:

| Variable | Default | Description |
| :--- | :--- | :--- |
| `VERSION` | `0.1.0` | `CFBundleShortVersionString` embedded in `DSMac.app` |
| `BUILD_NUMBER` | `1` | `CFBundleVersion` |
| `UNIVERSAL` | `1` | Set to `0` to build for host architecture only |
| `CODESIGN_IDENTITY` | `-` | Signing identity passed to `codesign --sign` (`-` = ad-hoc) |

---

## Cutting a GitHub Release

Pushing any `v*` tag triggers `.github/workflows/release.yml`, which runs `swift test`, builds the universal `DSMac.dmg` on `macos-latest`, and publishes a GitHub Release with auto-generated release notes:

```bash
git tag v0.1.0
git push origin v0.1.0
```

You can also publish a release directly from **GitHub Actions → Release DMG → Run workflow** (with `publish_release` enabled by default) or by publishing a release in the GitHub Releases UI.
