pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false
    property int temperature: 3000
    property int gamma: 100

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

    Timer {
        id: applyTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (root.active) root.applyNow();
        }
    }

    function applyNow() {
        const temp = Math.max(1500, Math.min(6500, Math.round(temperature)));
        const gam = Math.max(40, Math.min(100, Math.round(gamma)));
        execProc.running = false;
        execProc.command = [
            "sh", "-c",
            "pkill -x hyprsunset 2>/dev/null || true; sleep 0.08; hyprsunset --temperature " + temp + " --gamma " + gam + " >/dev/null 2>&1 &"
        ];
        execProc.running = true;
        console.log("QS_DEBUG [NightLight]", "apply temp=" + temp + " gamma=" + gam);
    }

    function setTemperature(temp) {
        const clamped = Math.max(1500, Math.min(6500, Math.round(temp / 50) * 50));
        if (temperature === clamped) return;
        temperature = clamped;
        if (active) applyTimer.restart();
    }

    function setGamma(g) {
        const clamped = Math.max(40, Math.min(100, Math.round(g / 5) * 5));
        if (gamma === clamped) return;
        gamma = clamped;
        if (active) applyTimer.restart();
    }

    function toggle() {
        if (active) disable();
        else enable();
    }

    function enable() {
        active = true;
        applyNow();
    }

    function disable() {
        active = false;
        applyTimer.stop();
        execProc.running = false;
        execProc.command = ["sh", "-c", "pkill -x hyprsunset 2>/dev/null || true"];
        execProc.running = true;
        console.log("QS_DEBUG [NightLight]", "disable");
    }
}
