import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    function iconForDevice(dev) {
        const ic = ((dev?.icon || "") + " " + (dev?.name || "")).toLowerCase();
        if (ic.includes("headphone") || ic.includes("headset") || ic.includes("buds") || ic.includes("airpod")) return "headphones";
        if (ic.includes("speaker") || ic.includes("audio")) return "speaker";
        if (ic.includes("keyboard")) return "keyboard";
        if (ic.includes("mouse")) return "mouse";
        if (ic.includes("phone")) return "smartphone";
        if (ic.includes("gamepad") || ic.includes("controller")) return "sports_esports";
        return "bluetooth";
    }

    readonly property bool showing: visible && ShellState.activePanel === "quickSettings"
    readonly property bool pairing: BluetoothService.operation === "Pair"
    readonly property bool entering: ["pin", "number"].includes(BluetoothService.kind)
    onEnteringChanged: {
        code.clear();
        if (entering) Qt.callLater(() => code.forceActiveFocus());
    }
    onShowingChanged: {
        if (showing) {
            if (BluetoothService.enabled) BluetoothService.startScan();
        } else {
            BluetoothService.stopScan();
            BluetoothService.cancelPair();
            BluetoothService.errorText = "";
        }
    }
    Connections {
        target: BluetoothService
        function onEnabledChanged() {
            if (root.showing && BluetoothService.enabled) BluetoothService.startScan();
        }
    }
    Timer {
        interval: 45000
        running: root.showing && BluetoothService.discovering
        onTriggered: BluetoothService.stopScan()
    }
    spacing: Theme.spaceMd
    DetailPageHeader {
        title: "Bluetooth"
        onBackClicked: ShellState.openQuickSettingsPage("main")
        Pill {
            visible: BluetoothService.enabled && !root.pairing
            label: BluetoothService.discovering ? "Stop" : "Scan"
            fillColor: Theme.surfaceContainerHighest
            contentColor: Theme.onSurface
            onClicked: BluetoothService.toggleScan()
        }
        Pill {
            label: BluetoothService.enabled ? "On" : "Off"
            enabled: BluetoothService.available && !BluetoothService.busy
            fillColor: BluetoothService.enabled ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: BluetoothService.enabled ? Theme.onPrimary : Theme.onSurface
            onClicked: BluetoothService.toggle()
        }
    }
    Text {
        Layout.fillWidth: true
        visible: !root.pairing && text.length > 0
        color: BluetoothService.errorText ? Theme.error : Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        wrapMode: Text.Wrap
        text: !BluetoothService.available ? "No Bluetooth adapter found"
            : !BluetoothService.enabled ? "Bluetooth is off"
            : BluetoothService.errorText || (BluetoothService.discovering ? "Scanning for nearby devices…"
            : list.rows.length ? "" : "Put a device in pairing mode, then select Scan.")
    }

    Card {
        visible: root.pairing
        Layout.fillWidth: true
        padding: Theme.spaceMd
        surfaceColor: Theme.surfaceContainerHigh
        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceMd
            Text {
                Layout.fillWidth: true
                text: "Pair with " + BluetoothService.targetName
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontBody
                font.weight: Theme.weightMedium
                color: Theme.onSurface
            }
            Text {
                Layout.fillWidth: true
                text: BluetoothService.prompt || "Waiting for device…"
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontBody
                color: Theme.primary
            }
            Rectangle {
                visible: root.entering
                Layout.fillWidth: true
                implicitHeight: Theme.inputHeight
                radius: height / 2
                color: Theme.surfaceContainerHighest
                TextInput {
                    id: code
                    anchors.fill: parent
                    anchors.margins: Theme.spaceSm
                    verticalAlignment: TextInput.AlignVCenter
                    maximumLength: BluetoothService.kind === "number" ? 6 : 16
                    cursorDelegate: AccentCaret {}
                    color: Theme.onSurface
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    onAccepted: if (accept.enabled) BluetoothService.answer(text)
                }
            }
            RowLayout {
                Item { Layout.fillWidth: true }
                Pill {
                    label: "Cancel"
                    onClicked: BluetoothService.cancelPair()
                }
                Pill {
                    id: accept
                    visible: root.entering || BluetoothService.kind === "confirm"
                    label: "Confirm"
                    enabled: !root.entering || (BluetoothService.kind === "number" ? /^[0-9]{6}$/.test(code.text) : code.text.length > 0)
                    fillColor: Theme.primary
                    contentColor: Theme.onPrimary
                    onClicked: BluetoothService.answer(root.entering ? code.text : "yes")
                }
            }
        }
    }

    ConnectionList {
        id: list
        visible: !root.pairing && BluetoothService.enabled && rows.length > 0
        rows: BluetoothService.devices.filter(d => d && d.adapter === BluetoothService.adapter).map(d => {
            const paired = d.paired || d.bonded;
            const title = d.name || d.deviceName || d.address;
            const pending = BluetoothService.pending === d.dbusPath;
            const status = pending ? ({"Unpair":"Removing…","Connect":"Connecting…","Disconnect":"Disconnecting…","Pair":"Pairing…"}[BluetoothService.operation] || "Working…")
                : d.pairing ? "Pairing…" : d.state === BluetoothDeviceState.Connecting ? "Connecting…"
                : d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                : d.connected ? (d.batteryAvailable ? "Connected  ·  " + Math.round(d.battery * 100) + "% battery" : "Connected")
                : paired ? "Not connected" : "Available to pair";
            const buttons = [d.connected ? "Disconnect" : paired ? "Connect" : "Pair"];
            if (paired) buttons.push(d.trusted ? "Untrust" : "Trust", "Unpair");
            else if (d.connected) buttons.push("Pair");
            return {
                key: d.dbusPath, device: d, title: title, subtitle: status,
                group: d.connected ? "Connected" : paired ? "My devices" : "Nearby devices",
                rank: d.connected ? 0 : paired ? 1 : 2,
                icon: root.iconForDevice(d), active: d.connected, busy: BluetoothService.busy || d.pairing,
                details: d.address + (d.trusted ? "  ·  Trusted" : ""),
                actions: buttons, remove: "Unpair",
                warning: "Unpair " + title + "? You’ll need to pair it again to reconnect."
            };
        }).sort((a,b) => a.rank - b.rank || a.title.localeCompare(b.title))
        onChosen: (entry, action) => {
            if (action === "Trust" || action === "Untrust") entry.device.trusted = action === "Trust";
            else BluetoothService.perform(entry.device, action);
        }
    }
}
