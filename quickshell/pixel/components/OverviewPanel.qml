import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "overview"
    property bool panelShown: false
    property bool animOpen: false
    property var clientsList: []
    property var monitorsMap: ({})
    property int selectedWs: 1

    IpcHandler {
        target: "overview"
        function toggle(): void { ShellState.toggleOverview(); }
        function open(): void { ShellState.openOverview(); }
        function close(): void {
            if (root.isOpen) ShellState.closePanel();
        }
    }

    readonly property int activeWsId: {
        const wss = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wss.length; i++) {
            if (wss[i] && wss[i].active) return wss[i].id;
        }
        return 1;
    }

    readonly property int workspaceCount: {
        let maxId = 5;
        const wss = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wss.length; i++) {
            if (wss[i] && wss[i].id > maxId && wss[i].id <= 10) maxId = wss[i].id;
        }
        for (let i = 0; i < clientsList.length; i++) {
            const wid = clientsList[i] && clientsList[i].workspace ? clientsList[i].workspace.id : 0;
            if (wid > maxId && wid <= 10) maxId = wid;
        }
        return maxId > 5 ? 10 : 5;
    }

    function refreshSnapshot() {
        snapProc.running = false;
        snapProc.running = true;
    }

    function clientsForWorkspace(wsId) {
        const out = [];
        for (let i = 0; i < clientsList.length; i++) {
            const c = clientsList[i];
            if (c && c.workspace && c.workspace.id === wsId && !c.hidden) {
                out.push(c);
            }
        }
        return out;
    }

    function switchWorkspace(wsId) {
        ShellState.closePanel();
        Quickshell.execDetached(["hyprctl", "dispatch", "workspace", "" + wsId]);
    }

    function focusClient(addr) {
        ShellState.closePanel();
        Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + addr]);
    }

    function closeClient(addr) {
        Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + addr]);
        refreshDelay.restart();
    }

    Timer {
        id: refreshDelay
        interval: Theme.durationState
        repeat: false
        onTriggered: if (root.isOpen) root.refreshSnapshot()
    }

    Process {
        id: snapProc
        command: [
            "sh", "-c",
            "printf '%s\\n__SPLIT__\\n%s\\n' \"$(hyprctl -j monitors 2>/dev/null || echo '[]')\" \"$(hyprctl -j clients 2>/dev/null || echo '[]')\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("__SPLIT__");
                if (parts.length >= 2) {
                    try {
                        const mons = JSON.parse(parts[0].trim() || "[]");
                        const mMap = ({});
                        for (let i = 0; i < mons.length; i++) {
                            if (mons[i] && mons[i].id !== undefined) {
                                mMap[mons[i].id] = mons[i];
                            }
                        }
                        root.monitorsMap = mMap;
                    } catch (e) {}
                    try {
                        const cls = JSON.parse(parts[1].trim() || "[]");
                        if (Array.isArray(cls)) root.clientsList = cls;
                    } catch (e) {}
                }
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            selectedWs = activeWsId;
            refreshSnapshot();
            panelShown = true;
            animOpen = true;
        } else {
            animOpen = false;
            exitTimer.restart();
        }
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
        const screens = Quickshell.screens || [];
        if (screens.length === 0) return null;
        const target = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name === target) return screens[i];
        }
        return screens[0];
    }

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(overviewCol.implicitWidth + Theme.spaceXl * 2, parent.width - Theme.spaceXl * 2)
        height: Math.min(overviewCol.implicitHeight + Theme.spaceXl * 2, parent.height - Theme.spaceXl * 2)
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        Rectangle {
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

            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                anchors.fill: parent
                focus: root.isOpen

                Keys.onEscapePressed: event => { event.accepted = true; ShellState.closePanel(); }
                Keys.onLeftPressed: event => {
                    event.accepted = true;
                    root.selectedWs = Math.max(1, root.selectedWs - 1);
                }
                Keys.onRightPressed: event => {
                    event.accepted = true;
                    root.selectedWs = Math.min(root.workspaceCount, root.selectedWs + 1);
                }
                Keys.onUpPressed: event => {
                    event.accepted = true;
                    if (root.selectedWs > Theme.overviewMaxColumns) root.selectedWs -= Theme.overviewMaxColumns;
                }
                Keys.onDownPressed: event => {
                    event.accepted = true;
                    if (root.selectedWs + Theme.overviewMaxColumns <= root.workspaceCount) root.selectedWs += Theme.overviewMaxColumns;
                }
                Keys.onReturnPressed: event => {
                    event.accepted = true;
                    root.switchWorkspace(root.selectedWs);
                }
                Keys.onSpacePressed: event => {
                    event.accepted = true;
                    root.switchWorkspace(root.selectedWs);
                }

                ColumnLayout {
                    id: overviewCol
                    anchors.centerIn: parent
                    spacing: Theme.spaceMd

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        Icon {
                            name: "grid_view"
                            filled: true
                            size: Theme.iconMd
                            iconColor: Theme.primary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Workspace Overview"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontTitle
                            font.weight: Theme.weightMedium
                        }

                        Text {
                            text: "Arrows · Enter · Esc"
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                        }
                    }

                    GridLayout {
                        columns: Math.min(Theme.overviewMaxColumns, root.workspaceCount)
                        rowSpacing: Theme.spaceMd
                        columnSpacing: Theme.spaceMd

                        Repeater {
                            model: root.panelShown ? root.workspaceCount : 0

                            delegate: Rectangle {
                                id: wsCard
                                required property int index
                                readonly property int wsId: index + 1
                                readonly property bool isActive: root.activeWsId === wsId
                                readonly property bool isSelected: root.selectedWs === wsId
                                readonly property var wsClients: root.clientsForWorkspace(wsId)

                                Layout.preferredWidth: Theme.overviewCardWidth
                                Layout.preferredHeight: Theme.overviewCardHeight
                                radius: Theme.radiusCard
                                color: isActive ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                border.width: (isSelected || isActive) ? Theme.focusRingWidth : Theme.borderOutline
                                border.color: isSelected ? Theme.primary : (isActive ? Theme.primaryContainer : Theme.glassBorder)
                                clip: true

                                StateLayer {
                                    radius: parent.radius
                                    hovered: wsMouse.containsMouse
                                    pressed: wsMouse.pressed
                                    focused: wsCard.isSelected
                                }

                                MouseArea {
                                    id: wsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchWorkspace(wsCard.wsId)
                                }

                                // Scaled live window boxes inside workspace preview
                                Repeater {
                                    model: wsCard.wsClients

                                    delegate: Rectangle {
                                        id: winBox
                                        required property var modelData
                                        readonly property var mon: root.monitorsMap[modelData.monitor] || ({ width: 1920, height: 1080, x: 0, y: 0 })
                                        readonly property real mw: Math.max(1, mon.width || 1920)
                                        readonly property real mh: Math.max(1, mon.height || 1080)
                                        readonly property real relX: ((modelData.at ? modelData.at[0] : 0) - (mon.x || 0)) / mw
                                        readonly property real relY: ((modelData.at ? modelData.at[1] : 0) - (mon.y || 0)) / mh
                                        readonly property real relW: (modelData.size ? modelData.size[0] : 400) / mw
                                        readonly property real relH: (modelData.size ? modelData.size[1] : 300) / mh

                                        x: Math.max(Theme.spaceXs, Math.round(relX * wsCard.width))
                                        y: Math.max(Theme.spaceXs, Math.round(relY * wsCard.height))
                                        width: Math.max(Theme.smallBtnSize, Math.min(wsCard.width - x - Theme.spaceXs, Math.round(relW * wsCard.width)))
                                        height: Math.max(Theme.smallBtnSize, Math.min(wsCard.height - y - Theme.spaceXs, Math.round(relH * wsCard.height)))
                                        radius: Theme.radiusChip
                                        color: Theme.primaryContainer
                                        border.width: Theme.borderOutline
                                        border.color: Theme.primary
                                        clip: true

                                        StateLayer {
                                            radius: parent.radius
                                            layerColor: Theme.onPrimaryContainer
                                            hovered: winMouse.containsMouse
                                            pressed: winMouse.pressed
                                        }

                                        MouseArea {
                                            id: winMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                if (mouse.button === Qt.MiddleButton) root.closeClient(winBox.modelData.address);
                                                else root.focusClient(winBox.modelData.address);
                                            }
                                        }

                                        RowLayout {
                                            anchors.centerIn: parent
                                            width: Math.min(parent.width - Theme.spaceSm, implicitWidth)
                                            spacing: Theme.spaceXs

                                            IconImage {
                                                Layout.preferredWidth: Theme.iconSm
                                                Layout.preferredHeight: Theme.iconSm
                                                source: Quickshell.iconPath((winBox.modelData.class || "application-x-executable").toLowerCase(), true)
                                            }

                                            Text {
                                                visible: winBox.width > Theme.dp(72)
                                                Layout.fillWidth: true
                                                text: winBox.modelData.class || winBox.modelData.title || ""
                                                color: Theme.onPrimaryContainer
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                                font.weight: Theme.weightMedium
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }

                                // Empty workspace label
                                Text {
                                    visible: wsCard.wsClients.length === 0
                                    anchors.centerIn: parent
                                    text: "Empty"
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }

                                // Workspace ID badge top-left
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: Theme.spaceSm
                                    width: Theme.toastBadgeHeight
                                    height: Theme.toastBadgeHeight
                                    radius: width / 2
                                    color: wsCard.isActive ? Theme.primary : Theme.surfaceContainerHighest

                                    Text {
                                        anchors.centerIn: parent
                                        text: wsCard.wsId + ""
                                        color: wsCard.isActive ? Theme.onPrimary : Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightMedium
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
