pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string wallpaperTxtPath: homeDir + "/.config/quickshell/wallpaper.txt"
    readonly property string colorsJsonPath: Theme.colorsFilePath
    readonly property string matugenConfigPath: homeDir + "/.config/matugen/config.toml"

    property real glanceX: Theme.desktopLeftMargin
    property real glanceY: Theme.desktopTopMargin
    property real glanceW: Theme.desktopMaxWidth
    property real glanceH: Theme.fontDisplay + Theme.spaceXs + Theme.fontBody + Theme.spaceSm
    property real screenW: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].width > 0) ? Quickshell.screens[0].width : 1920
    property real screenH: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].height > 0) ? Quickshell.screens[0].height : 1080
    property bool isDark: Theme.isDark
    property bool generating: false
    property string currentWallpaper: ""

    onIsDarkChanged: console.log("QS_DEBUG [ThemeMode]", "isDark=" + isDark)
    onCurrentWallpaperChanged: if (currentWallpaper) console.log("QS_DEBUG [ThemeMode]", "wallpaper=" + currentWallpaper)
    onGeneratingChanged: console.log("QS_DEBUG [ThemeMode]", "generating=" + generating)

    Connections {
        target: Theme
        function onIsDarkChanged() {
            root.isDark = Theme.isDark;
        }
    }

    FileView {
        id: wallFile
        path: root.wallpaperTxtPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    onLoaded: {
            const p = text().trim().replace(/^file:\/\//, "");
            if (p && p !== root.currentWallpaper) {
                root.currentWallpaper = p;
                if (!Theme.hasWallpaperLuminance || !Theme.hasGlanceLuminance) {
                    root._syncWallpaperLuminance(p);
                }
            }
        }
    }

    Process {
        id: applyProc
        command: ["sh", "-c", ""]
        onExited: (code, status) => {
            root.generating = false;
            if (code === 0) {
                Theme.reloadLiveColors();
            } else {
                console.warn("[ThemeMode] matugen exited with code:", code);
            }
        }
    }

    function toggle() {
        setDark(!isDark);
    }

    function setDark(dark) {
        const mode = dark ? "dark" : "light";
        isDark = dark;
        _runMatugen(currentWallpaper, mode);
    }

    Process {
        id: lumProc
        command: ["sh", "-c", ""]
    }

    function _syncWallpaperLuminance(imgPath) {
        if (!imgPath) return;
        const pyScript =
            "import json, sys\n" +
            "from PIL import Image\n" +
            "img_path, colors_path = sys.argv[1], sys.argv[2]\n" +
            "gx, gy, gw, gh, sw, sh = [max(1.0, float(x)) for x in sys.argv[3:9]]\n" +
            "try:\n" +
            "    with Image.open(img_path) as im:\n" +
            "        im = im.convert('RGB')\n" +
            "        iw, ih = im.size\n" +
            "        target_ratio = sw / sh\n" +
            "        img_ratio = iw / ih\n" +
            "        if img_ratio > target_ratio:\n" +
            "            cw = int(ih * target_ratio)\n" +
            "            left = (iw - cw) // 2\n" +
            "            im_cov = im.crop((left, 0, left + cw, ih))\n" +
            "        else:\n" +
            "            ch = int(iw / target_ratio)\n" +
            "            top = (ih - ch) // 2\n" +
            "            im_cov = im.crop((0, top, iw, top + ch))\n" +
            "        cw, ch = im_cov.size\n" +
            "        full = im_cov.resize((64, 64)).tobytes()\n" +
            "        full_lum = sum(0.2126*full[i]+0.7152*full[i+1]+0.0722*full[i+2] for i in range(0, len(full), 3)) / (len(full)/3) / 255.0\n" +
            "        x0 = max(0, min(cw - 1, int((gx / sw) * cw)))\n" +
            "        y0 = max(0, min(ch - 1, int((gy / sh) * ch)))\n" +
            "        x1 = max(x0 + 1, min(cw, int(((gx + gw) / sw) * cw)))\n" +
            "        y1 = max(y0 + 1, min(ch, int(((gy + gh) / sh) * ch)))\n" +
            "        gbox = im_cov.crop((x0, y0, x1, y1)).resize((48, 16)).tobytes()\n" +
            "        g_lum = sum(0.2126*gbox[i]+0.7152*gbox[i+1]+0.0722*gbox[i+2] for i in range(0, len(gbox), 3)) / (len(gbox)/3) / 255.0\n" +
            "    with open(colors_path, 'r') as f:\n" +
            "        data = json.load(f)\n" +
            "    data['wallpaperIsDark'] = (full_lum < 0.5)\n" +
            "    data['glanceIsDark'] = (g_lum < 0.5)\n" +
            "    with open(colors_path, 'w') as f:\n" +
            "        json.dump(data, f, indent=2)\n" +
            "except Exception:\n" +
            "    pass\n";
        lumProc.running = false;
        lumProc.command = [
            "python3", "-c", pyScript, imgPath, root.colorsJsonPath,
            String(root.glanceX), String(root.glanceY), String(root.glanceW), String(root.glanceH),
            String(root.screenW), String(root.screenH)
        ];
        lumProc.running = true;
    }

    function applyWallpaper(path) {
        if (!path) return;
        const clean = path.replace(/^file:\/\//, "");
        currentWallpaper = clean;
        const mode = isDark ? "dark" : "light";
        Quickshell.execDetached(["sh", "-c", "pgrep -x awww-daemon >/dev/null && awww img \"$1\" --transition-type fade --transition-duration 0.6 || true", "_", clean]);
        _runMatugen(clean, mode);
    }

    function _runMatugen(imgPath, mode) {
        generating = true;
        const pyScript =
            "import json, sys\n" +
            "from PIL import Image\n" +
            "img_path, colors_path = sys.argv[1], sys.argv[2]\n" +
            "gx, gy, gw, gh, sw, sh = [max(1.0, float(x)) for x in sys.argv[3:9]]\n" +
            "is_dark_wall = True\n" +
            "is_dark_glance = True\n" +
            "bar_light = False\n" +
            "bar_lum = 0.25\n" +
            "try:\n" +
            "    with Image.open(img_path) as im:\n" +
            "        im = im.convert('RGB')\n" +
            "        iw, ih = im.size\n" +
            "        target_ratio = sw / sh\n" +
            "        img_ratio = iw / ih\n" +
            "        if img_ratio > target_ratio:\n" +
            "            cw = int(ih * target_ratio)\n" +
            "            left = (iw - cw) // 2\n" +
            "            im_cov = im.crop((left, 0, left + cw, ih))\n" +
            "        else:\n" +
            "            ch = int(iw / target_ratio)\n" +
            "            top = (ih - ch) // 2\n" +
            "            im_cov = im.crop((0, top, iw, top + ch))\n" +
            "        cw, ch = im_cov.size\n" +
            "        full = im_cov.resize((64, 64)).tobytes()\n" +
            "        full_lum = sum(0.2126*full[i]+0.7152*full[i+1]+0.0722*full[i+2] for i in range(0, len(full), 3)) / (len(full)/3) / 255.0\n" +
            "        is_dark_wall = full_lum < 0.5\n" +
            "        x0 = max(0, min(cw - 1, int((gx / sw) * cw)))\n" +
            "        y0 = max(0, min(ch - 1, int((gy / sh) * ch)))\n" +
            "        x1 = max(x0 + 1, min(cw, int(((gx + gw) / sw) * cw)))\n" +
            "        y1 = max(y0 + 1, min(ch, int(((gy + gh) / sh) * ch)))\n" +
            "        gbox = im_cov.crop((x0, y0, x1, y1)).resize((48, 16)).tobytes()\n" +
            "        g_lum = sum(0.2126*gbox[i]+0.7152*gbox[i+1]+0.0722*gbox[i+2] for i in range(0, len(gbox), 3)) / (len(gbox)/3) / 255.0\n" +
            "        is_dark_glance = g_lum < 0.5\n" +
            "        b_h = max(36, int(ch * 0.04))\n" +
            "        bar = im_cov.crop((0, 0, cw, b_h)).resize((100, 10)).tobytes()\n" +
            "        bar_lum = sum(0.2126*bar[i]+0.7152*bar[i+1]+0.0722*bar[i+2] for i in range(0, len(bar), 3)) / (len(bar)/3) / 255.0\n" +
            "        bar_light = bar_lum > 0.55\n" +
            "except Exception:\n" +
            "    pass\n" +
            "with open(colors_path, 'r') as f:\n" +
            "    data = json.load(f)\n" +
            "data['wallpaperIsDark'] = is_dark_wall\n" +
            "data['glanceIsDark'] = is_dark_glance\n" +
            "data['bar_is_light'] = bar_light\n" +
            "data['bar_lum'] = round(bar_lum, 3)\n" +
            "with open(colors_path, 'w') as f:\n" +
            "    json.dump(data, f, indent=2)\n";

        const kdeSyncCmd =
            "RGB=$(python3 -c \"import json; h=json.load(open('$JSON_OUT')).get('primary','').lstrip('#'); print(f'{int(h[0:2],16)},{int(h[2:4],16)},{int(h[4:6],16)}' if len(h)==6 else '')\" 2>/dev/null || true); " +
            "if command -v kwriteconfig6 >/dev/null 2>&1; then " +
            "  [ -n \"$RGB\" ] && kwriteconfig6 --file kdeglobals --group General --key AccentColor \"$RGB\" 2>/dev/null || true; " +
            "  kwriteconfig6 --file kdeglobals --group General --key accentColorFromWallpaper 'false' 2>/dev/null || true; " +
            "  kwriteconfig6 --file kdeglobals --group General --key ColorScheme '' 2>/dev/null || true; " +
            "fi; " +
            "if command -v plasma-apply-colorscheme >/dev/null 2>&1; then " +
            "  plasma-apply-colorscheme Matugen >/dev/null 2>&1 || true; " +
            "fi; " +
            "if command -v bash >/dev/null 2>&1 && [ -f \"$HOME/.config/quickshell/scripts/gtk-sync.sh\" ]; then " +
            "  bash \"$HOME/.config/quickshell/scripts/gtk-sync.sh\" \"$MODE\" || true; " +
            "elif command -v gsettings >/dev/null 2>&1; then " +
            "  gsettings set org.gnome.desktop.interface color-scheme \"prefer-$MODE\" 2>/dev/null || true; " +
            "fi; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  for svc in $(qdbus6 2>/dev/null | grep -E '^ *org\\.kde\\.dolphin-' || true); do " +
            "    qdbus6 \"${svc## }\" /dolphin/Dolphin_1/actions/view_redisplay trigger >/dev/null 2>&1 || true; " +
            "  done; " +
            "fi; " +
            "pkill -USR1 kitty 2>/dev/null || true";

        const shellCmd =
            "IMG=\"$1\"; MODE=\"$2\"; CFG=\"$3\"; JSON_OUT=\"$4\"; WP_FILE=\"$5\"; PY=\"$6\"; " +
            "GX=\"$7\"; GY=\"$8\"; GW=\"$9\"; GH=\"${10}\"; SW=\"${11}\"; SH=\"${12}\"; " +
            "if [ -z \"$IMG\" ] || [ ! -f \"$IMG\" ]; then " +
            "  IMG=$(find \"$HOME/Pictures/Wallpapers\" \"$HOME/Pictures\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort | head -n 1 || true); " +
            "fi; " +
            "if [ -n \"$IMG\" ] && [ -f \"$IMG\" ]; then " +
            "  printf 'file://%s\\n' \"$IMG\" > \"$WP_FILE\" && " +
            "  matugen -c \"$CFG\" image \"$IMG\" --source-color-index 0 --type scheme-tonal-spot --mode \"$MODE\" && " +
            "  python3 -c \"$PY\" \"$IMG\" \"$JSON_OUT\" \"$GX\" \"$GY\" \"$GW\" \"$GH\" \"$SW\" \"$SH\"; " +
            "else " +
            "  matugen -c \"$CFG\" color hex '#3F5F90' --type scheme-tonal-spot --mode \"$MODE\"; " +
            "fi && " +
            kdeSyncCmd;

        applyProc.running = false;
        applyProc.command = [
            "sh", "-c", shellCmd, "_", imgPath || "", mode, root.matugenConfigPath, root.colorsJsonPath, root.wallpaperTxtPath, pyScript,
            String(root.glanceX), String(root.glanceY), String(root.glanceW), String(root.glanceH),
            String(root.screenW), String(root.screenH)
        ];
        applyProc.running = true;
        console.log("QS_DEBUG [ThemeMode]", "runMatugen mode=" + mode, "img=" + (imgPath || "auto"));
    }
}
