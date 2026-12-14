pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false
    readonly property int temperature: 3000

    onActiveChanged: console.log("QS_DEBUG [NightLight]", "active=" + active)

    Process {
        id: statusProc
        command: ["sh", "-c", "pgrep -x hyprsunset >/dev/null && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.active = (text.trim() === "1");
            }
        }
    }

    Process {
        id: execProc
        command: ["sh", "-c", ""]
    }

    function toggle() {
        if (active) disable();
        else enable();
    }

    function enable() {
        active = true;
        execProc.running = false;
        execProc.command = ["sh", "-c", "pkill -x hyprsunset 2>/dev/null || true; hyprsunset --temperature " + root.temperature + " >/dev/null 2>&1 &"];
        execProc.running = true;
        console.log("QS_DEBUG [NightLight]", "enable temp=" + temperature);
    }

    function disable() {
        active = false;
        execProc.running = false;
        execProc.command = ["sh", "-c", "pkill -x hyprsunset 2>/dev/null || true"];
        execProc.running = true;
        console.log("QS_DEBUG [NightLight]", "disable");
    }
}
