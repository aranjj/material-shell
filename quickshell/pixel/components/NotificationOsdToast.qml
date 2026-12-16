import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    property bool keepOsdOnExit: false
    readonly property bool showOsd: OsdService.active || keepOsdOnExit
    readonly property bool showPowerProfile: showOsd && OsdService.powerProfile !== ""
    readonly property int cardWidth: showOsd ? Theme.toastWidth : Theme.dp(390)
    readonly property var currentNotif: NotificationService.currentToast
    readonly property bool showNotification: ConfigService.notificationsEnabled && currentNotif !== null && !NotificationService.dnd
    readonly property bool shouldShow: OsdService.active || showNotification

    Connections {
        target: OsdService
        function onActiveChanged() {
            root.keepOsdOnExit = OsdService.active || !root.showNotification;
        }
    }
    onShowNotificationChanged: {
        if (showNotification && !OsdService.active) keepOsdOnExit = false;
    }

    property bool toastShown: false
    property bool animOpen: false

    onShouldShowChanged: {
        if (shouldShow) {
            exitTimer.stop();
            if (!OsdService.active) keepOsdOnExit = false;
            toastShown = true;
            animOpen = true;
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: root.toastShown = false
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const focusedName = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        if (focusedName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === focusedName) return screens[i];
            }
        }
        return screens[0];
    }

    visible: toastShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-toast"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
    }

    margins {
        top: Theme.qsTopMargin
    }

    implicitWidth: root.cardWidth
    implicitHeight: toastCard.height

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: toastScaleContainer
        width: root.cardWidth
        height: toastCard.height
        transformOrigin: Item.Top
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            PanelMotion { opening: root.animOpen }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: toastCard
            width: root.cardWidth
            height: (root.showPowerProfile ? profileCard.implicitHeight : root.showOsd ? osdRow.implicitHeight : notifCol.implicitHeight) + Theme.spaceLg * 2
            radius: Theme.radiusCard
            color: Theme.islandFill
            border.width: Theme.borderOutline
            border.color: Theme.islandEdge
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                PanelMotion { opening: root.animOpen }
            }

            Binding {
                target: NotificationService
                property: "toastPaused"
                value: toastMouse.containsMouse
            }

            StateLayer {
                radius: toastCard.radius
                hovered: !root.showOsd && toastMouse.containsMouse
                pressed: !root.showOsd && toastMouse.pressed
                enabled: !root.showOsd
            }

            MouseArea {
                id: toastMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.showOsd ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: mouse => {
                    if (root.showOsd || !root.currentNotif) return;
                    if (mouse.button === Qt.RightButton) {
                        NotificationService.dismissToast(root.currentNotif.id);
                    } else {
                        const n = root.currentNotif.notif;
                        if (n && n.actions && n.actions.length > 0) {
                            n.actions[0].invoke();
                        } else {
                            ShellState.openNotifications();
                        }
                        NotificationService.dismissToast(root.currentNotif.id);
                    }
                }
            }

            // ── Priority 1: OSD Slider-style Bar (1.5s) ──────────────────────
            RowLayout {
                id: osdRow
                visible: root.showOsd && !root.showPowerProfile
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                Icon {
                    name: OsdService.icon
                    filled: !OsdService.muted
                    size: Theme.iconMd
                    iconColor: OsdService.muted ? Theme.onSurfaceVariant : Theme.primary
                }

                Item {
                    id: osdBarWrap
                    Layout.fillWidth: true
                    height: Theme.osdBarHeight * 2

                    Rectangle {
                        id: osdHandle
                        width: Theme.sliderHandleWidth
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter
                        radius: width / 2
                        color: OsdService.muted ? Theme.outlineVariant : Theme.primary
                        x: Math.max(0, osdBarWrap.width - width) * Math.max(0, Math.min(1, OsdService.value))

                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }
                    }

                    Rectangle {
                        readonly property real segW: Math.max(0, osdHandle.x - Theme.sliderGap)
                        visible: segW > 1
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: segW
                        height: Theme.osdBarHeight
                        radius: Math.min(height / 2, segW / 2)
                        color: OsdService.muted ? Theme.outlineVariant : Theme.primary
                    }

                    Rectangle {
                        readonly property real startX: osdHandle.x + osdHandle.width + Theme.sliderGap
                        readonly property real segW: Math.max(0, osdBarWrap.width - startX)
                        visible: segW > 1
                        x: startX
                        anchors.verticalCenter: parent.verticalCenter
                        width: segW
                        height: Theme.osdBarHeight
                        radius: Math.min(height / 2, segW / 2)
                        color: Theme.glassSurfaceContainerHighest
                    }
                }

                Text {
                    Layout.preferredWidth: Theme.osdLabelWidth
                    horizontalAlignment: Text.AlignRight
                    text: OsdService.label
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    font.features: ({ "tnum": 1 })
                }
            }

            ColumnLayout {
                id: profileCard
                visible: root.showPowerProfile
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceSm

                Text {
                    text: "Power profile"
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    Accessible.name: "Power profile: " + (OsdService.powerProfile === "power-saver" ? "Power Saver"
                        : OsdService.powerProfile === "performance" ? "Performance" : "Balanced")
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs

                    Repeater {
                        model: [
                            { key: "power-saver", label: "Power Saver", icon: "eco" },
                            { key: "balanced", label: "Balanced", icon: "balance" },
                            { key: "performance", label: "Performance", icon: "bolt" }
                        ]

                        delegate: Rectangle {
                            id: profileTile
                            required property var modelData
                            readonly property bool selected: modelData.key === OsdService.powerProfile
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: Theme.dp(58)
                            radius: Theme.dp(16)
                            color: selected ? Theme.primary : Theme.glassSurfaceContainerHighest
                            Behavior on color { ColorAnimation { duration: Theme.durationState } }

                            Column {
                                anchors.centerIn: parent
                                spacing: Theme.spaceXs

                                Icon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    name: profileTile.modelData.icon
                                    filled: profileTile.selected
                                    size: Theme.iconMd
                                    iconColor: profileTile.selected ? Theme.onPrimary : Theme.onSurfaceVariant
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: profileTile.modelData.label
                                    color: profileTile.selected ? Theme.onPrimary : Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: profileTile.selected ? Theme.weightMedium : Theme.weightRegular
                                }
                            }
                        }
                    }
                }
            }

            // ── Priority 2: Single Notification Toast + Stacked Count Badge ──
            ColumnLayout {
                id: notifCol
                visible: !root.showOsd && root.currentNotif !== null
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Rectangle {
                        width: Theme.dp(32); height: width; radius: Theme.dp(12)
                        color: Theme.primaryContainer
                        Image {
                            id: toastAppIcon
                            anchors.centerIn: parent
                            width: Theme.iconMd; height: width
                            source: root.currentNotif && root.currentNotif.appIcon ? Quickshell.iconPath(root.currentNotif.appIcon) : ""
                            fillMode: Image.PreserveAspectFit
                        }
                        Icon { anchors.centerIn: parent; visible: toastAppIcon.status !== Image.Ready; name: "notifications"; size: Theme.iconSm; iconColor: Theme.onPrimaryContainer }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.currentNotif ? (root.currentNotif.appName + " · " + root.currentNotif.timeStr) : ""
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }

                    // Stacked count badge "+2"
                    Rectangle {
                        visible: NotificationService.stackedCount > 0
                        implicitWidth: stackText.implicitWidth + Theme.spaceSm * 2
                        height: Theme.toastBadgeHeight
                        radius: height / 2
                        color: Theme.primaryContainer

                        Text {
                            id: stackText
                            anchors.centerIn: parent
                            text: "+" + NotificationService.stackedCount
                            color: Theme.onPrimaryContainer
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            font.weight: Theme.weightMedium
                        }
                    }

                    Rectangle {
                        width: Theme.smallBtnSize
                        height: Theme.smallBtnSize
                        radius: height / 2
                        color: Theme.colorTransparent

                        StateLayer {
                            radius: parent.radius
                            hovered: closeToastMouse.containsMouse
                            pressed: closeToastMouse.pressed
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: Theme.iconSm
                            iconColor: Theme.onSurfaceVariant
                        }

                        MouseArea {
                            id: closeToastMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.currentNotif) NotificationService.dismissToast(root.currentNotif.id);
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    text: root.currentNotif ? root.currentNotif.summary : ""
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    visible: root.currentNotif && root.currentNotif.body !== ""
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: root.currentNotif ? root.currentNotif.body : ""
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs
                    visible: toastActions.count > 0
                    Repeater {
                        id: toastActions
                        model: root.currentNotif && root.currentNotif.notif ? root.currentNotif.notif.actions : []
                        delegate: Pill {
                            required property var modelData
                            label: modelData.text || "Open"
                            onClicked: {
                                const id = root.currentNotif ? root.currentNotif.id : -1;
                                modelData.invoke();
                                NotificationService.dismissToast(id);
                            }
                        }
                    }
                }
            }
        }
    }
}
