#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════
# Material Shell — Hyprland & Quickshell Desktop Suite Installer
# Deploys quickshell, hypr (hyprlua), matugen, kitty, and portal
# configurations to ~/.config/, initializes Matugen, and checks deps.
# ═══════════════════════════════════════════════════════════════════
set -euo pipefail

if [ -t 1 ]; then
    BOLD="\033[1m"
    DIM="\033[2m"
    CYAN="\033[1;36m"
    GREEN="\033[1;32m"
    YELLOW="\033[1;33m"
    MAGENTA="\033[1;35m"
    RED="\033[1;31m"
    RESET="\033[0m"
else
    BOLD="" DIM="" CYAN="" GREEN="" YELLOW="" MAGENTA="" RED="" RESET=""
fi

info()    { echo -e "${CYAN}ℹ [INFO]${RESET} $*"; }
success() { echo -e "${GREEN}✔ [OK]${RESET} $*"; }
warn()    { echo -e "${YELLOW}▲ [WARN]${RESET} $*"; }
error()   { echo -e "${RED}✖ [ERROR]${RESET} $*" >&2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_HOME="${HOME:-/home/$USER}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$TARGET_HOME/.config}"
DATA_DIR="${XDG_DATA_HOME:-$TARGET_HOME/.local/share}"
STATE_DIR="${XDG_STATE_HOME:-$TARGET_HOME/.local/state}"

DO_BACKUP=true
DO_SYMLINK=false
AUTO_YES=false
INSTALL_DEPS=false
DRY_RUN=false

MODULES=("quickshell" "hypr" "matugen" "kitty" "xdg-desktop-portal")

PACMAN_PKGS=(
    hyprland kitty pipewire wireplumber playerctl cava pavucontrol libcanberra cmake
    brightnessctl networkmanager bluez bluez-utils power-profiles-daemon
    hypridle hyprsunset hyprpicker wf-recorder tesseract zbar grim slurp wl-clipboard
    cliphist libqalculate jq python python-pillow zenity wtype inter-font
    fd libnm python-gobject python-dbus xorg-xcursorgen
    adw-gtk-theme breeze-gtk
)

AUR_CHECKS=(
    "quickshell:qs:quickshell"
    "matugen-bin:matugen:matugen"
    "awww-git:awww:awww"
    "ttf-material-symbols-rounded::Material Symbols Rounded"
)

show_help() {
    echo -e "${BOLD}Material Shell Installer${RESET}

${BOLD}Usage:${RESET}
  ./install.sh [options]

${BOLD}Options:${RESET}
  -y, --yes        Proceed without confirmation prompts
  -d, --deps       Install missing Arch/CachyOS & AUR dependencies
  -l, --link       Symlink module directories instead of copying
  -n, --no-backup  Skip backing up existing ~/.config directories
      --dry-run    Print planned actions without modifying files
  -h, --help       Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes)       AUTO_YES=true; shift ;;
        -d|--deps)      INSTALL_DEPS=true; shift ;;
        -l|--link)      DO_SYMLINK=true; shift ;;
        -n|--no-backup) DO_BACKUP=false; shift ;;
        --dry-run)      DRY_RUN=true; AUTO_YES=true; shift ;;
        -h|--help)      show_help; exit 0 ;;
        *)              error "Unknown option: $1"; show_help; exit 1 ;;
    esac
done

run_cmd() {
    if [ "$DRY_RUN" = true ]; then
        echo -e "  ${DIM}[dry-run]${RESET} $*"
    else
        "$@"
    fi
}

