pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false

    onActiveChanged: console.log("QS_DEBUG [Caffeine]", "active=" + active)

    function toggle() {
        active = !active;
    }

    function setActive(state) {
        active = !!state;
    }

    Process {
        id: inhibitProc
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=HyprQuickShell", "--why=Keep Awake", "--mode=block", "cat"]
        running: root.active
    }
}
