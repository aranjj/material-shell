pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

Rectangle {
    id: root
    required property var host
    required property int rightInset
    property bool opened: false
    readonly property var apps: SystemTray.items.values || []
    function key(app) { return app?.id || app?.title || app?.tooltipTitle || ""; }
    function title(app) { return app?.title || app?.tooltipTitle || key(app) || "Application"; }
    readonly property var shown: {
        const pins = ConfigService.trayPinned;
        const allowed = apps.map((a, i) => i).filter(i => apps[i] && !ConfigService.trayHidden.includes(key(apps[i])));
        return allowed.sort((a,b) => {
            const rank = x => pins.includes(key(x)) ? pins.indexOf(key(x)) : 4;
            return rank(apps[a]) - rank(apps[b]) || a - b;
        }).slice(0,4);
    }
    readonly property bool alert: apps.some((a,i) => a && !shown.includes(i) && a.status === Status.NeedsAttention)
    visible: ConfigService.showSystemTray && apps.length > 0
    onVisibleChanged: if (!visible) opened = false
    height: Theme.barIslandHeight
    width: Theme.spaceMd + Theme.trayButtonSize + shown.length * (Theme.trayButtonSize + Theme.dp(4))
    radius: height / 2
    color: Theme.islandFill
    border.width: Theme.borderOutline
    border.color: Theme.islandEdge
    clip: true
    Behavior on width { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
    Connections {
        target: ShellState
        function onActivePanelChanged() { root.opened = false; }
    }

    component TrayButton: Rectangle {
        id: btn
        property var app: null
        property bool more: false
        property bool inPanel: false
        property string hint: more ? "Manage tray apps" : root.title(app)
        implicitWidth: Theme.trayButtonSize
        implicitHeight: Theme.trayButtonSize
        radius: height / 2
        color: mouse.containsMouse || activeFocus || (more && root.opened) ? Theme.islandInset : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.durationState } }
        activeFocusOnTab: enabled
        Accessible.name: hint
        Accessible.role: Accessible.Button
        Accessible.onPressAction: trigger(Qt.LeftButton)
        function trigger(button) {
            delay.stop();
            tip.visible = false;
            if (more) { root.opened = !root.opened; return; }
            if (!app) return;
            if (button === Qt.MiddleButton) app.secondaryActivate();
            else if (app.hasMenu && (app.onlyMenu || button === Qt.RightButton)) menuAnchor.open();
            else if (button === Qt.LeftButton) {
                root.opened = false;
                app.activate();
            }
        }
        Keys.onReturnPressed: trigger(Qt.LeftButton)
        Keys.onSpacePressed: trigger(Qt.LeftButton)
        Keys.onMenuPressed: trigger(Qt.RightButton)
        IconImage {
            anchors.centerIn: parent
            visible: !btn.more
            width: Theme.trayIconSize
            height: width
            source: btn.app?.icon || ""
            layer.enabled: ConfigService.monochromeTray && visible
            layer.effect: MultiEffect {
                saturation: -1
                brightness: Theme.isDark ? 0.22 : -0.18
                colorization: 0.65
                colorizationColor: Theme.onSurface
            }
        }
        Icon {
            anchors.centerIn: parent
            visible: btn.more
            name: "expand_more"
            size: Theme.iconSm
            iconColor: Theme.onSurfaceVariant
            rotation: root.opened ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.durationState } }
        }
        Rectangle {
            visible: btn.more ? root.alert : btn.app?.status === Status.NeedsAttention
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.dp(2)
            width: Theme.dp(8)
            height: width
            radius: width / 2
            color: Theme.primary
            border.color: Theme.surface
        }
        QsMenuAnchor {
            id: menuAnchor
            menu: btn.app?.menu ?? null
            anchor.window: btn.QsWindow.window
            anchor.adjustment: PopupAdjustment.Flip
            anchor.onAnchoring: {
                const content = btn.QsWindow.window?.contentItem;
                if (content) anchor.rect = content.mapFromItem(btn,0,btn.height,btn.width,Theme.spaceXs);
            }
        }
        Timer { id: delay; interval: 450; onTriggered: if (mouse.containsMouse && btn.visible && !btn.inPanel && !root.opened) tip.visible = true }
        PopupWindow {
            id: tip
            visible: false
            color: "transparent"
            anchor.window: root.host
            anchor.onAnchoring: anchor.rect = root.host.contentItem.mapFromItem(btn,0,btn.height + Theme.spaceSm,btn.width,1)
            implicitWidth: Math.min(Theme.barTooltipMaxWidth, tipText.implicitWidth + Theme.spaceMd * 2)
            implicitHeight: Theme.dp(34)
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Theme.surfaceContainerHigh
                Text {
                    id: tipText
                    anchors.centerIn: parent
                    width: parent.width - Theme.spaceMd * 2
                    text: btn.hint
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onEntered: delay.restart()
            onExited: { delay.stop(); tip.visible = false; }
            onClicked: event => btn.trigger(event.button)
            onWheel: event => { if (btn.app) btn.app.scroll(event.angleDelta.y, false); }
        }
    }

    Repeater {
        model: SystemTray.items
        TrayButton {
            required property var modelData
            required property int index
            id: slotButton
            app: modelData
            readonly property int slotIndex: root.shown.indexOf(index)
            y: (root.height - height) / 2
            x: Theme.spaceMd / 2 + Math.max(0,slotIndex) * (Theme.trayButtonSize + Theme.dp(4))
            enabled: slotIndex >= 0
            property bool entered: false
            opacity: enabled && entered ? 1 : 0
            scale: enabled && entered ? 1 : 0.6
            Behavior on x { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
            Behavior on opacity { NumberAnimation { duration: Theme.durationState } }
            Behavior on scale { NumberAnimation { duration: Theme.durationState } }
            Component.onCompleted: entered = true
        }
    }
    TrayButton {
        more: true
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceMd / 2
        anchors.verticalCenter: parent.verticalCenter
    }
    PanelWindow {
        id: popup
        screen: root.host.screen
        visible: root.opened || exitDelay.running
        color: "transparent"
        anchors { top: true; left: true; right: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "pixel-tray"
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Timer { id: exitDelay; interval: Theme.durationPanelExit }
        Connections {
            target: root
            function onOpenedChanged() {
                if (root.opened) { exitDelay.stop(); card.forceActiveFocus(); }
                else exitDelay.restart();
            }
        }
        MouseArea { anchors.fill: parent; onClicked: root.opened = false }
        Rectangle {
            id: card
            width: Theme.dp(304)
            height: list.height + Theme.dp(68)
            x: Math.max(Theme.spaceMd, popup.width - root.rightInset - width)
            y: Theme.qsTopMargin
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainerHigh
            border.color: Theme.glassBorder
            transformOrigin: Item.TopRight
            scale: root.opened ? 1 : Theme.panelEnterScale
            opacity: root.opened ? 1 : 0
            Behavior on scale { PanelMotion { opening: root.opened } }
            Behavior on opacity { PanelMotion { opening: root.opened } }
            Keys.onEscapePressed: root.opened = false
            MouseArea { anchors.fill: parent }
            Text {
                x: Theme.spaceLg
                y: Theme.spaceLg
                text: "Tray apps"
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontTitle
                font.weight: Theme.weightMedium
            }
            ListView {
                id: list
                x: Theme.spaceMd
                y: Theme.dp(54)
                width: parent.width - x * 2
                height: Math.min(contentHeight, Theme.dp(360), popup.height - card.y - Theme.dp(96))
                clip: true
                spacing: Theme.spaceXs
                model: SystemTray.items
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    readonly property string appKey: root.key(modelData)
                    readonly property bool pinned: ConfigService.trayPinned.includes(appKey)
                    readonly property bool hidden: ConfigService.trayHidden.includes(appKey)
                    width: list.width
                    height: Theme.dp(56)
                    radius: Theme.dp(18)
                    color: Theme.surfaceContainerHigh
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: event => launch.trigger(event.button)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Theme.spaceSm
                        spacing: Theme.spaceXs
                        TrayButton { id: launch; app: row.modelData; inPanel: true }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.dp(2)
                            Text {
                                Layout.fillWidth: true
                                text: launch.hint
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                            }
                            Text {
                                text: row.hidden ? "Hidden" : row.pinned ? "Pinned" : root.shown.includes(row.index) ? "In tray" : "Overflow"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                        Pill {
                            icon: "push_pin"
                            iconFilled: row.pinned
                            Accessible.name: row.pinned ? "Unpin" : "Pin"
                            fillColor: row.pinned ? Theme.primaryContainer : "transparent"
                            contentColor: row.pinned ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                            onClicked: ConfigService.setTrayPlacement(row.appKey, row.pinned ? "auto" : "pin")
                        }
                        Pill {
                            icon: row.hidden ? "visibility_off" : "visibility"
                            Accessible.name: row.hidden ? "Show" : "Hide"
                            fillColor: "transparent"
                            contentColor: Theme.onSurfaceVariant
                            onClicked: ConfigService.setTrayPlacement(row.appKey, row.hidden ? "auto" : "hide")
                        }
                    }
                }
            }
        }
    }
}
