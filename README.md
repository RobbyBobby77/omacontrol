<div align="center">

<img src="icon.png" alt="OmaControl icon" width="84" />

# OmaControl

**One keyboard-first control center for Omarchy 4.6+ and the machine underneath it.**

[![Release](https://img.shields.io/github/v/release/RobbyBobby77/omacontrol?style=flat-square&color=89b4fa)](https://github.com/RobbyBobby77/omacontrol/releases)
[![Checks](https://img.shields.io/github/actions/workflow/status/RobbyBobby77/omacontrol/checks.yml?branch=main&style=flat-square&label=checks)](https://github.com/RobbyBobby77/omacontrol/actions/workflows/checks.yml)
[![Omarchy](https://img.shields.io/badge/Omarchy-4.6%2B-cba6f7?style=flat-square)](https://omarchy.org)
[![Hyprland](https://img.shields.io/badge/Hyprland-Quickshell%20QML-74c7ec?style=flat-square)](https://hypr.land)
[![License: MIT](https://img.shields.io/badge/License-MIT-a6e3a1?style=flat-square)](LICENSE)

[Install](#install) · [What's New in 2.1](#whats-new-in-21) · [Every Page](#everything-in-the-menu) · [Keyboard Shortcuts](#keyboard-shortcuts) · [How It Writes](#how-it-writes)

<br />

<img src="preview.png" alt="OmaControl 2.1.0 Overview page" width="760" />

</div>

---

Omarchy keeps its configuration clean and modular — spread across `shell.json`, Hyprland Lua files, per-app configs, `~/.XCompose`, and dozens of CLI helpers. **OmaControl** brings every desktop setting and live system readout into a single native Quickshell window, without ever parsing or clobbering your hand-written configs.

| | |
| --- | --- |
| **Find anything instantly** | Press `/` and type `blur`, `dock`, `floating`, or `secure boot` — every matching setting across every file appears with its live value. |
| **Safe writes & one-click undo** | Every change you make is tracked and reversible individually or all at once (`Ctrl+Backspace`), with automatic first-touch backups and validation. |
| **Native to Omarchy 4.6+** | First-class support for the 6-section Bar, Dock & pinned apps, Icon sets, Floating workspaces, 50 languages & formats, Security, Hardware toggles, and multi-agent Usage. |
| **Keyboard first** | Navigate every page, row, slider, and search result without lifting your hands off the keyboard. |

<p align="center">
  <img src="docs/screenshots/search.png" alt="Live search across pages with one-click reset" width="680" />
</p>

## Install

```sh
omarchy plugin add https://github.com/RobbyBobby77/omacontrol.git --enable
```

Click the gear icon in your bar or open **OmaControl** from the app launcher.

To update or remove later:

```sh
omarchy plugin update io.github.robbybobby77.omacontrol
omarchy plugin remove io.github.robbybobby77.omacontrol
```

## What's New in 2.1

- **Bar & Dock**: Full 6-section bar layout (`left`, `centerBegin`, `center`, `centerEnd`, `right`, `tray`), 3-way bar background (`Opaque` / `Glassy` / `Clear`), clock format presets, battery percentage toggle, plus complete **Dock** settings (position, visibility, background, and pinned-app management).
- **Hyprland options**: Dedicated searchable browser for every option Hyprland exposes — with live apply, change filtering, and reset.
- **Appearance & Layouts**: Omarchy **App Icon Set** picker alongside Theme previews, plus **Default workspace layout** (`Tiling`, `Floating`, `Scrolling`).
- **Date & Region**: Display language picker (50 languages, applied live), date/number format locales, Global/China edition, timezone, and NTP sync.
- **Security**: Expanded with **SSH agent**, **Secure Boot**, **Passwordless login**, **Passwordless sudo**, and **Sudoless Docker** alongside the firewall port/listener audit, Fingerprint, FIDO2, and SSH server.
- **Hardware & Workflow**: Touchpad & touchscreen on/off switches, keyboard top-row mode (media keys vs `F1–F12`), Herdr theme sync, screensaver switch, crash capture toggle, kernel switcher, and `edge` release channel.
- **System Monitor (Processes)**: Mission Center–style **Performance**, **Apps**, and **Processes** views with live 60-second rolling graphs and sparklines for CPU (plus per-core bars, clock speed, temperature), Memory, GPU (utilization, VRAM/GTT, thermals, power), Disk I/O, and Network I/O — plus grouped apps, flat/tree process views, instant search & sorting, process inspector, and pause/resume/renice/kill controls.
- **Defaults & Agent Usage**: Full 23-agent catalogue from `omarchy-default-agent`, default dictation backend (`Hex`, `Superwhisper`, `Voxtype`), and redesigned multi-provider / multi-account Agent Usage dashboard with all-agent comparison and per-model token breakdown.

## Everything in the Menu

Every section below follows the sidebar from top to bottom. Click any screenshot for full size.

### Start

<table>
<tr>
<td width="50%" valign="top">
<a href="preview.png"><img src="preview.png" alt="Overview page"></a><br>
<b>Overview</b><br>
Daily switches — night light, do not disturb, stay awake, dictation — a
live hardware summary card, pending updates, alerts when disks or peripherals
need attention, and headlines from omarchy.org.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/network.png"><img src="docs/screenshots/network.png" alt="Network page"></a><br>
<b>Network</b><br>
Active link health, signal, channel crowding warnings, traffic, router ping,
Wi-Fi switcher, QR code sharing, speed test, Wi-Fi band, DNS provider, and
<code>/etc/hosts</code>.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/bluetooth.png"><img src="docs/screenshots/bluetooth.png" alt="Bluetooth page"></a><br>
<b>Bluetooth</b><br>
Connected devices with battery levels, paired devices, and live discovery —
connect, pair, forget, and toggle discoverability.
</td>
<td width="50%" valign="top"></td>
</tr>
</table>

### Experience

<table>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/appearance.png"><img src="docs/screenshots/appearance.png" alt="Appearance page"></a><br>
<b>Appearance</b><br>
Theme and app icon set, font and global text size, wallpaper picker with
previews, and screensaver / About screen branding.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/effects.png"><img src="docs/screenshots/effects.png" alt="Effects page"></a><br>
<b>Effects</b><br>
Blur, shadows, and focused-window glow — every Hyprland knob in one place.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/bar.png"><img src="docs/screenshots/bar.png" alt="Bar and Dock page"></a><br>
<b>Bar &amp; Dock</b><br>
Bar position, background (Opaque, Glassy, Clear), clock format, battery
percentage, and widget ordering across all six sections — plus Dock position,
visibility, background, and pinned apps.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/layout.png"><img src="docs/screenshots/layout.png" alt="Windows and Layout page"></a><br>
<b>Windows &amp; Layout</b><br>
Gaps, borders, rounding, snapping, opacity, dimming, animations, default
workspace layout (Tiling, Floating, Scrolling), tiling engine (Dwindle, Master,
Scrolling), and window groups.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/workspaces.png"><img src="docs/screenshots/workspaces.png" alt="Workspaces page"></a><br>
<b>Workspaces</b><br>
Pin apps to workspaces or displays, launch floating/pinned/fullscreen or at
login, keep awake or hide from screen sharing, and configure per-workspace
layouts.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/keyboard.png"><img src="docs/screenshots/keyboard.png" alt="Keyboard page"></a><br>
<b>Keyboard</b><br>
Layouts, variants, XKB options, repeat rate, per-keyboard overrides, top-row
key mode (Media vs F1–F12), visual keybinding editor, and
<code>~/.XCompose</code> sequences.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/mouse-and-touchpad.png"><img src="docs/screenshots/mouse-and-touchpad.png" alt="Mouse and touchpad page"></a><br>
<b>Mouse &amp; touchpad</b><br>
Sensitivity, acceleration, focus-follows-mouse, touchpad and touchscreen on/off,
natural scrolling, tap-to-click, disable while typing, and per-device
overrides.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/sound.png"><img src="docs/screenshots/sound.png" alt="Sound page"></a><br>
<b>Sound</b><br>
Live PipeWire volume, mute, and default output/input device switching — stays
in sync with media keys and the bar.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/displays.png"><img src="docs/screenshots/displays.png" alt="Displays page"></a><br>
<b>Displays</b><br>
Resolution, refresh rate, scale, rotation, VRR, HDR, mirroring, brightness, and
drag-to-arrange monitor layout — with automatic 20-second revert protection on
risky display changes.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/hyprland-options.png"><img src="docs/screenshots/hyprland-options.png" alt="Hyprland options page"></a><br>
<b>Hyprland options</b><br>
Browse, search, edit, and reset every option Hyprland describes, filtered by
section or by what you've changed.
</td>
</tr>
</table>

### System

<table>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/power.png"><img src="docs/screenshots/power.png" alt="Power page"></a><br>
<b>Power</b><br>
Battery charge, health, wattage, and cycle count, plus separate power profiles
remembered for AC and battery.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/idle-and-lock.png"><img src="docs/screenshots/idle-and-lock.png" alt="Idle and Lock page"></a><br>
<b>Idle &amp; Lock</b><br>
Screensaver on/off toggle, screensaver timeout, and screen-lock timeout.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/security.png"><img src="docs/screenshots/security.png" alt="Security page"></a><br>
<b>Security</b><br>
Open firewall ports matched against live listening processes, plus Fingerprint,
FIDO2, SSH server, SSH agent, Secure Boot, Passwordless login, Passwordless
sudo, and Sudoless Docker.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/storage.png"><img src="docs/screenshots/storage.png" alt="Storage page"></a><br>
<b>Storage</b><br>
Mounts, space breakdown, swap, SMART drive health, Btrfs snapshots, and
removable drive mounting.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/processes.png"><img src="docs/screenshots/processes.png" alt="Processes page"></a><br>
<b>Processes</b><br>
Mission Center–style live system monitor: <b>Performance</b> (60-second rolling
graphs for CPU + per-core bars, Memory, GPU, Disk I/O, and Network I/O),
<b>Apps</b> (grouped by application), and <b>Processes</b> (flat or tree with
live filter, sortable columns, process inspector, and pause/resume/renice/kill).
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/date-and-time.png"><img src="docs/screenshots/date-and-time.png" alt="Date and Region page"></a><br>
<b>Date &amp; Region</b><br>
Timezone, NTP clock sync, display language (50 languages), date &amp; number
format locales, and Global/China edition.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/about.png"><img src="docs/screenshots/about.png" alt="About page"></a><br>
<b>About</b><br>
Full hardware &amp; software inventory with one-click copy for bug reports,
release channel switcher (<code>stable</code>, <code>rc</code>,
<code>edge</code>, <code>dev</code>), kernel switcher, and crash capture
toggle.
</td>
<td width="50%" valign="top"></td>
</tr>
</table>

### Apps & Packages

<table>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/default-apps.png"><img src="docs/screenshots/default-apps.png" alt="Default Apps page"></a><br>
<b>Default Apps</b><br>
Browser, terminal, editor, dictation backend, and coding agent — uninstalled
choices are set up automatically on first pick.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/apps.png"><img src="docs/screenshots/apps.png" alt="Apps page"></a><br>
<b>Apps</b><br>
Every desktop app with its version, workspace rules, autostart, dock pin
toggle, and default roles — plus create/edit Web apps and TUI launchers.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/packages.png"><img src="docs/screenshots/packages.png" alt="Packages page"></a><br>
<b>Packages</b><br>
Official repo and AUR packages, pending updates, package dependencies, orphan
cleanup, and one-press system updates.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/plugins.png"><img src="docs/screenshots/plugins.png" alt="Plugins page"></a><br>
<b>Plugins</b><br>
Manage built-in and third-party shell plugins — enable/disable, check updates,
verify marketplace status, and install from git URLs.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<a href="docs/screenshots/usage.png"><img src="docs/screenshots/usage.png" alt="Agent usage page"></a><br>
<b>Agent Usage</b><br>
Live rate limits, 7-day activity, and model breakdown across every active
coding agent, with provider switching and multi-account management for Claude,
Codex, and Grok.
</td>
<td width="50%" valign="top">
<a href="docs/screenshots/configs.png"><img src="docs/screenshots/configs.png" alt="Configs page"></a><br>
<b>Configs</b><br>
In-place editors for <b>Herdr</b> (including theme sync), <b>tmux</b>, and
<b>Neovim</b>, with quick jumps into each config file.
</td>
</tr>
</table>

## Keyboard Shortcuts

| Keys | Action |
| --- | --- |
| `↑` / `↓` or `j` / `k` | Move between settings |
| `←` / `→` or `h` / `l` | Adjust sliders, switches, and pickers |
| `Alt+↑` / `Alt+↓` | Switch pages in sidebar order |
| `/` | Focus search |
| `Enter` / `Space` | Activate the selected row |
| `Ctrl+Backspace` | Undo all tracked changes (asks first) |
| `Esc` | Clear search or close window |

## Bar Button Badge

By default, the gear widget in the bar surfaces three subtle indicators (hovering always shows full details):

- **No network** — click jumps straight to **Network**
- **Low battery (≤ 10%)** on laptop or Bluetooth peripherals — click jumps to **Power** or **Bluetooth**
- **Active switch count** — how many of Night light, Do not disturb, and Stay awake are on

Toggle any of these in **OmaControl → Settings**, or from a terminal:

```sh
omarchy bar set io.github.robbybobby77.omacontrol showActiveSwitchCount false --json
omarchy bar set io.github.robbybobby77.omacontrol showNetworkWarning false --json
omarchy bar set io.github.robbybobby77.omacontrol showBatteryWarnings false --json
```

## How It Writes

OmaControl never parses and rewrites your hand-written configs:

- **Hyprland settings** apply live via `hyprctl eval` and persist in a dedicated `~/.config/hypr/omacontrol.lua`, loaded from a single `require` line in `hyprland.lua`.
- **Keybindings** live inside a clearly marked block in `bindings.lua`; everything outside the markers is untouched.
- **App configs** (Herdr, tmux, Neovim) are updated one key at a time in place, preserving comments and formatting.
- **Safety net**: Before the first write to any hand-written file, OmaControl saves a `<file>.omacontrol.bak` copy, validates every write in its native format, and rolls back automatically on failure.

## Requirements

Only `jq` is strictly required. Every other tool is optional — pages whose underlying tool is missing say so gracefully without errors:

`pactl` (Sound) · `nmcli` (Network) · `bluetoothctl` (Bluetooth) · `upower` & `powerprofilesctl` (Power) · `timedatectl` (Date & Region) · `lsblk`, `df`, `smartctl`, `snapper` (Storage) · `top` (Processes) · `checkupdates`, `expac`, `yay` (Packages) · `fastfetch` (About) · `xkbcli` (Keyboard validation) · `curl` (News & Marketplace).

## License

MIT — see [LICENSE](LICENSE). Originally based on OmaControl by Tobias Wiking.
