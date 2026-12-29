# surface-pro-7-linux-fedora

Personal backup of the configs I use to run Fedora Linux (GNOME on Wayland) as a daily-driver convertible/tablet on a fanless Microsoft Surface Pro 7.

Main goal here is keeping the system tweaks, `iptsd` touch calibration, fanless thermal limits, audio/clock fixes, GNOME extension presets, and docked on-screen keyboard layout version-controlled so everything is easy to reproduce or adjust over time.

## Hardware & Environment

| Component | Value |
| :--- | :--- |
| Device | Microsoft Surface Pro 7 (Intel Core i5-1035G4 fanless, 8 GB RAM) |
| OS | Fedora 45 |
| Kernel | `linux-surface` (`7.3.4-2.surface.fc45`) |
| Touch / Stylus | `iptsd` (`3.1.1`) + `libwacom-surface` (`2.20.0`) |
| Desktop | GNOME Shell `51.1` (Wayland) |
| Kernel Cmdline | `i915.enable_psr=0` (avoids Ice Lake panel self-refresh stutter/flicker) |

## Hardware Status

- **Working well:** Multi-touch (including through a paper-like screen protector), palm rejection, Surface Pen (pressure + eraser), Type Cover keyboard/touchpad, Wi-Fi, Bluetooth, audio (PipeWire/ALC274), accelerometer auto-rotate (`iio-sensor-proxy`), battery reporting (`surface_aggregator`), thermal management (`thermald` + RAPL cap), external monitors over USB-C.
- **Caveats:** Only `s2idle` sleep is supported in firmware; `suspend-then-hibernate` requires disabling Secure Boot (or encrypted swap) because kernel lockdown blocks unencrypted swapfile hibernation.
- **Not working:** Internal front/rear Intel IPU3 cameras (upstream Linux limitation on the SP7).

## Repository Layout

- `system/iptsd/` — `iptsd.conf`, `50-surface-pro-7.conf` (`045E:099F` activation/deactivation thresholds), and `91-calibration-045E-099F.conf` (calibrated for a matte/paper-like screen protector with edge-tap overshoot).
- `system/thermald/` — Fanless SP7 `thermal-conf.xml` (`SEN1=47C`, `SEN3=48C`, `x86_pkg_temp=72C`).
- `system/systemd/` & `system/bin/` — `surface-rapl-cap.service` (`PL1=12W`, `PL2=20W` cap) and `surface-touch-keepalive.service` (idle `uinput` placeholder so Mutter keeps `WL_SEAT_CAPABILITY_TOUCH` alive across `iptsd` resume restarts).
- `system/systemd-sleep/` — `99-iptsd-cleanup` post-resume hook to stop stale `iptsd@` units and re-apply the RAPL cap.
- `system/chrony/` — `10-makestep.conf` (`makestep 1.0 -1`) so `chronyd` steps instead of slewing `CLOCK_MONOTONIC` at -8.33% after sleep/dual-boot (which causes PipeWire ALSA XRuns).
- `system/tuned/` & `system/modprobe/` — `surface-balanced` tuned profile (`[audio] timeout=0`) and `snd-hda-powersave.conf` to avoid HDA codec wakeup pops.
- `system/udev/` — `99-ignore-raw-ipts.rules` so `libinput` ignores the raw stylus HID node while `iptsd` handles it.
- `user/pipewire/` & `user/wireplumber/` — Safe buffer/quantum defaults (`1024/48000`) and ALSA headroom (`1024`, suspend disabled).
- `user/gjs-osk/` — Custom docked 3-page Gboard-style layout (`ABC`, `?123`, `=\<`) and GNOME 51 touch/modifier/modal-auth fixes on top of `gjs-osk`.
- `user/brave/` — Native Wayland + touch flags (`--ozone-platform=wayland`, `--touch-events=enabled`, overscroll history navigation).
- `user/dconf/` — Exported `dconf` presets for GNOME tablet settings, `TouchUp`, `Dash to Dock`, `Tiling Shell`, `GJS OSK`, and `Live Lock Screen`.
- `user/live-lockscreen/` — Optional dark forest-green lock screen stylesheet.
- `scripts/snapshot.sh` — Copies sanitized configs from the live machine back into this repo.
- `scripts/apply.sh` — Applies system and/or user configs selectively (`--dry-run`, `--system`, `--user`, `--brave`, `--all`).
- `notes/lessons-learned.md` — Notes on the specific bugs hit along the way and what actually fixed them.

## GNOME Extensions Used

All extensions below run on GNOME Shell 51:

- **GJS OSK** (`gjsosk@vishram1123.com`, GNOME 51 `main` build + local docked Gboard overlay) — Replaces GNOME 51's built-in OSK (which has `ui/keyboard.js` crashes and misses Chromium/Electron fields).
- **TouchUp** (`touchup@mityax`) — Bottom gesture navigation bar, edge back swipes, top-bar swipe-down menus, and floating screen-rotate button (with its built-in OSK sub-features disabled so it does not clash with GJS OSK).
- **Dash to Dock** (`dash-to-dock@micxgx.gmail.com`) — Floating regular auto-hide bottom dock with 48px touch targets.
- **Tiling Shell** (`tilingshell@ferrarodomenico.com`) — Touch-friendly split-screen layouts.
- **Live Lock Screen** (`live-lockscreen@nick-redwill`, requires `mpv`) — Custom lock screen background with prompt blur transition.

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
