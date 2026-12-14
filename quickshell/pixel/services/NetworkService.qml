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

    Process {
        id: statusProc
        command: ["sh", "-c", "nmcli -t -f WIFI general; echo '---ETH---'; nmcli -t -f TYPE,STATE dev | grep '^ethernet:connected' || true; echo '---SAVED---'; nmcli -t -f NAME,TYPE connection show | awk -F: '$2==\"802-11-wireless\"{print $1}'; echo '---WIFI---'; nmcli -t -f ACTIVE,SSID,SIGNAL,SECURITY dev wifi list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text;
                const sections = raw.split("---ETH---\n");
                if (sections.length < 2) return;

                const radio = sections[0].trim();
                root.wifiEnabled = (radio === "enabled");

                const afterEth = sections[1].split("---SAVED---\n");
                root.ethernetConnected = afterEth[0].trim().length > 0;
                if (afterEth.length < 2) return;

                const afterSaved = afterEth[1].split("---WIFI---\n");
                const savedMap = {};
                const savedLines = afterSaved[0].trim().split("\n");
                for (let i = 0; i < savedLines.length; i++) {
                    const name = savedLines[i].trim();
                    if (name) savedMap[name] = true;
                }

                const wifiLines = (afterSaved[1] || "").trim().split("\n");
                const seen = {};
                const list = [];
                let foundActive = false;
                let nextSsid = "";
                let nextSig = 0;

                for (let i = 0; i < wifiLines.length; i++) {
                    const line = wifiLines[i];
                    if (!line) continue;
                    // Split on unescaped colons
                    const parts = line.replace(/\\:/g, "\u0000").split(":");
                    if (parts.length < 4) continue;
                    const active = parts[0] === "yes";
                    const name = parts[1].replace(/\u0000/g, ":");
                    const sig = parseInt(parts[2]) || 0;
                    const sec = parts[3].replace(/\u0000/g, ":");
                    if (!name) continue;

                    if (active) {
                        foundActive = true;
                        nextSsid = name;
                        nextSig = sig;
                    }
                    if (!seen[name]) {
                        seen[name] = true;
                        list.push({
                            ssid: name,
                            signal: sig,
                            security: sec,
                            active: active,
                            saved: !!savedMap[name]
                        });
                    }
                }

                root.signal = nextSig;
                root.ssid = nextSsid;
                root.connected = foundActive;

                list.sort((a, b) => {
                    if (a.active !== b.active) return a.active ? -1 : 1;
                    if (a.saved !== b.saved) return a.saved ? -1 : 1;
                    return b.signal - a.signal;
                });
                root.networks = list;
            }
        }
    }

    Process {
        id: actionProc
        command: ["sh", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                root.scanning = false;
                root.refresh();
            }
        }
        onExited: (code, status) => {
            root.scanning = false;
            root.refresh();
        }
    }

    Process {
        id: connectProc
        command: ["sh", "-c", ""]
        stderr: StdioCollector {
            onStreamFinished: {
                if (connectProc._lastExit !== 0 && text.trim().length > 0) {
                    root.connectError = text.trim();
                }
            }
        }
        property int _lastExit: 0
        onExited: (code, status) => {
            _lastExit = code;
            root.connecting = false;
            root.connectingSsid = "";
            if (code === 0) {
                root.connectError = "";
            } else if (!root.connectError) {
                root.connectError = "Failed to connect";
            }
            root.refresh();
        }
    }

    function refresh() {
        statusProc.running = false;
        statusProc.running = true;
    }

    function toggleWifi() {
        setWifiEnabled(!wifiEnabled);
    }

    function setWifiEnabled(state) {
        const next = !!state;
        wifiEnabled = next;
        actionProc.running = false;
        actionProc.command = ["nmcli", "radio", "wifi", next ? "on" : "off"];
        actionProc.running = true;
        console.log("QS_DEBUG [Network]", "setWifiEnabled=" + next);
    }

    function scan() {
        if (!wifiEnabled) return;
        scanning = true;
        actionProc.running = false;
        actionProc.command = ["nmcli", "device", "wifi", "rescan"];
        actionProc.running = true;
    }

    function connect(targetSsid, password, hidden) {
        if (!targetSsid) return;
        connectError = "";
        connecting = true;
        connectingSsid = targetSsid;
        const args = ["nmcli", "device", "wifi", "connect", targetSsid];
        if (password && password.length > 0) {
            args.push("password");
            args.push(password);
        }
        if (hidden) {
            args.push("hidden");
            args.push("yes");
        }
        connectProc.running = false;
        connectProc.command = args;
        connectProc.running = true;
        console.log("QS_DEBUG [Network]", "connect=" + targetSsid);
    }

    function disconnect() {
        actionProc.running = false;
        actionProc.command = ["sh", "-c", "dev=$(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2==\"wifi\"{print $1; exit}'); [ -n \"$dev\" ] && nmcli device disconnect \"$dev\""];
        actionProc.running = true;
        console.log("QS_DEBUG [Network]", "disconnect");
    }

    function forget(targetSsid) {
        if (!targetSsid) return;
        actionProc.running = false;
        actionProc.command = ["nmcli", "connection", "delete", "id", targetSsid];
        actionProc.running = true;
        console.log("QS_DEBUG [Network]", "forget=" + targetSsid);
    }
}
