#!/usr/bin/env bash
# Sync GTK 1 / 2 / 3 / 4 imports, active theme names, and gsettings after Matugen runs.
set -euo pipefail

MODE="${1:-dark}"
[ "$MODE" = "light" ] || MODE="dark"

HOME_DIR="${HOME:-/home/$USER}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME_DIR/.config}"

if [ "$MODE" = "dark" ]; then
    GTK_THEME="adw-gtk3-dark"
    GTK2_THEME="Breeze-Dark"
    PREFER_DARK="true"
else
    GTK_THEME="adw-gtk3"
    GTK2_THEME="Breeze"
    PREFER_DARK="false"
fi

# 1. Ensure GTK 3 & GTK 4 css files import Matugen's colors.css directly (no stale symlinks)
for dir in "$CONFIG_DIR/gtk-3.0" "$CONFIG_DIR/gtk-4.0"; do
    mkdir -p "$dir"
    for f in gtk.css gtk-dark.css; do
        target="$dir/$f"
        if [ -L "$target" ] || [ ! -f "$target" ] || ! grep -q 'colors\.css' "$target" 2>/dev/null; then
            rm -f "$target"
            printf '@import url("colors.css");\n' > "$target"
        fi
    done

    ini="$dir/settings.ini"
    if [ -f "$ini" ]; then
        if grep -q '^gtk-theme-name=' "$ini"; then
            sed -i "s|^gtk-theme-name=.*|gtk-theme-name=${GTK_THEME}|" "$ini"
        else
            printf 'gtk-theme-name=%s\n' "$GTK_THEME" >> "$ini"
        fi
        if grep -q '^gtk-application-prefer-dark-theme=' "$ini"; then
            sed -i "s|^gtk-application-prefer-dark-theme=.*|gtk-application-prefer-dark-theme=${PREFER_DARK}|" "$ini"
        else
            printf 'gtk-application-prefer-dark-theme=%s\n' "$PREFER_DARK" >> "$ini"
        fi
    else
        printf '[Settings]\ngtk-theme-name=%s\ngtk-application-prefer-dark-theme=%s\n' "$GTK_THEME" "$PREFER_DARK" > "$ini"
    fi
done

# 2. Ensure GTK 2 uses an installed base theme and includes ~/.gtkrc-2.0.matugen
GTKRC2="$HOME_DIR/.gtkrc-2.0"
GTK2_INCLUDE="include \"${HOME_DIR}/.gtkrc-2.0.matugen\""
touch "$GTKRC2"
if grep -q '^gtk-theme-name=' "$GTKRC2"; then
    sed -i "s|^gtk-theme-name=.*|gtk-theme-name=\"${GTK2_THEME}\"|" "$GTKRC2"
else
    printf 'gtk-theme-name="%s"\n' "$GTK2_THEME" >> "$GTKRC2"
fi
if ! grep -Fq "$GTK2_INCLUDE" "$GTKRC2"; then
    printf '%s\n' "$GTK2_INCLUDE" >> "$GTKRC2"
fi

# 3. Sync gsettings (GTK3/4, Libadwaita, xdg-desktop-portal-gtk) & xsettingsd
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme "prefer-$MODE" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME" 2>/dev/null || true
fi
pkill -HUP xsettingsd 2>/dev/null || true
