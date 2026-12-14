pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool wifiEnabled: true
    property bool connected: false
    property bool ethernetConnected: false
    property string ssid: ""
    property int signal: 0
    property bool scanning: false
    property bool connecting: false
    property string connectingSsid: ""
    property string connectError: ""
    property var networks: [] // [{ ssid, signal, security, active, saved }]

    onWifiEnabledChanged: console.log("QS_DEBUG [Network]", "wifiEnabled=" + wifiEnabled)
    onConnectedChanged: console.log("QS_DEBUG [Network]", "connected=" + connected, "ssid=" + ssid)
    onSsidChanged: console.log("QS_DEBUG [Network]", "ssid=" + (ssid || "none"), "signal=" + signal + "%")
    onScanningChanged: console.log("QS_DEBUG [Network]", "scanning=" + scanning)
    onConnectErrorChanged: if (connectError) console.log("QS_DEBUG [Network]", "error=" + connectError)

    // Event-driven NetworkManager monitor (zero polling at idle)
    Process {
        id: monitorProc
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data.trim().length > 0) {
                    refreshDebounce.restart();
                }
            }
        }
    }

    Timer {
        id: refreshDebounce
        interval: 250
        repeat: false
        onTriggered: root.refresh()
    }

    property bool available: true
    property bool refreshQueued: false
    readonly property bool busy: actionProc.running
    Process {
        id: statusProc
        command: ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/wifi-status.py").toString().slice(7))]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return;
                const data = JSON.parse(text);
                const current = data.networks.find(n => n.active);
                root.available = data.available;
                root.wifiEnabled = data.enabled;
                root.ethernetConnected = data.ethernet;
                root.signal = current?.signal ?? 0;
                root.ssid = current?.ssid ?? "";
                root.connected = !!current;
                root.networks = data.networks;
            }
        }
        onExited: code => {
            if (code !== 0) root.connectError = "Could not read NetworkManager status.";
            if (root.refreshQueued) {
                root.refreshQueued = false;
                refreshDebounce.restart();
            }
        }
    }

    Process {
        id: actionProc
        property string secret: ""
        property string failure: ""
        stdinEnabled: true
        stdout: SplitParser { onRead: data => {} }
        onStarted: {
            if (secret) write(secret + "\n");
            secret = "";
            stdinEnabled = false;
        }
        onExited: code => {
            secret = "";
            root.connecting = false;
            root.connectingSsid = "";
            if (code !== 0) root.connectError = failure;
            root.refresh();
        }
    }
    Process {
        id: scanProc
        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: code => {
            if (code !== 0 && root.wifiEnabled) root.connectError = "Scan unavailable. Try again shortly.";
            scanDelay.restart();
        }
    }
    Timer {
        id: scanDelay
        interval: 2200
        onTriggered: { root.scanning = false; root.refresh(); }
    }
    function refresh() {
        if (statusProc.running) refreshQueued = true;
        else statusProc.running = true;
    }
    function run(args, error, password) {
        if (busy) return;
        connectError = "";
        actionProc.failure = error;
        actionProc.secret = password || "";
        actionProc.stdinEnabled = !!password;
        actionProc.command = ["nmcli", "--wait", "35"].concat(args);
        actionProc.running = true;
    }
    function toggleWifi() { setWifiEnabled(!wifiEnabled); }
    function setWifiEnabled(state) {
        run(["radio", "wifi", state ? "on" : "off"], "Could not change Wi-Fi power.");
    }
    function scan() {
        if (!wifiEnabled || scanning || busy) return;
        connectError = "";
        scanning = true;
        scanProc.running = true;
    }
    function connect(targetSsid, password, hidden, uuid) {
        if (!targetSsid || busy) return;
        connecting = true;
        connectingSsid = targetSsid;
        const args = uuid ? ["connection", "up", "uuid", uuid]
                          : ["device", "wifi", "connect", targetSsid];
        if (password) args.unshift("--ask");
        if (hidden) args.push("hidden", "yes");
        run(args, "Could not connect. Check the password and signal, then retry.", password);
    }
    function disconnect(iface) {
        if (iface) run(["device", "disconnect", iface], "Could not disconnect.");
    }
    function forget(uuid) {
        if (uuid) run(["connection", "delete", "uuid", uuid], "Could not forget this network.");
    }
    // Profile edits do not interrupt connectivity or disable the entire page.
    Process {
        id: autoJoinProc
        onExited: code => {
            if (code !== 0) root.connectError = "Could not update auto-join.";
            root.refresh();
        }
    }
    function setAutoJoin(uuid, enabled) {
        if (!uuid || busy || autoJoinProc.running) return;
        connectError = "";
        autoJoinProc.command = ["nmcli", "connection", "modify", "uuid", uuid, "connection.autoconnect", enabled ? "yes" : "no"];
        autoJoinProc.running = true;
    }
}
