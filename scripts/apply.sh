#!/usr/bin/env bash
# Modular helper to apply Surface Pro 7 Fedora configs from this repo.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DRY_RUN=false
DO_SYSTEM=false
DO_USER=false
DO_BRAVE=false

usage() {
    cat << 'EOF'
Usage: ./scripts/apply.sh [OPTIONS]

Options:
  --system    Install system configs (iptsd, thermald, RAPL cap, touch keepalive, chrony, tuned, udev, sleep hook) via sudo
  --user      Install user Wayland env, PipeWire/WirePlumber audio configs, GNOME dconf presets, GJS OSK overlay, and lock screen CSS
  --brave     Install Brave Wayland flags and desktop launcher overrides
  --all       Run --system, --user, and --brave
  --dry-run   Print actions without modifying the system
  -h, --help  Show this help message
EOF
}

if [ $# -eq 0 ]; then
    usage
    exit 0
fi

for arg in "$@"; do
    case "$arg" in
        --system) DO_SYSTEM=true ;;
        --user) DO_USER=true ;;
        --brave) DO_BRAVE=true ;;
        --all) DO_SYSTEM=true; DO_USER=true; DO_BRAVE=true ;;
        --dry-run) DRY_RUN=true ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; usage; exit 1 ;;
    esac
done

run() {
    if $DRY_RUN; then
        echo "[dry-run] $*"
    else
        "$@"
    fi
}

if $DO_SYSTEM; then
    echo "==> Applying system configs (requires sudo)..."
    run sudo install -Dm644 "$REPO_ROOT/system/iptsd/iptsd.conf" /etc/iptsd.conf
    run sudo install -Dm644 "$REPO_ROOT/system/iptsd/50-surface-pro-7.conf" /etc/iptsd.d/50-surface-pro-7.conf
    run sudo install -Dm644 "$REPO_ROOT/system/iptsd/91-calibration-045E-099F.conf" /etc/iptsd.d/91-calibration-045E-099F.conf
    run sudo install -Dm644 "$REPO_ROOT/system/udev/99-ignore-raw-ipts.rules" /etc/udev/rules.d/99-ignore-raw-ipts.rules
    run sudo install -Dm644 "$REPO_ROOT/system/thermald/thermal-conf.xml" /etc/thermald/thermal-conf.xml
    run sudo install -Dm644 "$REPO_ROOT/system/systemd/surface-rapl-cap.service" /etc/systemd/system/surface-rapl-cap.service
    run sudo install -Dm755 "$REPO_ROOT/system/bin/surface-touch-keepalive.py" /usr/local/bin/surface-touch-keepalive.py
    run sudo install -Dm644 "$REPO_ROOT/system/systemd/surface-touch-keepalive.service" /etc/systemd/system/surface-touch-keepalive.service
    run sudo install -Dm755 "$REPO_ROOT/system/systemd-sleep/99-iptsd-cleanup" /usr/lib/systemd/system-sleep/99-iptsd-cleanup
    run sudo install -Dm644 "$REPO_ROOT/system/chrony/10-makestep.conf" /etc/chrony.d/10-makestep.conf
    if $DRY_RUN; then
        echo "[dry-run] Ensure /etc/chrony.conf uses makestep 1.0 -1, maxslewrate 500, and confdir /etc/chrony.d"
    else
        sudo sed -i 's/^makestep .*/makestep 1.0 -1/' /etc/chrony.conf
        grep -q '^maxslewrate ' /etc/chrony.conf || echo 'maxslewrate 500' | sudo tee -a /etc/chrony.conf >/dev/null
        grep -q '^confdir /etc/chrony.d' /etc/chrony.conf || echo 'confdir /etc/chrony.d' | sudo tee -a /etc/chrony.conf >/dev/null
    fi
    run sudo install -Dm644 "$REPO_ROOT/system/modprobe/snd-hda-powersave.conf" /etc/modprobe.d/snd-hda-powersave.conf
    run sudo install -Dm644 "$REPO_ROOT/system/tuned/surface-balanced/tuned.conf" /etc/tuned/profiles/surface-balanced/tuned.conf
    run sudo udevadm control --reload-rules
    run sudo systemctl daemon-reload
    run sudo systemctl enable --now surface-rapl-cap.service surface-touch-keepalive.service
    run sudo systemctl restart thermald.service chronyd.service
    run sudo tuned-adm profile surface-balanced
fi

