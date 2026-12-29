# surface-pro-7-linux-fedora

Personal configuration backup and system notes for running Fedora Linux (GNOME on Wayland) as a daily-driver convertible/tablet on a fanless Microsoft Surface Pro 7.

## Why This Exists

A 2019 fanless Surface Pro 7 with 8 GB of RAM had become sluggish, hot under light load, and short on battery under Windows 11. Moving it to Fedora with the `linux-surface` kernel cut background OS overhead substantially—making everyday browsing, handwriting notes, and split-screen work noticeably snappier with much better battery life.

The catch on Linux convertibles is the last 15% of hardware and touch ergonomics: thermal caps for a fanless chassis, touch calibration through a matte screen protector, suspend/resume input quirks, Wayland on-screen keyboard behavior, and audio clock sync. This repository keeps every working config, calibration file, and preset version-controlled so the machine stays reproducible across updates or reinstalls.

## Screenshots

| Desktop | Docked On-Screen Keyboard (Gboard-style) |
| :---: | :---: |
| ![Desktop with floating Dash to Dock](assets/desktop.png) | ![Docked 3-page Gboard GJS OSK](assets/osk.png) |

| Overview | App Grid (Native Linux + Waydroid Android) |
| :---: | :---: |
| ![GNOME 51 Overview](assets/overview.png) | ![GNOME 51 App Grid](assets/apps.png) |

## Hardware & Environment

| Component | Value |
| :--- | :--- |
| Device | Microsoft Surface Pro 7 (Intel Core i5-1035G4 fanless, 8 GB RAM) |
| OS | Fedora 45 |
| Kernel | `linux-surface` (`7.3.4-2.surface.fc45`) |
| Touch / Stylus | `iptsd` (`3.1.1`) + `libwacom-surface` (`2.20.0`) |
| Desktop | GNOME Shell `51.1` (Wayland) |
| Kernel Cmdline | `i915.enable_psr=0` (prevents Ice Lake panel self-refresh flicker/image retention) |

## Capabilities & Hardware Status

- **Working well:** Multi-touch (calibrated through a matte/paper-like screen protector), palm rejection, Surface Pen (pressure + eraser), Type Cover keyboard/touchpad, Wi-Fi, Bluetooth, audio (PipeWire/ALC274), accelerometer auto-rotate (`iio-sensor-proxy`), battery reporting (`surface_aggregator`), fanless thermal management (`thermald` + RAPL cap), external USB-C displays, and on-demand Android apps via Waydroid.
- **Note-taking & Surface Pen:** Handled by `iptsd` (`IPTSD Virtual Stylus 045E:099F`) + `libwacom-surface` with `99-ignore-raw-ipts.rules` preventing `libinput` from grabbing the raw HID node. `DisableOnPalm = true` and `DisableOnStylus = true` give clean hardware palm rejection in **Rnote** (GTK4 vector canvas) over a paper-like screen protector.
- **Android Apps (Waydroid):** Runs LineageOS with GAPPS (`waydroid 1.6.3`), Intel Mesa/Vulkan GPU acceleration (`renderD128`), and `libndk_translation` for ARM64/ARM32 app compatibility (Play Store, streaming apps, etc.). `waydroid-container.service` is kept disabled at boot (launched on-demand, `suspend_action = freeze`) so Android uses zero RAM or battery when not needed.
- **Wireless Display Streaming (Sunshine / Moonlight):** Tested self-hosted Sunshine (Flatpak) paired with a `vkms` virtual 1920x1080 extended display to stream to a Moonlight client/projector. Left `sunshine.service` disabled by default to avoid background encoding overhead on the fanless 8 GB chassis and Wayland portal/firewall friction—see [lessons-learned.md](notes/lessons-learned.md) for details.
- **Caveats:** Firmware only exposes `s2idle` sleep; `suspend-then-hibernate` requires disabling Secure Boot (or encrypted swap) because kernel lockdown blocks unencrypted swapfile hibernation.
- **Not working:** Internal front/rear Intel IPU3 cameras (upstream Linux limitation on the SP7).

## Repository Layout

