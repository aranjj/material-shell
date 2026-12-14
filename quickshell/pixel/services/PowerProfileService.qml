pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string profile: "balanced"
    property bool available: true
    property int subscriberCount: 0

    readonly property string label: {
        if (profile === "power-saver") return "Power Saver";
        if (profile === "performance") return "Performance";
        return "Balanced";
    }

    readonly property string iconName: {
        if (profile === "power-saver") return "eco";
        if (profile === "performance") return "bolt";
        return "balance";
    }

    Component.onCompleted: refresh()

    function acquire() {
        subscriberCount += 1;
        if (subscriberCount === 1) refresh();
    }

    function release() {
        if (subscriberCount > 0) subscriberCount -= 1;
    }

    Timer {
        id: pollTimer
        interval: 3000
        repeat: true
        running: root.subscriberCount > 0
        onTriggered: root.refresh()
    }

    function refresh() {
        getProc.running = false;
        getProc.running = true;
    }

    function setProfile(target) {
        if (target !== "power-saver" && target !== "balanced" && target !== "performance") return;
        profile = target;
        setProc.running = false;
        setProc.command = ["powerprofilesctl", "set", target];
        setProc.running = true;
        console.log("QS_DEBUG [PowerProfile]", "set=" + target);
    }

    function cycle() {
        if (profile === "power-saver") setProfile("balanced");
        else if (profile === "balanced") setProfile("performance");
        else setProfile("power-saver");
    }

    Process {
        id: getProc
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p === "power-saver" || p === "balanced" || p === "performance") {
                    root.profile = p;
                    root.available = true;
                    console.log("QS_DEBUG [PowerProfile]", "profile=" + p);
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0) root.available = false;
        }
    }

    Process {
        id: setProc
        command: ["powerprofilesctl", "get"]
        onExited: (code, status) => {
            if (code === 0) root.refresh();
        }
    }
}
