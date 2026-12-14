pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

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

    function connectDevice(device) {
        if (!device) return;
        console.log("QS_DEBUG [Bluetooth]", "connectDevice=" + (device.name || device.address));
        device.connect();
    }

    function disconnectDevice(device) {
        if (!device) return;
        console.log("QS_DEBUG [Bluetooth]", "disconnectDevice=" + (device.name || device.address));
        device.disconnect();
    }

    function pairDevice(device) {
        if (!device) return;
        console.log("QS_DEBUG [Bluetooth]", "pairDevice=" + (device.name || device.address));
        device.pair();
    }

    function forgetDevice(device) {
        if (!device) return;
        console.log("QS_DEBUG [Bluetooth]", "forgetDevice=" + (device.name || device.address));
        device.forget();
    }
}