- `system/iptsd/` — `iptsd.conf`, `50-surface-pro-7.conf` (`045E:099F` activation/deactivation thresholds), and `91-calibration-045E-099F.conf` (13,939-sample calibration for a paper-like screen protector with edge-tap overshoot).
- `system/thermald/` — Fanless SP7 `thermal-conf.xml` (`SEN1=47C`, `SEN3=48C`, `x86_pkg_temp=72C`).
- `system/systemd/` & `system/bin/` — `surface-rapl-cap.service` (`PL1=12W`, `PL2=20W` cap) and `surface-touch-keepalive.service` (idle `uinput` placeholder so Mutter keeps `WL_SEAT_CAPABILITY_TOUCH` alive across `iptsd` resume restarts).
- `system/systemd-sleep/` — `99-iptsd-cleanup` post-resume hook to stop stale `iptsd@` units and re-apply the RAPL cap.
- `system/chrony/` — `10-makestep.conf` (`makestep 1.0 -1`) so `chronyd` steps instead of slewing `CLOCK_MONOTONIC` at -8.33% after sleep/dual-boot (which causes PipeWire ALSA XRuns).
- `system/tuned/` & `system/modprobe/` — `surface-balanced` tuned profile (`[audio] timeout=0`) and `snd-hda-powersave.conf` to avoid HDA codec wakeup pops.
- `system/udev/` — `99-ignore-raw-ipts.rules` so `libinput` ignores the raw stylus HID node while `iptsd` handles it.
- `user/pipewire/` & `user/wireplumber/` — Buffer/quantum defaults (`1024/48000`) and ALSA headroom (`1024`, idle suspend disabled).
- `user/gjs-osk/` — Docked 3-page Gboard-style layout (`ABC`, `?123`, `=\<`) and GNOME 51 touch/modifier/modal-auth fixes on top of `gjs-osk`.
- `user/brave/` — Native Wayland + touch flags (`--ozone-platform=wayland`, `--touch-events=enabled`, overscroll history navigation).
- `user/dconf/` — Exported `dconf` presets for GNOME tablet settings, `TouchUp`, `Dash to Dock`, `Tiling Shell`, `GJS OSK`, and `Live Lock Screen`.
- `user/live-lockscreen/` — Dark forest-green `.unlock-dialog` stylesheet.
- `scripts/snapshot.sh` — Copies sanitized configs from the live machine back into this repo.
- `scripts/apply.sh` — Applies system and/or user configs selectively (`--dry-run`, `--system`, `--user`, `--brave`, `--all`).
- `notes/lessons-learned.md` — Root-cause notes on the bugs hit along the way and the trade-offs behind the final stack.

## GNOME Extensions Used

All extensions below run on GNOME Shell 51:

- **GJS OSK** (`gjsosk@vishram1123.com`, GNOME 51 `main` build + local docked Gboard overlay) — Replaces GNOME 51's built-in OSK (which hits `ui/keyboard.js` crashes and misses Chromium/Electron text fields).
- **TouchUp** (`touchup@mityax`) — Bottom gesture navigation bar, edge back swipes, top-bar swipe-down menus, and floating screen-rotate button (with its built-in OSK sub-features disabled so it does not conflict with GJS OSK).
- **Dash to Dock** (`dash-to-dock@micxgx.gmail.com`) — Floating regular auto-hide bottom dock with 48px touch targets.
- **Tiling Shell** (`tilingshell@ferrarodomenico.com`) — Touch-friendly split-screen layouts.
- **Live Lock Screen** (`live-lockscreen@nick-redwill`, requires `mpv`) — Custom lock screen background with prompt blur transition.

## How This Was Built

The diagnostics, configuration scripts, custom GJS OSK patches, and verification harnesses were developed iteratively using an AI coding agent directly on the device. Rather than applying blind forum tweaks, the workflow focused on reading live telemetry (`journalctl`, `pw-top`, `/proc/asound`, `chronyc`, `iptsd-calibrate`, thermal sensors), isolating root causes, discarding brittle workarounds when simpler system-level fixes worked better, and verifying GNOME Shell UI changes end-to-end inside an isolated headless `gnome-shell --headless` compositor before deploying to the live session.

## Usage

### Preview or apply configs

```bash
# Preview what would be copied/loaded without changing anything
./scripts/apply.sh --all --dry-run

# Apply user-space GNOME/Wayland/PipeWire/Brave settings only
./scripts/apply.sh --user --brave

# Apply system-level thermal, iptsd, keepalive, chrony, tuned, udev, and sleep configs (uses sudo)
./scripts/apply.sh --system
```

### Sync live machine changes back into this repo

Whenever settings are adjusted on the tablet, run:

```bash
./scripts/snapshot.sh
git diff
```

Then review the diff and commit.
