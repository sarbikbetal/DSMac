<div align="center">

<img src="assets/icon.png" alt="DSMac App Icon" width="128" height="128" />

# DSMac

**Native PlayStation controller trackpad, gyro mouse, and shortcut control for macOS.**

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-000000?style=flat&logo=apple&logoColor=white)](#download--install)
[![Universal Binary](https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-0071e3?style=flat)](#download--install)
[![Latest Release](https://img.shields.io/github/v/release/sarbikbetal/DSMac?style=flat&label=Release&color=2ea043)](https://github.com/sarbikbetal/DSMac/releases/latest)
[![License: AGPL v3](https://img.shields.io/badge/License-AGPLv3-blue?style=flat)](LICENSE)

<a href="https://github.com/sarbikbetal/DSMac/releases/latest/download/DSMac.dmg">
  <img src="https://raw.githubusercontent.com/machiav3lli/oandbackupx/034b226cea5c1b30eb4f6a6f313e4dadcbb0ece4/badge_github.png" alt="Get it on GitHub" height="72" />
</a>

<p>
  <img src="assets/overview.png" alt="DSMac Overview Settings" height="330" />
  &nbsp;&nbsp;
  <img src="assets/menubar.png" alt="DSMac Menu Bar Quick Controls" height="330" />
</p>

<p>
  <sub><a href="assets"><b>Browse all screenshots</b> (Trackpad, Gyroscope, Buttons, Game &amp; System) →</a></sub>
</p>

</div>

---

## Overview

**DSMac** is a lightweight, zero-dependency macOS menu bar app that turns a **PlayStation 4 (DualShock 4)** controller into a responsive multi-touch trackpad, motion pointer, and desktop shortcut controller over **USB** or **Bluetooth**.

## Features

- **Multi-Touch Trackpad** — Smooth 1-finger cursor control with pointer acceleration & micro-jitter stabilization, tap-to-click, physical pad click & drag, 2-finger inertial scrolling, and native pinch-to-zoom.
- **Gyroscope Pointer** — Point and aim by tilting your controller (hold `L2` or keep always active), with deadzone tuning and automatic stationary drift calibration.
- **Customizable Buttons** — Bind clicks, browser Back/Forward, Mission Control, Play/Pause, Undo, or Escape to controller triggers, bumpers, and face buttons.
- **Automatic Game Pass-Through** — Detects fullscreen games (plus custom per-app rules) and switches to **Trackpad Only** automatically so games receive clean controller inputs without double-actions.
- **Menu Bar Quick Controls** — Monitor live battery %, connection mode (USB / Bluetooth), and polling rate (Hz), or adjust pointer and gyro sensitivity straight from the menu bar.

## Download & Install

1. Click the [**Get it on GitHub**](https://github.com/sarbikbetal/DSMac/releases/latest/download/DSMac.dmg) button above to download the latest **`DSMac.dmg`** (or browse versions on [**Releases**](https://github.com/sarbikbetal/DSMac/releases)).
2. Open **`DSMac.dmg`** and drag **`DSMac.app`** into **`Applications`**.
3. Launch **`DSMac`** from Applications, then grant **Accessibility** and **Input Monitoring** in **System Settings → Privacy & Security** when prompted.

> [!NOTE]
> **First launch on macOS:** Because DSMac is distributed directly as free open-source software outside the Mac App Store, macOS Gatekeeper may ask for confirmation the first time you open it. **Right-click `DSMac.app` → Open** (or go to **System Settings → Privacy & Security → Open Anyway**).

## Connecting Your Controller

- **USB:** Plug your controller directly into your Mac with a USB data cable.
- **Bluetooth:** Hold **PS + Share** on your DualShock 4 until the light bar flashes rapidly, then pair **Wireless Controller** in **System Settings → Bluetooth**.

Once connected, click the **controller icon** in the macOS menu bar to adjust speeds or open **Settings…**.

## Default Controls

| Controller Input | macOS Action |
| :--- | :--- |
| **1-finger slide on trackpad** | Move cursor |
| **1-finger tap / pad click** | Left click *(hold click + slide to drag)* |
| **2-finger tap / right-side click** | Right click |
| **2-finger slide** | 2D vertical & horizontal scroll with momentum |
| **2-finger pinch / spread** | Zoom in / out |
| **Hold `L2` + tilt controller** | Gyro cursor movement |
| **`R2` / `Cross (✕)`** | Left click |
| **`Circle (○)`** | Right click |
| **`L1` / `R1`** | Navigate Back (`⌘[`) / Forward (`⌘]`) |
| **`Options`** | Mission Control (`⌃↑`) |

Every section (**Trackpad**, **Gyroscope**, **Buttons**, and **Game & System**) can be customized or toggled on/off independently.

## Contributing & Building from Source

Interested in building DSMac locally or contributing? See [**DEVELOPMENT.md**](DEVELOPMENT.md) for architecture notes, build scripts, and unit tests.

## License

DSMac is free and open-source software licensed under the [GNU Affero General Public License v3.0](LICENSE) (`AGPL-3.0-or-later`).
