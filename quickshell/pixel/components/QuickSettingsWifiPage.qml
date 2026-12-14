import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    property string promptSsid: ""
    property bool joinOtherMode: false
    property string otherSsid: ""
    property string passwordText: ""
    property bool showPassword: false
    property int selectedIndex: 0

    readonly property bool inForm: joinOtherMode || promptSsid !== ""

    function resetForm() {
        promptSsid = "";
        joinOtherMode = false;
        otherSsid = "";
        passwordText = "";
        showPassword = false;
    }

    function submitForm() {
        const targetSsid = joinOtherMode ? otherSsid.trim() : promptSsid;
        if (!targetSsid) return;
        const pw = passwordText;
        const isHidden = joinOtherMode;
        resetForm();
        NetworkService.connect(targetSsid, pw, isHidden);
    }

    function activateNetwork(net) {
        if (!net) return;
        if (net.active) {
            NetworkService.disconnect();
        } else if (net.saved || !net.security) {
            NetworkService.connect(net.ssid, "", false);
        } else {
            joinOtherMode = false;
            promptSsid = net.ssid;
            passwordText = "";
            showPassword = false;
            Qt.callLater(() => pwInput.forceActiveFocus());
        }
    }

    onVisibleChanged: {
        if (visible) {
            selectedIndex = 0;
            NetworkService.refresh();
        } else {
            resetForm();
        }
    }

    spacing: Theme.spaceMd

    DetailPageHeader {
        title: "Wi-Fi"
        onBackClicked: {
            if (root.inForm) root.resetForm();
            else ShellState.openQuickSettingsPage("main");
        }

        // Scan button
        Rectangle {
            id: scanBtn
            visible: NetworkService.wifiEnabled
            width: Theme.smallBtnSize
            height: Theme.smallBtnSize
            radius: height / 2
            color: Theme.surfaceContainerHighest
            activeFocusOnTab: (visible && !NetworkService.scanning) || activeFocus

            Keys.onReturnPressed: event => { event.accepted = true; NetworkService.scan(); }
            Keys.onSpacePressed: event => { event.accepted = true; NetworkService.scan(); }

            StateLayer {
                radius: scanBtn.radius
                hovered: scanMouse.containsMouse
                pressed: scanMouse.pressed
                focused: scanBtn.activeFocus
                enabled: !NetworkService.scanning
            }

            Icon {
                anchors.centerIn: parent
                name: NetworkService.scanning ? "sync" : "refresh"
                size: Theme.iconSm
                iconColor: Theme.onSurface
            }

            MouseArea {
                id: scanMouse
                anchors.fill: parent
                enabled: !NetworkService.scanning
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: NetworkService.scan()
            }
        }

        // Wi-Fi toggle pill
        Pill {
            label: NetworkService.wifiEnabled ? "On" : "Off"
            fillColor: NetworkService.wifiEnabled ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: NetworkService.wifiEnabled ? Theme.onPrimary : Theme.onSurface
            stateLayerColor: NetworkService.wifiEnabled ? Theme.onPrimary : Theme.onSurface
            onClicked: NetworkService.toggleWifi()
        }
    }

    // Error Banner
    Card {
        visible: NetworkService.connectError !== ""
        Layout.fillWidth: true
        surfaceColor: Theme.errorContainer
        padding: Theme.spaceMd

        RowLayout {
            anchors.fill: parent
            spacing: Theme.spaceSm

            Icon {
                name: "error"
                filled: true
                size: Theme.iconMd
                iconColor: Theme.onErrorContainer
            }

            Text {
                Layout.fillWidth: true
                text: NetworkService.connectError
                color: Theme.onErrorContainer
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightRegular
                wrapMode: Text.WordWrap
            }

            Rectangle {
                id: errDismissBtn
                width: Theme.smallBtnSize
                height: Theme.smallBtnSize
                radius: height / 2
                color: Theme.colorTransparent
                activeFocusOnTab: true

                Keys.onReturnPressed: event => { event.accepted = true; NetworkService.connectError = ""; }
                Keys.onSpacePressed: event => { event.accepted = true; NetworkService.connectError = ""; }

                StateLayer {
                    radius: parent.radius
                    hovered: errDismissMouse.containsMouse
                    pressed: errDismissMouse.pressed
                    focused: errDismissBtn.activeFocus
                    layerColor: Theme.onErrorContainer
                }

                Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: Theme.iconSm
                    iconColor: Theme.onErrorContainer
                }

                MouseArea {
                    id: errDismissMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NetworkService.connectError = ""
                }
            }
        }
    }

    // Inline Password / Join Other Network Form
    Card {
        visible: root.inForm
        Layout.fillWidth: true
        surfaceColor: Theme.surfaceContainerHigh
        padding: Theme.spaceMd

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceSm

            Text {
                Layout.fillWidth: true
                text: root.joinOtherMode ? "Join other network" : ("Connect to " + root.promptSsid)
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontBody
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }

            // SSID Field (Join other network)
            Rectangle {
                visible: root.joinOtherMode
                Layout.fillWidth: true
                height: Theme.inputHeight
                radius: height / 2
                color: Theme.surfaceContainerHighest
                border.width: ssidInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                border.color: ssidInput.activeFocus ? Theme.primary : Theme.outlineVariant

                TextInput {
                    id: ssidInput
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceLg
                    anchors.rightMargin: Theme.spaceLg
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    text: root.otherSsid
                    onTextChanged: root.otherSsid = text

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !ssidInput.text
                        text: "Network name (SSID)"
                        color: Theme.onSurfaceVariant
                        font: ssidInput.font
                    }

                    Keys.onEscapePressed: event => { event.accepted = true; root.resetForm(); }
                    Keys.onReturnPressed: event => { event.accepted = true; pwInput.forceActiveFocus(); }
                }
            }

            // Password Field
            Rectangle {
                Layout.fillWidth: true
                height: Theme.inputHeight
                radius: height / 2
                color: Theme.surfaceContainerHighest
                border.width: pwInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                border.color: pwInput.activeFocus ? Theme.primary : Theme.outlineVariant

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceLg
                    anchors.rightMargin: Theme.spaceSm
                    spacing: Theme.spaceXs

                    TextInput {
                        id: pwInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        text: root.passwordText
                        onTextChanged: root.passwordText = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !pwInput.text
                            text: root.joinOtherMode ? "Password (optional if open)" : "Password"
                            color: Theme.onSurfaceVariant
                            font: pwInput.font
                        }

                        Keys.onEscapePressed: event => { event.accepted = true; root.resetForm(); }
                        Keys.onReturnPressed: event => { event.accepted = true; root.submitForm(); }
                    }

                    Rectangle {
                        id: eyeBtn
                        width: Theme.smallBtnSize
                        height: Theme.smallBtnSize
                        radius: height / 2
                        color: Theme.colorTransparent
                        activeFocusOnTab: true

                        Keys.onReturnPressed: event => { event.accepted = true; root.showPassword = !root.showPassword; }
                        Keys.onSpacePressed: event => { event.accepted = true; root.showPassword = !root.showPassword; }

                        StateLayer {
                            radius: parent.radius
                            hovered: eyeMouse.containsMouse
                            pressed: eyeMouse.pressed
                            focused: eyeBtn.activeFocus
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: root.showPassword ? "visibility_off" : "visibility"
                            size: Theme.iconSm
                            iconColor: Theme.onSurfaceVariant
                        }

                        MouseArea {
                            id: eyeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showPassword = !root.showPassword
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Item { Layout.fillWidth: true }

                Pill {
                    label: "Cancel"
                    fillColor: Theme.surfaceContainerHighest
                    contentColor: Theme.onSurface
                    onClicked: root.resetForm()
                }

                Pill {
                    icon: "wifi"
                    label: "Connect"
                    enabled: root.joinOtherMode ? (root.otherSsid.trim() !== "") : (root.passwordText !== "")
                    fillColor: Theme.primary
                    contentColor: Theme.onPrimary
                    stateLayerColor: Theme.onPrimary
                    onClicked: root.submitForm()
                }
            }
        }
    }

    // Network List
    ListView {
        id: wifiList
        visible: !root.inForm && NetworkService.wifiEnabled
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.qsDetailMaxHeight, Math.max(Theme.listRowHeight, contentHeight))
        clip: true
        spacing: Theme.spaceXs
        model: NetworkService.networks
        currentIndex: root.selectedIndex
        activeFocusOnTab: (visible && NetworkService.networks.length > 0) || activeFocus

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
            if (NetworkService.networks.length > 0) root.activateNetwork(NetworkService.networks[root.selectedIndex]);
        }
        Keys.onSpacePressed: event => {
            event.accepted = true;
            if (NetworkService.networks.length > 0) root.activateNetwork(NetworkService.networks[root.selectedIndex]);
        }

        delegate: Rectangle {
            id: netRow
            required property var modelData
            required property int index

            readonly property bool isConnecting: NetworkService.connecting && NetworkService.connectingSsid === modelData.ssid

            width: wifiList.width
            height: Theme.listRowHeight
            radius: height / 2
            color: modelData.active ? Theme.primaryContainer : Theme.surfaceContainerHigh

            StateLayer {
                radius: netRow.radius
                hovered: netMouse.containsMouse
                pressed: netMouse.pressed
                focused: wifiList.activeFocus && root.selectedIndex === netRow.index
                layerColor: modelData.active ? Theme.onPrimaryContainer : Theme.onSurface
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceMd

                Icon {
                    name: {
                        if (modelData.signal >= 75) return "network_wifi";
                        if (modelData.signal >= 40) return "network_wifi_3_bar";
                        if (modelData.signal > 0) return "network_wifi_1_bar";
                        return "signal_wifi_0_bar";
                    }
                    filled: modelData.active
                    size: Theme.iconMd
                    iconColor: modelData.active ? Theme.onPrimaryContainer : Theme.onSurface
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: modelData.ssid
                        color: modelData.active ? Theme.onPrimaryContainer : Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: modelData.active || netRow.isConnecting || modelData.saved
                        Layout.fillWidth: true
                        text: netRow.isConnecting ? "Connecting..." : (modelData.active ? "Connected" : "Saved")
                        color: modelData.active ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                        opacity: Theme.alphaMuted
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }
                }

                Icon {
                    visible: !modelData.active && modelData.security !== ""
                    name: "lock"
                    size: Theme.iconSm
                    iconColor: Theme.onSurfaceVariant
                }

                Icon {
                    visible: modelData.active
                    name: "check"
                    filled: true
                    size: Theme.iconMd
                    iconColor: Theme.primary
                }
            }

            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedIndex = netRow.index
                onClicked: root.activateNetwork(netRow.modelData)
            }
        }
    }

    // Wi-Fi Off Empty State
    Card {
        visible: !root.inForm && !NetworkService.wifiEnabled
        Layout.fillWidth: true
        surfaceColor: Theme.surfaceContainerHigh
        padding: Theme.spaceLg

        Text {
            anchors.centerIn: parent
            text: "Wi-Fi is turned off"
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
        }
    }

    // Bottom "Join other network" Pill
    Pill {
        visible: !root.inForm && NetworkService.wifiEnabled
        Layout.fillWidth: true
        icon: "add"
        label: "Join other network"
        fillColor: Theme.secondaryContainer
        contentColor: Theme.onSecondaryContainer
        stateLayerColor: Theme.onSecondaryContainer
        onClicked: {
            root.joinOtherMode = true;
            root.promptSsid = "";
            root.otherSsid = "";
            root.passwordText = "";
            root.showPassword = false;
            Qt.callLater(() => ssidInput.forceActiveFocus());
        }
    }
}
