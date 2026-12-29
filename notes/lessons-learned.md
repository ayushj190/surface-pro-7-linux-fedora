# Lessons Learned

Root-cause notes on the specific hardware, kernel, compositor, and UX problems hit while setting up Fedora GNOME 51 on a fanless Surface Pro 7, including approaches that were tested and intentionally dropped.

## 1. Fanless Thermal Throttling, USB-C Charging Heat, and Display Flicker

The Core i5-1035G4 Surface Pro 7 is fanless. Out of the box on Linux, Intel RAPL limits can spike far above what the magnesium chassis can dissipate—especially while charging over USB-C and driving an external monitor—leading to `PROCHOT` throttling (200 MHz) and temporary LCD flicker/image retention when heat-soaked.

- **What went wrong first:** Setting `thermald` chassis trip points too aggressively (`SEN1=42C`, `SEN3=43C`) alongside `tuned` `powersave` backfired. Simply charging the battery warms `SEN1` to ~42C at idle, causing `thermald` to ratchet Intel RAPL `PL1` all the way down to **3.0 W** (871–1100 MHz) while `x86_pkg_temp` was only 48C.
- **What worked:** Capping sustained/burst power cleanly via `surface-rapl-cap.service` (`PL1=12W`, `PL2=20W`), raising `thermald` trip points to `SEN1=47C`, `SEN3=48C`, `x86_pkg_temp=72C`, running a balanced `tuned` profile (`surface-balanced`), and passing `i915.enable_psr=0` on the kernel cmdline to eliminate Ice Lake Panel Self-Refresh flicker.

## 2. `iptsd` Touch Calibration, Paper-Like Screen Protector, and Edge Taps

- **Light-drag breakups:** `iptsd 3.1.1` ships without a dedicated preset for `045E:099F` and defaults to `ActivationThreshold=40` / `DeactivationThreshold=36` (a narrow 4-unit hysteresis band at high pressure), causing light scrolls and drags to drop contact repeatedly.
- **Over-tuning backfire:** Dropping thresholds too low (`11/7` + `SizeMin=0.12`) introduced phantom touches and spontaneous right-click context menus in Brave. Keeping `ActivationThreshold=17` / `DeactivationThreshold=13` and running a 13,939-sample `iptsd-calibrate` pass through the matte screen protector gave clean tracking (`SizeMax=5.800`, `AspectMax=5.100`).
- **Maximized top-right close button (`X`) not registering:** After calibration, tapping the `X` on a maximized window stopped working while minimize/unmaximize and windowed `X` still worked. Testing in an isolated headless GNOME Shell ruled out TouchUp and all other extensions immediately. The culprit was `iptsd-calibrate`'s `2mm` preset setting `SizeMin=0.600` (nearly 3x stock `0.22`): tapping flush against the right bezel clips half the fingertip off the digitizer grid, shrinking the blob below `0.600`. Lowering `SizeMin` to `0.250` and raising `Overshoot` to `0.50` in `91-calibration-045E-099F.conf` fixed edge/corner taps without bringing back phantom touches.
- **Apps losing touch after sleep:** Across suspend/resume, `iptsd` restarts briefly (~100 ms), during which the virtual touchscreen disappears and Mutter drops `WL_SEAT_CAPABILITY_TOUCH` on Wayland—causing Chromium/Electron apps (Brave, Antigravity) to ignore touch until restarted. `surface-touch-keepalive.service` holds an idle `uinput` touchscreen placeholder so `wl_seat` never loses touch capability during resume, while `99-iptsd-cleanup` clears stale `iptsd@` units and re-applies the RAPL cap.

## 3. Surface Pen & Note-Taking Setup

- Pairing `kernel-surface` + `iptsd` (`IPTSD Virtual Stylus 045E:099F`) + `libwacom-surface` gives pressure sensitivity and eraser support out of the box, provided `99-ignore-raw-ipts.rules` stops `libinput` from binding the raw stylus HID node alongside `iptsd`.
- `DisableOnPalm = true` and `DisableOnStylus = true` in `50-surface-pro-7.conf` handle touch rejection cleanly when resting a hand on the screen while writing in **Rnote** (`0.14.2`, GTK4 vector canvas).

## 4. On-Screen Keyboard Iteration (What Failed vs. What Stuck)

Getting a dependable Wayland OSK took several distinct architectural iterations:

