import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    PolkitAgent {
        id: polkitAgent
    }

    readonly property var flow: polkitAgent.flow
    readonly property bool isOpen: polkitAgent.isActive && !!flow && !flow.isCompleted
    readonly property bool ready: isOpen && flow.isResponseRequired && !submitted
    property bool submitted: false
    property bool showPassword: false
    property bool panelShown: false
    property bool animOpen: false
    readonly property bool flowFailed: !!flow && (flow.failed || flow.supplementaryIsError)
    readonly property var account: flow?.selectedIdentity ?? null

    IpcHandler {
        target: "polkit"
        function isRegistered(): bool { return polkitAgent.isRegistered; }
    }

    function resetInput() {
        showPassword = false;
        pwInput.clear();
        submitted = false;
        Qt.callLater(() => {
            if (root.ready) pwInput.forceActiveFocus();
            else if (root.isOpen) panelCard.forceActiveFocus();
        });
    }

    onFlowChanged: resetInput()
    onAccountChanged: resetInput()
    onReadyChanged: if (ready) Qt.callLater(() => { if (root.ready) pwInput.forceActiveFocus(); })

    Connections {
        target: root.flow
        function onIsResponseRequiredChanged() { root.resetInput(); }
        function onAuthenticationFailed() { root.resetInput(); }
    }

    onIsOpenChanged: {
        resetInput();
        if (isOpen) {
            exitTimer.stop();
            panelShown = true;
            animOpen = true;
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    function submitAuth() {
        if (!ready) return;
        const answer = pwInput.text;
        submitted = true;
        showPassword = false;
        pwInput.clear();
        panelCard.forceActiveFocus();
        flow.submit(answer);
    }

    function cancelAuth() {
        if (!isOpen) return;
        pwInput.clear();
        showPassword = false;
        flow.cancelAuthenticationRequest();
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
        }
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const targetName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        if (targetName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === targetName) return screens[i];
            }
        }
        return screens[0];
    }

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.animOpen ? 0.36 : 0
        Behavior on opacity { PanelMotion { opening: root.animOpen } }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.cancelAuth()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(Theme.polkitWidth, Math.max(0, parent.width - Theme.spaceXl * 2))
        height: bodyCol.implicitHeight + Theme.spaceLg * 2
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            PanelMotion { opening: root.animOpen }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.surfaceContainer
            Keys.onEscapePressed: root.cancelAuth()
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                PanelMotion { opening: root.animOpen }
            }

            // Absorb clicks inside card
            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: bodyCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                // Header with tonal squircle icon
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceMd

                    Rectangle {
                        Layout.preferredWidth: Theme.todayWeatherCircleSize
                        Layout.preferredHeight: Theme.todayWeatherCircleSize
                        radius: Theme.radiusTileActive
                        color: Theme.primaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: "admin_panel_settings"
                            filled: true
                            size: Theme.iconLg
                            iconColor: Theme.onPrimaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: "Authenticate"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontTitle
                            font.weight: Theme.weightMedium
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.flow ? (root.flow.message || "Administrator privileges are needed to continue.") : "Authentication is required to perform this privileged action."
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            maximumLineCount: 6
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: details.implicitHeight + Theme.spaceMd * 2
                    radius: Theme.dp(18)
                    color: Theme.surfaceContainerHigh
                    ColumnLayout {
                        id: details
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spaceMd
                        spacing: Theme.spaceXs
                        RowLayout {
                            Layout.fillWidth: true
                            Icon { name: "account_circle"; filled: true; iconColor: Theme.primary }
                            Text {
                                Layout.fillWidth: true
                                text: root.account?.username || root.account?.name || root.account?.displayName || "Administrator"
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                font.weight: Theme.weightMedium
                            }
                            Pill {
                                visible: (root.flow?.identities.length ?? 0) > 1
                                enabled: root.ready
                                label: "Switch"
                                fillColor: Theme.primaryContainer
                                contentColor: Theme.onPrimaryContainer
                                onClicked: {
                                    const ids = root.flow.identities;
                                    const index = Array.from(ids).indexOf(root.account);
                                    root.flow.selectedIdentity = ids[(index + 1) % ids.length];
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.flow?.actionId ?? ""
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.flowFailed && text.length > 0
                    text: root.flow?.supplementaryMessage ?? ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                }

                Rectangle {
                    visible: root.flowFailed
                    Layout.fillWidth: true
                    implicitHeight: errRow.implicitHeight + Theme.spaceSm * 2
                    radius: Theme.radiusCard
                    color: Theme.errorContainer

                    RowLayout {
                        id: errRow
                        anchors.fill: parent
                        anchors.margins: Theme.spaceSm
                        spacing: Theme.spaceSm

                        Icon {
                            name: "error"
                            filled: true
                            size: Theme.iconSm
                            iconColor: Theme.onErrorContainer
                        }

                        Text {
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            text: (root.flow && root.flow.supplementaryMessage && root.flow.supplementaryIsError)
                                  ? root.flow.supplementaryMessage
                                  : "Authentication failed. Please try again."
                            color: Theme.onErrorContainer
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            wrapMode: Text.Wrap
                        }
                    }
                }

                // Password Pill Input
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.inputHeight + Theme.spaceXs
                    radius: height / 2
                    color: Theme.surfaceContainerHighest
                    border.width: pwInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                    border.color: pwInput.activeFocus ? Theme.primary : Theme.glassBorder
                    opacity: root.ready ? 1 : Theme.alphaDisabled

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceMd
                        anchors.rightMargin: Theme.spaceSm
                        spacing: Theme.spaceSm

                        Icon {
                            name: "key"
                            size: Theme.iconMd
                            iconColor: Theme.onSurfaceVariant
                        }

                        TextInput {
                            cursorDelegate: AccentCaret {}
                            selectionColor: Theme.primary
                            selectedTextColor: Theme.onPrimary
                            id: pwInput
                            clip: true
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                            Accessible.name: root.flow?.inputPrompt || "Password"
                            onAccepted: root.submitAuth()
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            enabled: root.ready
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            echoMode: (root.showPassword || (root.flow && root.flow.responseVisible)) ? TextInput.Normal : TextInput.Password

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                textFormat: Text.PlainText
                                visible: !pwInput.text
                                text: (root.flow && root.flow.inputPrompt) ? root.flow.inputPrompt : "Password"
                                color: Theme.onSurfaceVariant
                                font: pwInput.font
                                elide: Text.ElideRight
                            }

                        }

                        Rectangle {
                            Layout.preferredWidth: Theme.smallBtnSize
                            Layout.preferredHeight: Theme.smallBtnSize
                            radius: height / 2
                            color: Theme.colorTransparent

                            StateLayer {
                                radius: parent.radius
                                hovered: eyeMouse.containsMouse
                                pressed: eyeMouse.pressed
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: root.showPassword ? "visibility_off" : "visibility"
                                size: Theme.iconSm
                                iconColor: Theme.onSurfaceVariant
                            }

                            MouseArea {
                                id: eyeMouse
                                enabled: root.ready && !root.flow.responseVisible
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }
                    }
                }

                // Action Pills
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Item { Layout.fillWidth: true }

                    Pill {
                        label: "Cancel"
                        fillColor: Theme.glassSurfaceContainerHighest
                        contentColor: Theme.onSurface
                        onClicked: root.cancelAuth()
                    }

                    Pill {
                        icon: "check"
                        iconFilled: true
                        label: root.ready ? "Authenticate" : "Checking…"
                        enabled: root.ready
                        fillColor: Theme.primary
                        contentColor: Theme.onPrimary
                        stateLayerColor: Theme.onPrimary
                        onClicked: root.submitAuth()
                    }
                }
            }
        }
    }
}