if $DO_USER; then
    echo "==> Applying user audio and GNOME configs..."
    run install -Dm644 "$REPO_ROOT/user/pipewire/pipewire.conf.d/10-audio-buffer.conf" "$HOME/.config/pipewire/pipewire.conf.d/10-audio-buffer.conf"
    run install -Dm644 "$REPO_ROOT/user/pipewire/pipewire-pulse.conf.d/10-browser-audio.conf" "$HOME/.config/pipewire/pipewire-pulse.conf.d/10-browser-audio.conf"
    run install -Dm644 "$REPO_ROOT/user/wireplumber/wireplumber.conf.d/50-alsa-headroom.conf" "$HOME/.config/wireplumber/wireplumber.conf.d/50-alsa-headroom.conf"

    if $DRY_RUN; then
        echo "[dry-run] dconf load /org/gnome/ < $REPO_ROOT/user/dconf/gnome-tablet.ini"
        echo "[dry-run] dconf load /org/gnome/shell/extensions/touchup/ < $REPO_ROOT/user/dconf/touchup.ini"
        echo "[dry-run] dconf load /org/gnome/shell/extensions/dash-to-dock/ < $REPO_ROOT/user/dconf/dash-to-dock.ini"
        echo "[dry-run] dconf load /org/gnome/shell/extensions/tilingshell/ < $REPO_ROOT/user/dconf/tilingshell.ini"
        echo "[dry-run] dconf load /org/gnome/shell/extensions/gjsosk/ < $REPO_ROOT/user/dconf/gjsosk.ini"
        echo "[dry-run] sed HOME and dconf load /org/gnome/shell/extensions/live-lockscreen/"
        echo "[dry-run] systemctl --user restart pipewire pipewire-pulse wireplumber"
    else
        dconf load /org/gnome/ < "$REPO_ROOT/user/dconf/gnome-tablet.ini"
        dconf load /org/gnome/shell/extensions/touchup/ < "$REPO_ROOT/user/dconf/touchup.ini"
        dconf load /org/gnome/shell/extensions/dash-to-dock/ < "$REPO_ROOT/user/dconf/dash-to-dock.ini"
        dconf load /org/gnome/shell/extensions/tilingshell/ < "$REPO_ROOT/user/dconf/tilingshell.ini"
        sed "s|\$HOME|$HOME|g" "$REPO_ROOT/user/dconf/gjsosk.ini" | dconf load /org/gnome/shell/extensions/gjsosk/
        sed "s|\$HOME|$HOME|g" "$REPO_ROOT/user/dconf/live-lockscreen.ini" | dconf load /org/gnome/shell/extensions/live-lockscreen/
        systemctl --user restart pipewire pipewire-pulse wireplumber || true
    fi

    if [ -d "$HOME/.local/share/gnome-shell/extensions/gjsosk@vishram1123.com" ]; then
        run install -Dm644 "$REPO_ROOT/user/gjs-osk/extension.js" \
            "$HOME/.local/share/gnome-shell/extensions/gjsosk@vishram1123.com/extension.js"
        run install -Dm644 "$REPO_ROOT/user/gjs-osk/physicalLayouts.json" \
            "$HOME/.local/share/gnome-shell/extensions/gjsosk@vishram1123.com/physicalLayouts.json"
        run install -Dm644 "$REPO_ROOT/user/gjs-osk/stylesheet.css" \
            "$HOME/.local/share/gnome-shell/extensions/gjsosk@vishram1123.com/stylesheet.css"
    fi

    if [ -d "$HOME/.local/share/gnome-shell/extensions/live-lockscreen@nick-redwill" ]; then
        run install -Dm644 "$REPO_ROOT/user/live-lockscreen/stylesheet.css" \
            "$HOME/.local/share/gnome-shell/extensions/live-lockscreen@nick-redwill/stylesheet.css"
    fi
fi

if $DO_BRAVE; then
    echo "==> Applying Brave Wayland/touch flags..."
    run install -Dm644 "$REPO_ROOT/user/brave/brave-flags.conf" "$HOME/.config/brave-flags.conf"
    FLAGS="$(tr '\n' ' ' < "$REPO_ROOT/user/brave/brave-flags.conf" | sed 's/[[:space:]]\+$//')"
    if $DRY_RUN; then
        echo "[dry-run] Patch desktop launchers in ~/.local/share/applications/ with: $FLAGS"
    else
        mkdir -p "$HOME/.local/share/applications"
        for f in brave-browser.desktop com.brave.Browser.desktop; do
            if [ -f "/usr/share/applications/$f" ]; then
                sed -e "s|^Exec=/usr/bin/brave-browser-stable %U|Exec=/usr/bin/brave-browser-stable $FLAGS %U|" \
                    -e "s|^Exec=/usr/bin/brave-browser-stable$|Exec=/usr/bin/brave-browser-stable $FLAGS|" \
                    -e "s|^Exec=/usr/bin/brave-browser-stable --incognito|Exec=/usr/bin/brave-browser-stable $FLAGS --incognito|" \
                    "/usr/share/applications/$f" > "$HOME/.local/share/applications/$f"
            fi
        done
        update-desktop-database "$HOME/.local/share/applications/" 2>/dev/null || true
    fi
fi

echo "Done."
