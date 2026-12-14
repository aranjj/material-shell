pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property real value: 1.0
    property int percent: 100
    property int maxBrightness: 100
    property string devicePath: ""
    property bool _dragging: false
    property int _pendingPercent: -1

    function _updateFromRaw(cur) {
        if (isNaN(cur) || maxBrightness <= 0) return;
        const pct = Math.max(0, Math.min(100, Math.round((cur / maxBrightness) * 100)));
        if (pct !== root.percent) {
            root.value = pct / 100.0;
            root.percent = pct;
            console.log("QS_DEBUG [Brightness]", "percent=" + pct + "%");
        } else {
            root.value = pct / 100.0;
        }
    }

    // Discover backlight device once on startup
    Process {
        id: discoverProc
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -f \"$d/brightness\" ] && [ -f \"$d/max_brightness\" ] && echo \"$d/brightness\" && cat \"$d/max_brightness\" && cat \"$d/brightness\" && exit 0; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length >= 3) {
                    const max = parseInt(lines[1]);
                    const cur = parseInt(lines[2]);
                    if (!isNaN(max) && max > 0) {
                        root.maxBrightness = max;
                        root.devicePath = lines[0];
                        root.available = true;
                        root._updateFromRaw(cur);
                        console.log("QS_DEBUG [Brightness]", "discovered=" + root.devicePath, "max=" + max, "percent=" + root.percent + "%");
                    }
                }
            }
        }
    }

    // Live hardware brightness changes (Fn keys / external brightnessctl) via FileView
    FileView {
        id: brightFile
        path: root.devicePath
        watchChanges: root.devicePath !== ""
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (root._dragging) return;
            const cur = parseInt(text().trim());
            root._updateFromRaw(cur);
        }
    }

    Process {
        id: setProc
        command: ["sh", "-c", ""]
    }

    Timer {
        id: throttleTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (root._pendingPercent >= 0) {
                const pct = root._pendingPercent;
                root._pendingPercent = -1;
                setProc.running = false;
                setProc.command = ["brightnessctl", "-n", "set", pct + "%"];
                setProc.running = true;
            }
        }
    }

    function setDragging(state) {
        _dragging = !!state;
        if (!_dragging && _pendingPercent >= 0) {
            throttleTimer.stop();
            const pct = _pendingPercent;
            _pendingPercent = -1;
            setProc.running = false;
            setProc.command = ["brightnessctl", "-n", "set", pct + "%"];
            setProc.running = true;
        }
    }

    function setBrightness(val) {
        if (!available) return;
        const pct = Math.max(1, Math.min(100, Math.round(val * 100)));
        if (pct === percent && _pendingPercent < 0) return;
        value = pct / 100.0;
        percent = pct;
        _pendingPercent = pct;
        if (!throttleTimer.running) {
            throttleTimer.start();
        }
        console.log("QS_DEBUG [Brightness]", "set=" + pct + "%");
    }

    function stepBrightness(delta) {
        setBrightness(value + delta);
    }
}
