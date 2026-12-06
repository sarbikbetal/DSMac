# DSMac

**Use your PlayStation controller's trackpad, motion gyro, and buttons to control macOS.**

DSMac is a lightweight macOS menu bar utility that turns a **PlayStation 4 (DualShock 4)** controller into a smooth multi-touch trackpad, gyro pointer, and shortcut controller over **USB** or **Bluetooth**.

---

## Features

- **Multi-Touch Trackpad** — Smooth 1-finger cursor movement with pointer acceleration & micro-jitter stabilization, tap-to-click, physical pad click & drag, 2-finger inertial scrolling, and native pinch-to-zoom.
- **Gyroscope Pointer** — Point and aim by tilting your controller (hold `L2` or keep always active), with automatic drift calibration when the controller rests still.
- **Customizable Buttons** — Assign clicks, browser Back/Forward, Mission Control, Play/Pause, Undo, or Escape to controller triggers, bumpers, and face buttons.
- **Automatic Game Mode** — Automatically switches to **Trackpad Only** whenever a fullscreen game is active (or for specific apps you choose), so games get clean controller input without double-inputs.
- **Menu Bar Quick Controls** — Check battery %, connection type (USB / Bluetooth), and live polling rate, or tweak pointer and gyro speeds directly from the menu bar.

---

## Download & Install

**Requires macOS 13 (Ventura) or later** · Universal app (Apple Silicon & Intel)

1. Download the latest **`DSMac-<version>.dmg`** from the [**Releases**](../../releases) page.
2. Open the `.dmg` file and drag **`DSMac`** into your **`Applications`** folder.
3. Launch **`DSMac`** from Applications:
   - *First-launch note:* Because DSMac is distributed directly as free open-source software outside the Mac App Store, macOS may ask you to confirm opening it. **Right-click `DSMac.app` → Open** (or go to **System Settings → Privacy & Security → Open Anyway**).
4. Grant the two required macOS permissions when prompted:
   - **Accessibility** — lets DSMac move the cursor, click, scroll, and trigger shortcuts.
   - **Input Monitoring** — lets DSMac read trackpad and motion sensor data from your controller.

Once running, look for the **controller icon** in your macOS menu bar.

---

## Connecting Your Controller

- **USB:** Plug your controller directly into your Mac with a USB data cable.
- **Bluetooth:** Hold the **PS + Share** buttons on your DualShock 4 until the light bar flashes rapidly, then pair **Wireless Controller** in **System Settings → Bluetooth**.

DSMac detects your controller automatically as soon as it connects.

---

## Default Controls

| Controller Input | macOS Action |
| :--- | :--- |
| **1-finger slide on trackpad** | Move cursor |
| **1-finger tap / pad click** | Left click (hold click + slide to drag) |
| **2-finger tap / right-side click** | Right click |
| **2-finger slide** | 2D vertical & horizontal scroll with momentum |
| **2-finger pinch / spread** | Zoom in / out |
| **Hold `L2` + tilt controller** | Gyro cursor movement |
| **`R2` / `Cross (✕)`** | Left click |
| **`Circle (○)`** | Right click |
| **`L1` / `R1`** | Navigate Back (`⌘[`) / Forward (`⌘]`) |
| **`Options`** | Mission Control (`⌃↑`) |

Every feature section (**Trackpad**, **Gyroscope**, **Buttons**, and **Game & System**) can be customized or toggled on/off independently from **Settings…** in the menu bar popover.

---

## Building from Source & Contributing

Want to build DSMac yourself or contribute? See [**DEVELOPMENT.md**](DEVELOPMENT.md) for architecture details, build scripts, and testing instructions.

---

## License

DSMac is free and open-source software licensed under the [GNU Affero General Public License v3.0](LICENSE) (`AGPL-3.0-or-later`).
