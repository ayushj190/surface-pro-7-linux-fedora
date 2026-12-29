#!/usr/bin/env bash
# Sync sanitized live Surface Pro 7 configs from this machine into the repository.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

copy_if_exists() {
    local src="$1"
    local dst="$2"
    if [ -f "$src" ]; then
        mkdir -p "$(dirname "$dst")"
        cp "$src" "$dst"
    else
        echo "Skipping missing file: $src" >&2
    fi
}

echo "Snapshotting system configs..."
copy_if_exists /etc/iptsd.conf "$REPO_ROOT/system/iptsd/iptsd.conf"
copy_if_exists /etc/iptsd.d/50-surface-pro-7.conf "$REPO_ROOT/system/iptsd/50-surface-pro-7.conf"
copy_if_exists /etc/iptsd.d/91-calibration-045E-099F.conf "$REPO_ROOT/system/iptsd/91-calibration-045E-099F.conf"
copy_if_exists /etc/udev/rules.d/99-ignore-raw-ipts.rules "$REPO_ROOT/system/udev/99-ignore-raw-ipts.rules"
copy_if_exists /etc/thermald/thermal-conf.xml "$REPO_ROOT/system/thermald/thermal-conf.xml"
copy_if_exists /etc/systemd/system/surface-rapl-cap.service "$REPO_ROOT/system/systemd/surface-rapl-cap.service"
copy_if_exists /etc/systemd/system/surface-touch-keepalive.service "$REPO_ROOT/system/systemd/surface-touch-keepalive.service"
copy_if_exists /usr/local/bin/surface-touch-keepalive.py "$REPO_ROOT/system/bin/surface-touch-keepalive.py"
copy_if_exists /usr/lib/systemd/system-sleep/99-iptsd-cleanup "$REPO_ROOT/system/systemd-sleep/99-iptsd-cleanup"
copy_if_exists /etc/chrony.d/10-makestep.conf "$REPO_ROOT/system/chrony/10-makestep.conf"
copy_if_exists /etc/modprobe.d/snd-hda-powersave.conf "$REPO_ROOT/system/modprobe/snd-hda-powersave.conf"
copy_if_exists /etc/tuned/profiles/surface-balanced/tuned.conf "$REPO_ROOT/system/tuned/surface-balanced/tuned.conf"

echo "Snapshotting user configs..."
copy_if_exists "$HOME/.config/brave-flags.conf" "$REPO_ROOT/user/brave/brave-flags.conf"
copy_if_exists "$HOME/.config/pipewire/pipewire.conf.d/10-audio-buffer.conf" "$REPO_ROOT/user/pipewire/pipewire.conf.d/10-audio-buffer.conf"
copy_if_exists "$HOME/.config/pipewire/pipewire-pulse.conf.d/10-browser-audio.conf" "$REPO_ROOT/user/pipewire/pipewire-pulse.conf.d/10-browser-audio.conf"
copy_if_exists "$HOME/.config/wireplumber/wireplumber.conf.d/50-alsa-headroom.conf" "$REPO_ROOT/user/wireplumber/wireplumber.conf.d/50-alsa-headroom.conf"
copy_if_exists "$HOME/.local/share/gnome-shell/extensions/live-lockscreen@nick-redwill/stylesheet.css" "$REPO_ROOT/user/live-lockscreen/stylesheet.css"

echo "Snapshotting GJS OSK docked Gboard overlay..."
GJSOSK_DIR="$HOME/.local/share/gnome-shell/extensions/gjsosk@vishram1123.com"
copy_if_exists "$GJSOSK_DIR/extension.js" "$REPO_ROOT/user/gjs-osk/extension.js"
copy_if_exists "$GJSOSK_DIR/physicalLayouts.json" "$REPO_ROOT/user/gjs-osk/physicalLayouts.json"
copy_if_exists "$GJSOSK_DIR/stylesheet.css" "$REPO_ROOT/user/gjs-osk/stylesheet.css"

echo "Snapshotting sanitized dconf presets..."
mkdir -p "$REPO_ROOT/user/dconf"
dconf dump /org/gnome/shell/extensions/touchup/ | grep -v "^donations-installation-data=" > "$REPO_ROOT/user/dconf/touchup.ini"
dconf dump /org/gnome/shell/extensions/dash-to-dock/ > "$REPO_ROOT/user/dconf/dash-to-dock.ini"
dconf dump /org/gnome/shell/extensions/tilingshell/ > "$REPO_ROOT/user/dconf/tilingshell.ini"
dconf dump /org/gnome/shell/extensions/gjsosk/ \
    | sed "s|$HOME|\$HOME|g" \
    | grep -vE "^(keyboard-visible|opened)=" > "$REPO_ROOT/user/dconf/gjsosk.ini"
dconf dump /org/gnome/shell/extensions/live-lockscreen/ \
    | sed "s|$HOME|\$HOME|g" \
    | grep -v "^playlist-last-played=" > "$REPO_ROOT/user/dconf/live-lockscreen.ini"

cat > "$REPO_ROOT/user/dconf/gnome-tablet.ini" << EOF
[desktop/interface]
accent-color=$(gsettings get org.gnome.desktop.interface accent-color)
color-scheme=$(gsettings get org.gnome.desktop.interface color-scheme)
gtk-theme=$(gsettings get org.gnome.desktop.interface gtk-theme)

[desktop/peripherals/keyboard]
delay=$(gsettings get org.gnome.desktop.peripherals.keyboard delay)
repeat=$(gsettings get org.gnome.desktop.peripherals.keyboard repeat)
repeat-interval=$(gsettings get org.gnome.desktop.peripherals.keyboard repeat-interval)

[desktop/a11y/applications]
screen-keyboard-enabled=$(gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled)

[settings-daemon/peripherals/touchscreen]
orientation-lock=$(gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock)

[mutter]
auto-maximize=$(gsettings get org.gnome.mutter auto-maximize)
EOF

echo "Snapshot complete. Run 'git diff' in $REPO_ROOT to review changes."
