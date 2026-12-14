pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string dirConfigPath: homeDir + "/.config/quickshell/wallpaper_dir.txt"
    readonly property string defaultDir: homeDir + "/Pictures/Wallpapers"

    property string wallpapersDir: defaultDir
    property var wallpapers: [] // array of file paths
    property bool scanning: false

    readonly property string currentWallpaper: ThemeModeService.currentWallpaper

    onWallpapersChanged: console.log("QS_DEBUG [Wallpaper]", "count=" + wallpapers.length, "dir=" + wallpapersDir)

    FileView {
        id: dirFile
        path: root.dirConfigPath
        printErrors: false
        preload: true
        onLoaded: {
            let p = text().trim();
            if (p.startsWith("~")) p = root.homeDir + p.substring(1);
            if (p !== "") root.wallpapersDir = p;
            root.scan();
        }
        onLoadFailed: err => {
            root.wallpapersDir = root.defaultDir;
            root.scan();
        }
    }

    Process {
        id: scanProc
        command: ["sh", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                root.scanning = false;
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].trim();
                    if (p.length > 0) list.push(p);
                }
                root.wallpapers = list;
            }
        }
        onExited: (code, status) => {
            root.scanning = false;
        }
    }

    function scan() {
        scanning = true;
        scanProc.running = false;
        scanProc.command = [
            "sh", "-c",
            "DIR=\"$1\"; [ -d \"$DIR\" ] || DIR=\"$2\"; " +
            "[ -d \"$DIR\" ] && find \"$DIR\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort || true",
            "_", wallpapersDir, defaultDir
        ];
        scanProc.running = true;
    }

    function fileName(path) {
        if (!path) return "";
        const parts = path.split("/");
        return parts[parts.length - 1] || path;
    }

    function select(path) {
        if (!path) return;
        console.log("QS_DEBUG [Wallpaper]", "select=" + path);
        ThemeModeService.applyWallpaper(path);
    }

    function random() {
        if (!wallpapers || wallpapers.length === 0) return;
        const idx = Math.floor(Math.random() * wallpapers.length);
        select(wallpapers[idx]);
    }

    function next() {
        if (!wallpapers || wallpapers.length === 0) return;
        const idx = wallpapers.indexOf(currentWallpaper);
        select(wallpapers[(idx + 1) % wallpapers.length]);
    }

    function prev() {
        if (!wallpapers || wallpapers.length === 0) return;
        const idx = wallpapers.indexOf(currentWallpaper);
        select(wallpapers[(idx - 1 + wallpapers.length) % wallpapers.length]);
    }
}
