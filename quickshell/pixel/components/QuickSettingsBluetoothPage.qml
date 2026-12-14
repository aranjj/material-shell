import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    property int selectedIndex: 0

    readonly property var displayDevices: {
        const list = [];
        const paired = BluetoothService.pairedDevices;
        for (let i = 0; i < paired.length; i++) {
            list.push(paired[i]);
        }
        const avail = BluetoothService.availableDevices;
        for (let i = 0; i < avail.length; i++) {
            const d = avail[i];
            if (d && (d.name || d.deviceName)) list.push(d);
        }
        return list;
    }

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

    function activateDevice(dev) {
        if (!dev) return;
        if (dev.connected) BluetoothService.disconnectDevice(dev);
        else if (dev.paired) BluetoothService.connectDevice(dev);
        else BluetoothService.pairDevice(dev);
    }

    onVisibleChanged: {
        if (visible) {
            selectedIndex = 0;
            if (BluetoothService.enabled) BluetoothService.startScan();
        } else {
            BluetoothService.stopScan();
        }
    }

    spacing: Theme.spaceMd

    DetailPageHeader {
        title: "Bluetooth"
        onBackClicked: ShellState.openQuickSettingsPage("main")

        // Scan toggle button
        Rectangle {
            id: btScanBtn
            visible: BluetoothService.enabled
            width: Theme.smallBtnSize
            height: Theme.smallBtnSize
            radius: height / 2
            color: BluetoothService.discovering ? Theme.primaryContainer : Theme.surfaceContainerHighest
            activeFocusOnTab: visible || activeFocus

            Keys.onReturnPressed: event => { event.accepted = true; BluetoothService.toggleScan(); }
            Keys.onSpacePressed: event => { event.accepted = true; BluetoothService.toggleScan(); }

            StateLayer {
                radius: btScanBtn.radius
                hovered: btScanMouse.containsMouse
                pressed: btScanMouse.pressed
                focused: btScanBtn.activeFocus
                layerColor: BluetoothService.discovering ? Theme.onPrimaryContainer : Theme.onSurface
            }

            Icon {
                anchors.centerIn: parent
                name: BluetoothService.discovering ? "bluetooth_searching" : "refresh"
                filled: BluetoothService.discovering
                size: Theme.iconSm
                iconColor: BluetoothService.discovering ? Theme.onPrimaryContainer : Theme.onSurface
            }

            MouseArea {
                id: btScanMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: BluetoothService.toggleScan()
            }
        }

        // Bluetooth power toggle pill
        Pill {
            label: BluetoothService.enabled ? "On" : "Off"
            enabled: BluetoothService.available
            fillColor: BluetoothService.enabled ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: BluetoothService.enabled ? Theme.onPrimary : Theme.onSurface
            stateLayerColor: BluetoothService.enabled ? Theme.onPrimary : Theme.onSurface
            onClicked: BluetoothService.toggle()
        }
    }

    // Device List
    ListView {
        id: btList
        visible: BluetoothService.enabled && root.displayDevices.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.qsDetailMaxHeight, Math.max(Theme.listRowHeight, contentHeight))
        clip: true
        spacing: Theme.spaceXs
        model: root.displayDevices
        currentIndex: root.selectedIndex
        activeFocusOnTab: visible || activeFocus

        Keys.onUpPressed: event => {
            event.accepted = true;
            root.selectedIndex = Math.max(0, root.selectedIndex - 1);
            positionViewAtIndex(root.selectedIndex, ListView.Contain);
        }
        Keys.onDownPressed: event => {
            event.accepted = true;
            root.selectedIndex = Math.min(count - 1, root.selectedIndex + 1);
            positionViewAtIndex(root.selectedIndex, ListView.Contain);
        }
        Keys.onReturnPressed: event => {
            event.accepted = true;
            if (root.displayDevices.length > 0) root.activateDevice(root.displayDevices[root.selectedIndex]);
        }
        Keys.onSpacePressed: event => {
            event.accepted = true;
            if (root.displayDevices.length > 0) root.activateDevice(root.displayDevices[root.selectedIndex]);
        }
        Keys.onDeletePressed: event => {
            event.accepted = true;
            if (root.displayDevices.length > 0) {
                const d = root.displayDevices[root.selectedIndex];
                if (d && d.paired) BluetoothService.forgetDevice(d);
            }
        }

        delegate: Rectangle {
            id: btRow
            required property var modelData
            required property int index

            readonly property string devName: modelData.name || modelData.deviceName || modelData.address
            readonly property string statusLabel: {
                if (modelData.pairing) return "Pairing...";
                if (modelData.state === BluetoothDeviceState.Connecting) return "Connecting...";
                if (modelData.connected) {
                    return modelData.batteryAvailable ? ("Connected · " + Math.round(modelData.battery * 100) + "%") : "Connected";
                }
                return modelData.paired ? "Saved" : "Available";
            }

            width: btList.width
            height: Theme.listRowHeight
            radius: height / 2
            color: modelData.connected ? Theme.primaryContainer : Theme.surfaceContainerHigh

            StateLayer {
                radius: btRow.radius
                hovered: btMouse.containsMouse
                pressed: btMouse.pressed
                focused: btList.activeFocus && root.selectedIndex === btRow.index
                layerColor: modelData.connected ? Theme.onPrimaryContainer : Theme.onSurface
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceSm
                spacing: Theme.spaceMd

                Icon {
                    name: root.iconForDevice(btRow.modelData)
                    filled: btRow.modelData.connected
                    size: Theme.iconMd
                    iconColor: btRow.modelData.connected ? Theme.onPrimaryContainer : Theme.onSurface
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: btRow.devName
                        color: btRow.modelData.connected ? Theme.onPrimaryContainer : Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: btRow.statusLabel
                        color: btRow.modelData.connected ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                        opacity: Theme.alphaMuted
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }
                }

                Icon {
                    visible: btRow.modelData.connected
                    name: "check"
                    filled: true
                    size: Theme.iconMd
                    iconColor: Theme.primary
                }

                // Forget paired device button
                Rectangle {
                    id: forgetBtn
                    visible: btRow.modelData.paired
                    width: Theme.smallBtnSize
                    height: Theme.smallBtnSize
                    radius: height / 2
                    color: Theme.colorTransparent
                    activeFocusOnTab: visible || activeFocus

                    Keys.onReturnPressed: event => { event.accepted = true; BluetoothService.forgetDevice(btRow.modelData); }
                    Keys.onSpacePressed: event => { event.accepted = true; BluetoothService.forgetDevice(btRow.modelData); }

                    StateLayer {
                        radius: parent.radius
                        hovered: forgetMouse.containsMouse
                        pressed: forgetMouse.pressed
                        focused: forgetBtn.activeFocus
                        layerColor: btRow.modelData.connected ? Theme.onPrimaryContainer : Theme.onSurface
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "delete"
                        size: Theme.iconSm
                        iconColor: btRow.modelData.connected ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                    }

                    MouseArea {
                        id: forgetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.forgetDevice(btRow.modelData)
                    }
                }
            }

            MouseArea {
                id: btMouse
                anchors.fill: parent
                anchors.rightMargin: btRow.modelData.paired ? (Theme.smallBtnSize + Theme.spaceSm) : Theme.borderNone
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedIndex = btRow.index
                onClicked: root.activateDevice(btRow.modelData)
            }
        }
    }

    // Empty / Off State
    Card {
        visible: !BluetoothService.enabled || root.displayDevices.length === 0
        Layout.fillWidth: true
        surfaceColor: Theme.surfaceContainerHigh
        padding: Theme.spaceLg

        Text {
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: !BluetoothService.enabled
                ? "Bluetooth is turned off"
                : (BluetoothService.discovering ? "Scanning for nearby devices..." : "No Bluetooth devices found")
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
        }
    }
}