- **What was tried and discarded:**
  - *Custom ChromeOS emulation stack:* A patched `Dash to Panel`, a ~500-line Python `evdev`/`lisgd` gesture daemon, and ~800 lines of a custom GNOME Shell extension monkey-patching `Keyboard.prototype`. Every GNOME update risked breaking internal hooks, edge swipes didn't track 1:1, and forcing `screen-keyboard-enabled=true` caused unwanted popups when the physical Type Cover was attached.
  - *Zero-permission Chromium Material 3 OSK extension:* Prototyped an isolated Closed-Shadow-DOM browser extension (`"permissions": []`) to work around Brave not triggering GNOME's OSK. It worked cleanly inside web pages, but Chromium's security boundary rightly prevents extensions from running on the address bar or `brave://` pages—making it a partial solution.
  - *GNOME 51's built-in OSK + Chromium experimental Wayland IME:* Stock `ui/keyboard.js` hit disposed `KeyContainer`/`AspectContainer` crashes on GNOME 51, and `--enable-wayland-ime` / `--gtk-version=4` intermittently froze touch input in Brave.
- **What stuck:** Stripping out all custom daemons and experimental Brave IME flags, keeping `screen-keyboard-enabled=false`, disabling TouchUp's native OSK sub-features, and using **GJS OSK** (GNOME 51 `main` build) with a focused docked 3-page Gboard overlay (`user/gjs-osk/`):
  - Clean `ABC` page (number row + QWERTY + bottom bar), `?123` one-tap symbols page, and `=\<` F-keys/navigation/modifiers page, docked flush with a 20px bottom chin above TouchUp's swipe-up bar.
  - Fixed upstream `keycodes` in-place mutation during page rebuilds, added per-slot touch tracking so slight finger drift on the matte protector doesn't drop taps or trigger runaway key-repeat, replaced `sendKey` with a queued + staggered modifier pipeline (`Shift` + key) so symbols don't drop Shift in Brave/Electron, released held modifiers on page switch/close, and wired touch auto-open for native GNOME Shell `St.Entry`/`St.PasswordEntry` modals (such as Polkit authentication prompts).
  - Verified all 3 pages, finger-drift taps, modifier release, and modal auto-open via automated virtual touch events (`org.gnome.Mutter.RemoteDesktop`) inside an isolated `gnome-shell --headless` compositor.

## 5. Audio Micro-Stuttering (PipeWire ALSA XRuns via `chronyd` Clock Slew)

- **Symptom:** YouTube audio in Brave stuttered every ~0.6 seconds with `ERR` climbing ~2/sec on `alsa_output.pci-0000_00_1f.3.analog-stereo` in `pw-top`, while Brave itself had `ERR=0` and CPU usage was near zero. Raising PipeWire quantum and ALSA headroom did not stop it.
- **Root cause:** Measuring `/proc/asound/card0/pcm0p/sub0/status` showed `hw_ptr` advancing at **52,363 Hz** (exact `12/11 = 1.0909x` of 48 kHz; at 44.1 kHz it read 48,109 Hz—also exact `12/11`). Comparing `CLOCK_MONOTONIC` vs. `CLOCK_MONOTONIC_RAW` confirmed a `1.090909` ratio. Because a dual-boot local-TZ RTC offset left system time ~2 hours fast and Fedora's default `makestep 1.0 3` only steps during the first 3 NTP updates at boot, `chronyd` locked `CLOCK_MONOTONIC` into a **-8.33% slew** for 24 hours. The Realtek ALC274 crystal stayed at true 48 kHz, outrunning PipeWire's DLL clock tracker and triggering an ALSA XRun every 0.59 seconds.
- **Fix:** Fedora's default `/etc/chrony.conf` does not include `/etc/chrony.d/`, so patching `/etc/chrony.conf` directly with `makestep 1.0 -1`, `maxslewrate 500` (capping slew to 0.05% max, well within PipeWire's DLL range), and `confdir /etc/chrony.d` permanently prevents post-sleep clock slews—paired with the `surface-balanced` tuned profile (`[audio] timeout=0`) and PipeWire/WirePlumber buffer settings. After `chronyc makestep`, `CLOCK_MONOTONIC_RAW / CLOCK_MONOTONIC` returned to `1.000004` and `pw-top` XRuns dropped to `0`.

## 6. Android Apps (Waydroid) and Wireless Streaming Trade-offs (Sunshine / Moonlight)

- **Waydroid on 8 GB RAM:** LineageOS with GAPPS, Intel Mesa/Vulkan GPU passthrough (`renderD128`), and `libndk_translation` lets ARM64/ARM32 Android apps run smoothly alongside native Linux apps. Keeping `waydroid-container.service` disabled at boot (on-demand launch, `suspend_action = freeze`) avoids burning RAM and battery when Android isn't in use.
- **Sunshine / Moonlight experiment:** Tested self-hosted Sunshine (Flatpak) with a `vkms` virtual 1920x1080 extended display to stream wirelessly to a Moonlight client/projector. Between Fedora Wayland portal/firewalld friction, duplicate-port (`48010`) startup conflicts, and the thermal/battery cost of continuous encoding on a fanless 8 GB tablet, it wasn't worth running persistently—so `sunshine.service` was left disabled in favor of USB-C display output or on-demand browser casting.
