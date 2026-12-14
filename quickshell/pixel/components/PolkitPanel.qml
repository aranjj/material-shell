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
    property bool testMode: false
    property bool isChecking: false
    property bool showPassword: false

    readonly property bool isOpen: polkitAgent.isActive || testMode
    property bool panelShown: false
    property bool animOpen: false

    readonly property bool flowFailed: flow ? flow.failed : false
    readonly property bool flowCompleted: flow ? flow.isCompleted : false

    IpcHandler {
        target: "polkit"
        function isRegistered(): bool { return polkitAgent.isRegistered; }
        function test(): void {
            root.testMode = !root.testMode;
        }
    }

    onFlowFailedChanged: {
        if (flowFailed) {
            isChecking = false;
            pwInput.text = "";
            pwInput.forceActiveFocus();
        }
    }

    onFlowCompletedChanged: {
        if (flowCompleted) isChecking = false;
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            isChecking = false;
            showPassword = false;
            pwInput.text = "";
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => pwInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    function submitAuth() {
        if (isChecking) return;
        if (testMode) {
            testMode = false;
            return;
        }
        if (flow) {
            isChecking = true;
            flow.submit(pwInput.text);
        }
    }

    function cancelAuth() {
        isChecking = false;
        if (testMode) {
            testMode = false;
            return;
        }
        if (flow) flow.cancelAuthenticationRequest();
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanel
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

    // Outside-click cancels authentication
    MouseArea {
        anchors.fill: parent
        onClicked: root.cancelAuth()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(Theme.polkitWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.spaceXl * 2))
        height: bodyCol.implicitHeight + Theme.spaceLg * 2
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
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
                            text: "Authentication Required"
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
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }
                }

                // Error Banner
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
                            text: (root.flow && root.flow.supplementaryMessage && root.flow.supplementaryIsError)
                                  ? root.flow.supplementaryMessage
                                  : "Authentication failed. Please try again."
                            color: Theme.onErrorContainer
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // Password Pill Input
                Rectangle {
                    Layout.fillWidth: true
                    height: Theme.inputHeight + Theme.spaceXs
                    radius: height / 2
                    color: Theme.glassSurfaceContainerHigh
                    border.width: pwInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                    border.color: pwInput.activeFocus ? Theme.primary : Theme.glassBorder
                    opacity: root.isChecking ? Theme.alphaDisabled : 1.0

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
                            id: pwInput
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            enabled: !root.isChecking
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            echoMode: (root.showPassword || (root.flow && root.flow.responseVisible)) ? TextInput.Normal : TextInput.Password

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                visible: !pwInput.text
                                text: (root.flow && root.flow.inputPrompt) ? root.flow.inputPrompt : "Password"
                                color: Theme.onSurfaceVariant
                                font: pwInput.font
                                elide: Text.ElideRight
                            }

                            Keys.onEscapePressed: event => {
                                event.accepted = true;
                                root.cancelAuth();
                            }
                            Keys.onReturnPressed: event => {
                                event.accepted = true;
                                root.submitAuth();
                            }
                        }

                        Rectangle {
                            width: Theme.smallBtnSize
                            height: Theme.smallBtnSize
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
                        label: root.isChecking ? "Checking..." : "Authenticate"
                        enabled: !root.isChecking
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
