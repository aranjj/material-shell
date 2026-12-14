# Material Shell

A Material You desktop shell for **Hyprland (Wayland)** built on **Quickshell (Qt6/QML)** with native PipeWire, MPRIS, UPower, BlueZ, PAM lockscreen, Matugen dynamic theming, desktop icons, interactive widgets, and an agentic assistant.

![Desktop Overview](Preview/desktop.png)

## Previews

| Quick Settings | Notifications & Calendar |
| --- | --- |
| ![Quick Settings](Preview/quicksettings.png) | ![Notifications](Preview/notifications.png) |

| Widgets Drawer | Widget Gallery |
| --- | --- |
| ![Widgets Drawer](Preview/widgets-tab.png) | ![Widget Gallery](Preview/widget-gallery.png) |

| Launcher | Pixel Agent |
| --- | --- |
| ![Launcher](Preview/launcher.png) | ![Assistant](Preview/assistant.png) |

| Settings Center | Wallpaper Picker |
| --- | --- |
| ![Settings](Preview/settings.png) | ![Wallpaper](Preview/wallpaper.png) |

| Lockscreen |
| --- |
| ![Lockscreen](Preview/lockscreen.png) |

## Highlights

- **Three-Island Top Bar**: Distro logo menu, Hyprland workspace indicators, active window title, center clock/weather pill, live MPRIS media pill, and system tray + control indicators.
- **Quick Settings & Notifications**: Merged or standalone control center with brightness/volume sliders, microphone OSD, dark-mode toggle, power profile switcher (`power-saver` / `balanced` / `performance`), Wi-Fi, Bluetooth, Audio, and Notifications + Calendar panels.
- **Widget System & Desktop Icons**: Grid-snapping desktop & drawer widgets (At a Glance, Clock, Weather, Calendar, Media, Battery, System, Tasks, Timer/Stopwatch, Notes) alongside interactive `~/Desktop` icons (drag-to-move, marquee multi-select, keyboard arrow/Enter navigation, right-click Rename / Move to Trash, and Modules toggle).
- **Dock & Launcher**: Pinned/running apps with monochrome tonal icon theming, hover tooltips, right-click actions, centered Launcher/App Drawer, Clipboard/Emoji pickers, and Screenshot/Recorder tools.
- **Pixel Agent**: Assistant drawer supporting Codex CLI, Ollama, LM Studio / Local API, and Cloud API with allowlisted desktop actions (`brightness`, `volume`, `mute`, `media`, `open_url`, `launch_app`, `theme`, `nightlight`, `wifi`, `bluetooth`, `dnd`, `power_profile`, `wallpaper`, `workspace`, `screenshot`) and optional online lookup (`web_search`).
- **Lockscreen**: PAM-authenticated Wayland session lock (`WlSessionLock`) with customizable clock styles, weather, media card, and quick power controls.

## Structure

- `quickshell/` — Quickshell configuration, QML components, services, widgets, and helper scripts
- `hypr/` — Hyprland Lua configuration (`hyprlua`), keybindings, visuals, and titlebar rules
- `matugen/` — Matugen dynamic Material You color templates and hooks
- `kitty/` — Kitty terminal config and Matugen palette include
- `xdg-desktop-portal/` — Portal configuration for Hyprland
- `Preview/` — Screenshots of the running shell
- `install.sh` — Interactive/CLI installer (`./install.sh --deps`)

## Installation

```bash
git clone https://github.com/aranjj/Material-Shell.git
cd Material-Shell
./install.sh --deps
```

Options:
- `-d, --deps` — Install missing Arch/CachyOS & AUR packages (`quickshell`, `matugen-bin`, `awww-git`, `hyprlua`, `ttf-material-symbols-rounded`, etc.)
- `-y, --yes` — Run non-interactively
- `-l, --link` — Symlink modules into `~/.config/` instead of copying
- `-n, --no-backup` — Skip backing up existing `~/.config/` folders
- `--dry-run` — Preview actions without modifying files