echo -e "${CYAN}${BOLD}"
cat << "EOF"
  __  __       _            _       _   ____  _          _ _ 
 |  \/  | __ _| |_ ___ _ __(_) __ _| | / ___|| |__   ___| | |
 | |\/| |/ _` | __/ _ \ '__| |/ _` | | \___ \| '_ \ / _ \ | |
 | |  | | (_| | ||  __/ |  | | (_| | |  ___) | | | |  __/ | |
 |_|  |_|\__,_|\__\___|_|  |_|\__,_|_| |____/|_| |_|\___|_|_|
EOF
echo -e "${RESET}"
echo -e "${BOLD}Material You Desktop Suite for Hyprland + Quickshell${RESET}"
echo -e "${DIM}Repository: ${SCRIPT_DIR}${RESET}"
echo -e "${DIM}Target:     ${CONFIG_DIR}${RESET}"
[ "$DRY_RUN" = true ] && echo -e "${YELLOW}Mode:       Dry Run (no files modified)${RESET}"
echo ""

# ─────────────────────────────────────────────────────────────────
# 1. Dependency Check / Optional Install
# ─────────────────────────────────────────────────────────────────
echo -e "${MAGENTA}${BOLD}📦 System Dependencies${RESET}"
if command -v pacman >/dev/null 2>&1; then
    MISSING_PACMAN=()
    for pkg in "${PACMAN_PKGS[@]}"; do
        pacman -Qi "$pkg" >/dev/null 2>&1 || MISSING_PACMAN+=("$pkg")
    done

    MISSING_AUR=()
    for entry in "${AUR_CHECKS[@]}"; do
        IFS=":" read -r aur_pkg bin_name font_name <<< "$entry"
        if pacman -Qi "$aur_pkg" >/dev/null 2>&1; then
            continue
        fi
        if [ -n "$bin_name" ] && command -v "$bin_name" >/dev/null 2>&1; then
            continue
        fi
        if [ -n "$font_name" ] && command -v fc-list >/dev/null 2>&1 && fc-list : family | grep -qi "$font_name"; then
            continue
        fi
        MISSING_AUR+=("$aur_pkg")
    done

    if [ ${#MISSING_PACMAN[@]} -eq 0 ] && [ ${#MISSING_AUR[@]} -eq 0 ]; then
        success "All required packages are already installed."
    else
        [ ${#MISSING_PACMAN[@]} -gt 0 ] && echo -e "  ${BOLD}Missing repo packages:${RESET} ${MISSING_PACMAN[*]}"
        [ ${#MISSING_AUR[@]} -gt 0 ] && echo -e "  ${BOLD}Missing AUR packages:${RESET}  ${MISSING_AUR[*]}"
        if [ "$INSTALL_DEPS" = true ]; then
            if [ ${#MISSING_PACMAN[@]} -gt 0 ]; then
                run_cmd sudo pacman -S --needed --noconfirm "${MISSING_PACMAN[@]}"
            fi
            if [ ${#MISSING_AUR[@]} -gt 0 ]; then
                AUR_HELPER=""
                command -v paru >/dev/null 2>&1 && AUR_HELPER="paru"
                [ -z "$AUR_HELPER" ] && command -v yay >/dev/null 2>&1 && AUR_HELPER="yay"
                if [ -n "$AUR_HELPER" ]; then
                    run_cmd "$AUR_HELPER" -S --needed --noconfirm "${MISSING_AUR[@]}"
                else
                    warn "Neither paru nor yay found. Install AUR packages manually: ${MISSING_AUR[*]}"
                fi
            fi
        else
            echo -e "${DIM}Run with ${CYAN}--deps${DIM} to install missing packages automatically.${RESET}"
        fi
    fi
else
    warn "pacman not detected. Ensure Hyprland, Quickshell, Matugen, PipeWire, BlueZ, and brightnessctl are installed."
fi
echo ""

# ─────────────────────────────────────────────────────────────────
# Confirmation
# ─────────────────────────────────────────────────────────────────
if [ "$AUTO_YES" = false ]; then
    echo -ne "${BOLD}Proceed with deploying Material Shell to ${CONFIG_DIR}? [y/N]: ${RESET}"
    read -r response
    case "$response" in
        [yY][eE][sS]|[yY]) echo "" ;;
        *) warn "Installation aborted by user."; exit 0 ;;
    esac
fi

# ─────────────────────────────────────────────────────────────────
# 2. Backup Existing Configurations
# ─────────────────────────────────────────────────────────────────
if [ "$DO_BACKUP" = true ]; then
    BACKUP_TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
    BACKUP_DIR="${TARGET_HOME}/.config_backup_${BACKUP_TIMESTAMP}"
    HAS_BACKUP=false

    for mod in "${MODULES[@]}"; do
        if [ -e "${CONFIG_DIR}/${mod}" ]; then
            if [ "$HAS_BACKUP" = false ]; then
                info "Backing up existing configurations to: ${BACKUP_DIR}"
                run_cmd mkdir -p "$BACKUP_DIR"
                HAS_BACKUP=true
            fi
            run_cmd cp -a "${CONFIG_DIR}/${mod}" "${BACKUP_DIR}/${mod}"
        fi
    done

    [ "$HAS_BACKUP" = true ] && success "Backup saved to ${BACKUP_DIR}"
fi

# ─────────────────────────────────────────────────────────────────
# 3. Create Required User & State Directories
# ─────────────────────────────────────────────────────────────────
info "Ensuring user & state directories exist..."
run_cmd mkdir -p \
    "${CONFIG_DIR}" \
    "${CONFIG_DIR}/theme" \
    "${CONFIG_DIR}/hyprquickshell" \
    "${TARGET_HOME}/Desktop" \
    "${TARGET_HOME}/Pictures/Wallpapers" \
    "${TARGET_HOME}/Pictures/Screenshots" \
    "${STATE_DIR}/pixel-shell" \
    "${DATA_DIR}/hyprquickshell/notes" \
    "${TARGET_HOME}/.cache/matugen"

# ─────────────────────────────────────────────────────────────────
# 4. Deploy Module Configurations
# ─────────────────────────────────────────────────────────────────
for mod in "${MODULES[@]}"; do
    SRC="${SCRIPT_DIR}/${mod}"
    DEST="${CONFIG_DIR}/${mod}"

    if [ ! -d "$SRC" ]; then
        warn "Source module directory missing: ${SRC} (skipping)"
        continue
    fi

    if [ "$DO_SYMLINK" = true ]; then
        info "Symlinking ${mod} -> ${DEST}"
        run_cmd rm -rf "$DEST"
        run_cmd ln -s "$SRC" "$DEST"
        success "Linked ${mod}"
    else
        info "Installing ${mod} -> ${DEST}"
        run_cmd mkdir -p "$DEST"
        if command -v rsync >/dev/null 2>&1; then
            run_cmd rsync -a --delete --exclude '__pycache__' --exclude '*.pyc' --exclude '*.before-*' "$SRC/" "$DEST/"
        else
            run_cmd cp -a "$SRC/." "$DEST/"
        fi
        success "Installed ${mod}"
    fi
done

# ─────────────────────────────────────────────────────────────────
# 5. Adapt User Home Paths on Different Accounts
# ─────────────────────────────────────────────────────────────────
if [ "$DO_SYMLINK" = false ] && [ "$DRY_RUN" = false ] && [ "$TARGET_HOME" != "/home/aran" ]; then
    info "Adapting hardcoded paths to ${TARGET_HOME}..."
    find "${CONFIG_DIR}/quickshell" "${CONFIG_DIR}/hypr" "${CONFIG_DIR}/matugen" "${CONFIG_DIR}/kitty" -type f \
        \( -name "*.qml" -o -name "*.lua" -o -name "*.toml" -o -name "*.conf" -o -name "*.sh" -o -name "*.py" -o -name "*.txt" -o -name "*.json" \) \
        -exec sed -i "s|/home/aran|${TARGET_HOME}|g" {} + 2>/dev/null || true
    success "Home paths adapted."
fi

# ─────────────────────────────────────────────────────────────────
# 6. Script Permissions
# ─────────────────────────────────────────────────────────────────
info "Setting executable permissions on shell & Python helpers..."
if [ "$DRY_RUN" = false ]; then
    chmod +x \
        "${CONFIG_DIR}/quickshell/scripts/"*.sh \
        "${CONFIG_DIR}/quickshell/scripts/"*.py \
        "${CONFIG_DIR}/quickshell/pixel/scripts/"*.py 2>/dev/null || true
fi
success "Script permissions set."

# ─────────────────────────────────────────────────────────────────
# 6b. Native Floating Window Titlebars Plugin (titlebars.so)
# ─────────────────────────────────────────────────────────────────
PLUGIN_DIR="${TARGET_HOME}/.local/lib/pixel-shell"
PLUGIN_DEST="${PLUGIN_DIR}/titlebars.so"
PLUGIN_SRC="${SCRIPT_DIR}/plugins/material-titlebars"
PLUGIN_PREBUILT="${SCRIPT_DIR}/plugins/titlebars.so"
info "Installing native floating window titlebars plugin..."
if [ "$DRY_RUN" = false ]; then
    mkdir -p "$PLUGIN_DIR"
    PLUGIN_INSTALLED=false
    if command -v cmake >/dev/null 2>&1 && [ -f "${PLUGIN_SRC}/CMakeLists.txt" ]; then
        BUILD_TMP="/tmp/pixel-titlebars-build.$$"
        if cmake -B "$BUILD_TMP" -S "$PLUGIN_SRC" -DCMAKE_BUILD_TYPE=Release >/dev/null 2>&1 \
            && cmake --build "$BUILD_TMP" -j"$(nproc 2>/dev/null || echo 2)" >/dev/null 2>&1 \
            && [ -f "${BUILD_TMP}/titlebars.so" ]; then
            cp -f "${BUILD_TMP}/titlebars.so" "$PLUGIN_DEST"
            chmod +x "$PLUGIN_DEST"
            PLUGIN_INSTALLED=true
            # Keep EXPECTED_ABI in load-titlebars.py aligned with the host Hyprland ABI
            if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
                HOST_ABI="$(hyprctl version -j 2>/dev/null | jq -r '.abiHash // empty' 2>/dev/null || true)"
                if [ -n "$HOST_ABI" ] && [ -f "${CONFIG_DIR}/quickshell/pixel/scripts/load-titlebars.py" ]; then
                    sed -i "s|^EXPECTED_ABI = \".*\"|EXPECTED_ABI = \"${HOST_ABI}\"|" "${CONFIG_DIR}/quickshell/pixel/scripts/load-titlebars.py"
                fi
            fi
            success "Built and installed titlebars.so"
        fi
        rm -rf "$BUILD_TMP"
    fi
    if [ "$PLUGIN_INSTALLED" = false ] && [ -f "$PLUGIN_PREBUILT" ]; then
        cp -f "$PLUGIN_PREBUILT" "$PLUGIN_DEST"
        chmod +x "$PLUGIN_DEST"
        PLUGIN_INSTALLED=true
        success "Installed prebuilt titlebars.so"
    fi
    if [ "$PLUGIN_INSTALLED" = true ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -f "${CONFIG_DIR}/quickshell/pixel/scripts/load-titlebars.py" ]; then
        python3 "${CONFIG_DIR}/quickshell/pixel/scripts/load-titlebars.py" || true
    fi
    if [ "$PLUGIN_INSTALLED" = false ]; then
        warn "Could not build or find titlebars.so; floating window decorations may be unavailable."
    fi
fi

# ─────────────────────────────────────────────────────────────────
# 7. Wallpaper & Matugen Initialization
# ─────────────────────────────────────────────────────────────────
WP_FILE="${CONFIG_DIR}/quickshell/wallpaper.txt"
if [ "$DRY_RUN" = false ]; then
    WP_VALID=false
    if [ -f "$WP_FILE" ]; then
        SAVED_WP="$(tr -d '\n' < "$WP_FILE" 2>/dev/null || true)"
        SAVED_WP="${SAVED_WP#file://}"
        [ -n "$SAVED_WP" ] && [ -f "$SAVED_WP" ] && [ -s "$SAVED_WP" ] && WP_VALID=true
    fi

    if [ "$WP_VALID" = false ]; then
        FIRST_WP="$(find "${TARGET_HOME}/Pictures/Wallpapers" "${TARGET_HOME}/Pictures" "/usr/share/backgrounds" "/usr/share/wallpapers" \
            -maxdepth 2 -type f \( -name "*.jpg" -o -name "*.png" -o -name "*.jpeg" -o -name "*.webp" \) 2>/dev/null | sort | head -n 1 || true)"
        if [ -n "$FIRST_WP" ]; then
            echo "file://${FIRST_WP}" > "$WP_FILE"
            success "Configured initial wallpaper: ${FIRST_WP}"
        else
            rm -f "$WP_FILE" 2>/dev/null || true
            info "No wallpaper found yet; Matugen will use the default fallback palette."
        fi
    fi

    if command -v matugen >/dev/null 2>&1 && [ -f "${CONFIG_DIR}/quickshell/scripts/matugen.sh" ]; then
        info "Generating Matugen palette..."
        bash "${CONFIG_DIR}/quickshell/scripts/matugen.sh" >/dev/null 2>&1 || true
        success "Matugen palettes generated."
    elif [ -f "${CONFIG_DIR}/quickshell/scripts/gtk-sync.sh" ]; then
        bash "${CONFIG_DIR}/quickshell/scripts/gtk-sync.sh" dark >/dev/null 2>&1 || true
    fi
fi

# ─────────────────────────────────────────────────────────────────
# Done
# ─────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}${BOLD}🎉 Material Shell Installation Complete!${RESET}"
echo ""
echo -e "${BOLD}Start / Reload:${RESET}"
echo -e "  ${CYAN}hyprctl reload${RESET}"
echo -e "  ${CYAN}qs kill 2>/dev/null || true; qs -d -p ~/.config/quickshell/shell.qml${RESET}"
echo ""
echo -e "${BOLD}Keybindings:${RESET}"
echo -e "  • ${BOLD}Alt + Space${RESET}          : Launcher"
echo -e "  • ${BOLD}Super + Alt + Space${RESET}  : System Menu"
echo -e "  • ${BOLD}Super + A${RESET}            : Pixel Agent"
echo -e "  • ${BOLD}Super + D${RESET}            : Quick Settings"
echo -e "  • ${BOLD}Super + M${RESET}            : Power Menu"
echo -e "  • ${BOLD}Super + V${RESET}            : Clipboard Manager"
echo -e "  • ${BOLD}Super + .${RESET}            : Emoji Picker"
echo -e "  • ${BOLD}Super + W${RESET}            : Wallpaper Picker  (${BOLD}Super + Alt + W${RESET}: Random)"
echo -e "  • ${BOLD}Super + L${RESET}            : Lockscreen"
echo ""
