# Lessons Learned

Notes on the specific issues hit while setting up Fedora GNOME 51 on a fanless Surface Pro 7, and what actually fixed them.

## 1. Fanless Thermal Throttling vs. Charging Heat

The Core i5-1035G4 Surface Pro 7 is fanless. Out of the box on Linux, Intel RAPL limits can spike far above what the chassis can dissipate—especially while charging over USB-C and driving an external monitor—eventually hitting `PROCHOT` and dropping clocks to 200 MHz.

- **What went wrong first:** Setting `thermald` chassis trip points too low (`SEN1=42C`, `SEN3=43C`) with `tuned` on `powersave` backfired. Simply charging the battery warms `SEN1` to ~42C at idle, causing `thermald` to ratchet Intel RAPL `PL1` down to **3.0 W** (871–1100 MHz) even while `x86_pkg_temp` was only 48C.
- **What worked:** Capping sustained/burst power cleanly via `surface-rapl-cap.service` (`PL1=12W`, `PL2=20W`), raising `thermald` trip points to `SEN1=47C`, `SEN3=48C`, `x86_pkg_temp=72C`, and running a balanced `tuned` profile (`surface-balanced`).

## 2. `iptsd` Touch Calibration, Screen Protectors, and Edge Taps

- **Paper-like screen protector:** `iptsd 3.1.1` ships without a dedicated preset for `045E:099F` and defaults to `ActivationThreshold=40` / `DeactivationThreshold=36`, causing dropped drags. Over-lowering thresholds (`11/7` + `SizeMin=0.12`) caused phantom touches and random context menus. Keeping `ActivationThreshold=17` / `DeactivationThreshold=13` and running `iptsd-calibrate` (~14k samples) produced clean tracking (`SizeMax=5.800`, `AspectMax=5.100`).
- **Maximized top-right close button (`X`) not registering:** `iptsd-calibrate`'s `2mm` preset sets `SizeMin=0.600` (nearly 3x stock `0.22`). Tapping a maximized window's `X` flush against the right bezel clips half the fingertip off the sensor grid, dropping the blob size below `0.600`. Lowering `SizeMin` to `0.250` and raising `Overshoot` to `0.50` in `91-calibration-045E-099F.conf` restored reliable edge taps without bringing back phantom touches.
- **Apps losing touch after sleep:** Across suspend/resume, `iptsd` briefly restarts (~100 ms), during which the virtual touchscreen disappears and Mutter drops `WL_SEAT_CAPABILITY_TOUCH` on Wayland—causing Chromium/Electron apps (Brave, Antigravity) to ignore touch until restarted. `surface-touch-keepalive.service` holds an idle `uinput` touchscreen placeholder so `wl_seat` never loses touch capability during resume, while `99-iptsd-cleanup` stops stale `iptsd@` units and restores the RAPL cap.

## 3. On-Screen Keyboard on GNOME 51 Wayland

- **Why GNOME's built-in OSK was replaced:** On GNOME Shell 51, stock `ui/keyboard.js` hits disposed `KeyContainer`/`AspectContainer` errors, and Chromium/Electron Wayland IME flags (`--enable-wayland-ime`, `--gtk-version=4`) intermittently froze touch input in Brave.
- **What worked:** Keeping `screen-keyboard-enabled=false`, removing experimental Wayland IME/GTK4 flags from Brave, disabling TouchUp's native OSK sub-features, and using **GJS OSK** (GNOME 51 `main` build) with a custom docked 3-page Gboard layout (`user/gjs-osk/`):
  - Clean `ABC` page (number row + QWERTY + bottom bar), `?123` one-tap symbols page, and `=\<` F-keys/navigation/modifiers page, flush-docked at the bottom with a 20px chin above TouchUp's swipe bar.
  - Fixed upstream `keycodes` in-place mutation on page rebuilds, added per-slot touch tracking so slight finger drift on a matte protector doesn't miss taps or trigger runaway key-repeat, queued + staggered `sendKey` modifier timing (`Shift` + key) so symbols don't drop Shift in Brave/Electron, released held modifiers on page switch/close, and wired touch auto-open for native GNOME Shell `St.Entry`/`St.PasswordEntry` modals (such as Polkit auth prompts).

## 4. Audio Micro-Stuttering (PipeWire ALSA XRuns via `chronyd` Clock Slew)

- **Symptom:** YouTube audio in Brave stuttered every ~0.6 seconds with `ERR` climbing ~2/sec on `alsa_output.pci-0000_00_1f.3.analog-stereo` in `pw-top` while Brave itself reported `ERR=0` and CPU usage was near zero. Increasing PipeWire quantum/headroom did not stop it.
- **Root cause:** Inspecting `/proc/asound/card0/pcm0p/sub0/status` showed `hw_ptr` advancing at **52,363 Hz** (exact `12/11 = 1.0909x` of 48 kHz), and comparing `CLOCK_MONOTONIC` vs `CLOCK_MONOTONIC_RAW` confirmed a `1.090909` ratio. Because dual-boot/local-TZ RTC left the clock ~2 hours fast and Fedora's default `makestep 1.0 3` only steps during the first 3 NTP updates at boot, `chronyd` locked `CLOCK_MONOTONIC` into a **-8.33% slew** for 24 hours. The Realtek ALC274 crystal stayed at true 48 kHz, outrunning PipeWire's DLL clock tracker and forcing an ALSA XRun every 0.59 seconds.
- **Fix:** Added `/etc/chrony.d/10-makestep.conf` (`makestep 1.0 -1`) so `chronyd` steps whenever offset exceeds 1 second, paired with a `surface-balanced` tuned profile (`[audio] timeout=0`) and clean PipeWire/WirePlumber buffer settings. After `chronyc makestep`, `CLOCK_MONOTONIC_RAW / CLOCK_MONOTONIC` returned to `1.000001` and `pw-top` `ERR` dropped to `0`.
