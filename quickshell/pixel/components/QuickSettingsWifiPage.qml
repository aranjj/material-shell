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
        if (!targetSsid || NetworkService.busy || (!joinOtherMode && !passwordText)) return;
        const pw = passwordText;
        const isHidden = joinOtherMode;
        resetForm();
        NetworkService.connect(targetSsid, pw, isHidden);
    }

    function activateNetwork(net) {
        if (!net) return;
        if (net.saved || ["Open", "Enhanced open"].includes(net.security)) {
            NetworkService.connect(net.ssid, "", false, net.uuid);
        } else if (net.security === "Enterprise") {
            NetworkService.connectError = "Set up this enterprise network in NetworkManager first.";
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
            NetworkService.refresh();
            if (NetworkService.wifiEnabled) NetworkService.scan();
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
            visible: NetworkService.wifiEnabled && !root.inForm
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
                RotationAnimator on rotation {
                    running: NetworkService.scanning
                    from: 0
                    to: 360
                    duration: 950
                    loops: Animation.Infinite
                }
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
            enabled: NetworkService.available && !NetworkService.busy
            label: NetworkService.wifiEnabled ? "On" : "Off"
            fillColor: NetworkService.wifiEnabled ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: NetworkService.wifiEnabled ? Theme.onPrimary : Theme.onSurface
            stateLayerColor: NetworkService.wifiEnabled ? Theme.onPrimary : Theme.onSurface
            onClicked: { root.resetForm(); NetworkService.toggleWifi(); }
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
                implicitWidth: Theme.smallBtnSize
                implicitHeight: Theme.smallBtnSize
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
                textFormat: Text.PlainText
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
                Layout.preferredHeight: Theme.inputHeight
                radius: height / 2
                color: Theme.surfaceContainerHighest
                border.width: ssidInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                border.color: ssidInput.activeFocus ? Theme.primary : Theme.outlineVariant

                TextInput {
                    cursorDelegate: AccentCaret {}
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    id: ssidInput
                    clip: true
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
                Layout.preferredHeight: Theme.inputHeight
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
                        cursorDelegate: AccentCaret {}
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.onPrimary
                        id: pwInput
                        clip: true
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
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
                        implicitWidth: Theme.smallBtnSize
                        implicitHeight: Theme.smallBtnSize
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

    Text {
        visible: !root.inForm && text !== ""
        Layout.fillWidth: true
        textFormat: Text.PlainText
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        elide: Text.ElideRight
        text: !NetworkService.available ? "No Wi-Fi adapter found"
            : !NetworkService.wifiEnabled ? "Wi-Fi is off"
            : NetworkService.connecting ? "Connecting to " + NetworkService.connectingSsid + "…"
            : NetworkService.scanning ? "Looking for networks…"
            : !NetworkService.networks.length ? "No networks nearby. Refresh to scan again." : ""
    }

    ConnectionList {
        visible: !root.inForm && NetworkService.wifiEnabled && rows.length > 0
        rows: NetworkService.networks.map(n => {
            const actions = n.active ? ["Disconnect"] : n.nearby ? ["Connect"] : [];
            if (n.saved) actions.push("Auto-join", "Forget");
            const details = [];
            if (n.profile && n.profile !== n.ssid) details.push("Profile  " + n.profile);
            if (n.frequency) details.push((n.frequency / 1000).toFixed(2) + " GHz");
            if (n.ip) details.push("IP  " + n.ip);
            return {
                key: n.uuid || n.security + ":" + n.ssid, net: n, title: n.ssid,
                active: n.active, busy: NetworkService.busy,
                group: n.active ? "Connected" : !n.nearby ? "Saved · Out of range" : n.saved ? "Known networks" : "Other networks",
                subtitle: n.nearby ? n.security + "  ·  " + n.signal + "% signal" : "Saved  ·  Out of range",
                icon: n.active ? "wifi" : n.security === "Open" ? "wifi" : "wifi_lock",
                details: details.join("   ·   "), actions: actions, remove: "Forget",
                warning: "Forget " + (n.profile || n.ssid) + "? This removes its saved settings" + (n.active ? " and disconnects you." : ".")
            };
        })
        onChosen: (entry, action) => {
            const n = entry.net;
            if (action === "Forget") NetworkService.forget(n.uuid);
            else if (action === "Disconnect") NetworkService.disconnect(n.interface);
            else if (action === "Connect") root.activateNetwork(n);
            else if (action === "Auto-join") NetworkService.setAutoJoin(n.uuid, !n.autoJoin);
        }
    }

    // Bottom "Join other network" Pill
    Pill {
        visible: !root.inForm && NetworkService.wifiEnabled
        Layout.fillWidth: true
        enabled: !NetworkService.busy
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
