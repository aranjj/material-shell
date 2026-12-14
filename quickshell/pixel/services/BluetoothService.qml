pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter ? adapter.enabled : false
    readonly property bool discovering: adapter ? adapter.discovering : false

    readonly property var devices: Bluetooth.devices.values || []

    readonly property var pairedDevices: {
        const out = [];
        for (let i = 0; i < devices.length; i++) {
            if (devices[i] && devices[i].paired) out.push(devices[i]);
        }
        return out;
    }

    readonly property var availableDevices: {
        const out = [];
        for (let i = 0; i < devices.length; i++) {
            if (devices[i] && !devices[i].paired) out.push(devices[i]);
        }
        return out;
    }

    readonly property var connectedDevice: {
        for (let i = 0; i < devices.length; i++) {
            if (devices[i] && devices[i].connected) return devices[i];
        }
        return null;
    }

    readonly property string connectedName: connectedDevice ? (connectedDevice.name || connectedDevice.deviceName || connectedDevice.address) : ""

    onEnabledChanged: console.log("QS_DEBUG [Bluetooth]", "enabled=" + enabled)
    onDiscoveringChanged: console.log("QS_DEBUG [Bluetooth]", "discovering=" + discovering)
    onConnectedNameChanged: console.log("QS_DEBUG [Bluetooth]", "connected=" + (connectedName || "none"))

    function toggle() {
        setEnabled(!enabled);
    }

    function setEnabled(state) {
        if (!adapter) return;
        adapter.enabled = !!state;
        console.log("QS_DEBUG [Bluetooth]", "setEnabled=" + (!!state));
    }

    function startScan() {
        if (!adapter || !adapter.enabled) return;
        adapter.discovering = true;
    }

    function stopScan() {
        if (!adapter) return;
        adapter.discovering = false;
    }

    function toggleScan() {
        if (!adapter || !adapter.enabled) return;
        adapter.discovering = !adapter.discovering;
    }

    property string pending: ""
    property string operation: ""
    property string prompt: ""
    property string kind: ""
    property string errorText: ""
    property string targetName: ""
    readonly property bool busy: job.running

    function perform(device, action) {
        if (!device || busy || !enabled) return;
        pending = device.dbusPath;
        targetName = device.name || device.deviceName || device.address;
        operation = action;
        prompt = "";
        kind = "";
        errorText = "";
        job.command = ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/bluetooth-action.py").toString().slice(7)), action, pending];
        job.running = true;
    }
    function answer(value) {
        if (!busy || operation !== "Pair") return;
        job.write(JSON.stringify(value) + "\n");
        kind = "";
        prompt = "";
    }
    function cancelPair() {
        if (busy && operation === "Pair") {
            operation = "Cancel";
            job.write("cancel\n");
        }
    }
    Process {
        id: job
        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => {
                const event = JSON.parse(data);
                if (event.kind === "error") root.errorText = event.message;
                else {
                    root.kind = event.kind;
                    root.prompt = event.message;
                }
            }
        }
        onExited: code => {
            if (root.operation === "Cancel") root.errorText = "";
            else if (code !== 0 && !root.errorText) root.errorText = "Bluetooth request failed. Try again.";
            root.pending = "";
            root.operation = "";
            root.kind = "";
            root.prompt = "";
        }
    }
}
