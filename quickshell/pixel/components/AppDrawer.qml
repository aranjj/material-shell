import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root
    readonly property bool isOpen: ShellState.activePanel === "appDrawer"
    property bool panelShown: false
    property bool animOpen: false
    property string query: ""
    property string section: "all"
    property var pinMenuApp: null
    onPinMenuAppChanged: if (pinMenuApp === null && isOpen) Qt.callLater(() => searchInput.forceActiveFocus())
    property int selectedIndex: 0
    property bool navigatingGrid: false

    readonly property var allApps: {
        const apps = (LauncherService.allApplications || []).filter(app => app && app.name);
        return apps.slice().sort((a, b) => (a.name || "").localeCompare(b.name || "", undefined, {sensitivity: "base"}));
    }
    property var masks: ({})
    readonly property var maskSources: ConfigService.drawerThemed && isOpen
        ? [...new Set(allApps.map(app => Quickshell.iconPath(app.icon || "application-x-executable", true)).filter(Boolean))] : []
    onMaskSourcesChanged: if (maskSources.length) maskDelay.restart()
    Timer {
        id: maskDelay
        interval: 120
        onTriggered: {
            if (maskProcess.running) { restart(); return; }
            const missing = root.maskSources.filter(src => !root.masks[src]);
            if (!missing.length) return;
            maskProcess.command = ["python3", Qt.resolvedUrl("../scripts/make-monochrome-mask.py").toString().replace(/^file:\/\//, ""),
                "--batch", ConfigService.homeDir + "/.cache/hyprquickshell/drawer-icons", JSON.stringify(missing)];
            maskProcess.running = true;
        }
    }
    Process {
        id: maskProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.masks = Object.assign({}, root.masks, JSON.parse(text)); }
                catch (e) { console.warn("Drawer icon masks unavailable", e); }
            }
        }
    }
    readonly property var visibleApps: {
        const term = query.trim().toLocaleLowerCase();
        let apps = allApps;
        if (term) {
            apps = apps.filter(app => ((app.name || "") + " " + (app.genericName || "") + " " + (app.id || "")).toLocaleLowerCase().includes(term));
        } else if (section === "pinned") {
            const pins = ConfigService.pinnedApps || [];
            apps = pins.map(id => LauncherService.findApp(id)).filter(app => app && app.name);
        } else if (section === "recent") {
            apps = allApps.filter(app => LauncherService.frecencyMap[app.id]);
            apps = apps.slice().sort((a, b) => (LauncherService.frecencyMap[b.id]?.lastUsed || 0) - (LauncherService.frecencyMap[a.id]?.lastUsed || 0));
        }
        return apps;
    }
    onVisibleAppsChanged: {
        selectedIndex = 0;
        navigatingGrid = false;
        if (appGrid) appGrid.positionViewAtBeginning();
    }

    function moveSelection(delta) {
        const count = visibleApps.length;
        if (count <= 0) {
            selectedIndex = 0;
            return;
        }
        navigatingGrid = true;
        const next = Math.max(0, Math.min(count - 1, selectedIndex + delta));
        if (next !== selectedIndex) {
            selectedIndex = next;
        }
        if (appGrid) appGrid.positionViewAtIndex(selectedIndex, GridView.Contain);
    }

    function launchSelected() {
        const app = visibleApps[selectedIndex] || visibleApps[0];
        if (app) launch(app);
    }

    function launch(app) {
        if (!app) return;
        ShellState.closePanel();
        LauncherService.launchApp(app);
    }

    IpcHandler {
        target: "appdrawer"
        function toggle(): void { ShellState.toggleAppDrawer(); }
        function open(): void { ShellState.openAppDrawer(); }
        function close(): void { if (root.isOpen) ShellState.closePanel(); }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            query = "";
            section = "all";
            pinMenuApp = null;
            selectedIndex = 0;
            navigatingGrid = false;
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }
    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        onTriggered: if (!root.isOpen) root.panelShown = false
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const name = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        for (const s of screens) if (s && s.name === name) return s;
        return screens[0];
    }
    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-app-drawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea { anchors.fill: parent; onClicked: ShellState.closePanel() }

    Item {
        id: drawerBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: 0
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.dockTotalHeight + Theme.spaceLg + Theme.spaceXs
        width: Math.min(Theme.dp(640), parent.width - Theme.spaceXl * 2)
        height: Math.min(Theme.dp(700), parent.height - Theme.dockTotalHeight - Theme.spaceXl * 3)
        transformOrigin: Item.Bottom
        scale: root.animOpen ? 1 : Theme.panelEnterScale
        opacity: root.animOpen ? 1 : 0
        Behavior on scale { PanelMotion { opening: root.animOpen } }
        Behavior on opacity { PanelMotion { opening: root.animOpen } }
        Rectangle {
            anchors.fill: parent
            radius: Theme.dp(32)
            color: Theme.glassSurfaceContainer
            Behavior on color { ColorAnimation { duration: Theme.durationState } }
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            clip: true
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceXl
                spacing: Theme.spaceMd
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: drawerBox.width - Theme.spaceXl * 2
                    spacing: Theme.spaceMd
                    ColumnLayout {
                        spacing: Theme.dp(1)
                        Text { text: "Apps"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.dp(23); font.weight: Font.DemiBold }
                        Text { text: root.allApps.length + " installed"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                    }
                    Item { Layout.fillWidth: true }
                    Pill { icon: "close"; fillColor: Theme.surfaceContainerHigh; contentColor: Theme.onSurface; onClicked: ShellState.closePanel() }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Theme.dp(50)
                    radius: height / 2
                    color: Theme.surfaceContainerHighest
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceLg
                        anchors.rightMargin: Theme.spaceLg
                        spacing: Theme.spaceMd
                        Icon { name: "search"; size: Theme.iconLg; iconColor: Theme.onSurfaceVariant }
                        TextInput {
                            cursorDelegate: AccentCaret {}
                            selectionColor: Theme.primary
                            selectedTextColor: Theme.onPrimary
                            id: searchInput
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            color: Theme.onSurface
                            text: root.query
                            onTextChanged: {
                                root.query = text;
                                root.selectedIndex = 0;
                                root.navigatingGrid = false;
                            }
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true;
                                    if (root.pinMenuApp !== null) root.pinMenuApp = null;
                                    else ShellState.closePanel();
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    event.accepted = true;
                                    root.launchSelected();
                                } else if (event.key === Qt.Key_Down) {
                                    event.accepted = true;
                                    root.moveSelection(appGrid.columns);
                                } else if (event.key === Qt.Key_Up) {
                                    event.accepted = true;
                                    root.moveSelection(-appGrid.columns);
                                } else if (event.key === Qt.Key_Right && (root.navigatingGrid || searchInput.text === "")) {
                                    event.accepted = true;
                                    root.moveSelection(1);
                                } else if (event.key === Qt.Key_Left && (root.navigatingGrid || searchInput.text === "")) {
                                    event.accepted = true;
                                    root.moveSelection(-1);
                                }
                            }
                            Text {
                                anchors.fill: parent
                                visible: !searchInput.text
                                verticalAlignment: Text.AlignVCenter
                                text: "Search apps"
                                color: Theme.onSurfaceVariant
                                font: searchInput.font
                            }
                        }
                        Icon {
                            visible: root.query !== ""
                            name: "close"
                            size: Theme.iconSm
                            iconColor: Theme.onSurfaceVariant
                            MouseArea { anchors.fill: parent; onClicked: { root.query = ""; searchInput.forceActiveFocus(); } }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm
                    Repeater {
                        model: [{id:"all", label:"All apps"}, {id:"pinned", label:"Pinned"}, {id:"recent", label:"Recent"}]
                        delegate: Chip {
                            required property var modelData
                            label: modelData.label
                            selected: root.section === modelData.id && !root.query
                            onClicked: { root.query = ""; root.section = modelData.id; searchInput.forceActiveFocus(); }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text { text: root.visibleApps.length + " apps"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    GridView {
                        id: appGrid
                        anchors.fill: parent
                        anchors.rightMargin: Theme.spaceMd
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        readonly property int columns: width < Theme.dp(520) ? 4 : 5
                        cellWidth: width / columns
                        cellHeight: Theme.dp(106)
                        model: root.visibleApps
                        delegate: Item {
                            id: appCell
                            required property var modelData
                            required property int index
                            width: appGrid.cellWidth
                            height: appGrid.cellHeight
                            Rectangle {
                                id: hitSurface
                                readonly property bool isSelected: root.visibleApps.length > 0 && appCell.index === root.selectedIndex
                                anchors.fill: parent
                                anchors.margins: Theme.spaceXs
                                radius: Theme.dp(20)
                                color: isSelected ? Theme.secondaryContainer : (appMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.colorTransparent)
                                border.width: isSelected ? Theme.borderOutline : 0
                                border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.55)
                                scale: appMouse.pressed ? 0.94 : 1
                                Behavior on color { ColorAnimation { duration: Theme.durationState } }
                                Behavior on scale { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - Theme.spaceSm * 2
                                    spacing: Theme.spaceSm
                                    Rectangle {
                                        id: appBadge
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Theme.dp(52); height: width
                                        readonly property string path: Quickshell.iconPath(appCell.modelData.icon || "application-x-executable", true)
                                        radius: ConfigService.dockIconShape === "circle" ? width / 2 : Theme.dp(ConfigService.dockIconShape === "rounded" ? 11 : 18)
                                        color: ConfigService.drawerThemed ? Theme.primaryContainer : Theme.colorTransparent
                                        Controls.ColorImage {
                                            id: tinted
                                            anchors.centerIn: parent
                                            width: Theme.dp(30); height: width
                                            color: Theme.onPrimaryContainer
                                            source: ConfigService.drawerThemed ? (root.masks[appBadge.path] || "") : ""
                                            visible: status === Image.Ready
                                            fillMode: Image.PreserveAspectFit
                                        }
                                        Image {
                                            anchors.centerIn: parent
                                            visible: !tinted.visible
                                            width: ConfigService.drawerThemed ? Theme.dp(32) : parent.width
                                            height: width
                                            source: appBadge.path
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }
                                    }
                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        text: appCell.modelData.name || "App"
                                        color: hitSurface.isSelected ? Theme.onSecondaryContainer : Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontLabel
                                        font.weight: Font.Medium
                                    }
                                }
                                MouseArea {
                                    id: appMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            DesktopItemsService.message = "";
                                            root.pinMenuApp = appCell.modelData;
                                        } else root.launch(appCell.modelData);
                                    }
                                    onPressAndHold: { DesktopItemsService.message = ""; root.pinMenuApp = appCell.modelData; }
                                }
                            }
                        }
                    }
                    Item {
                        id: appScrollBar
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: Theme.spaceMd
                        visible: appGrid.contentHeight > appGrid.height + Theme.dp(2)
                        readonly property real maxScroll: Math.max(0, appGrid.contentHeight - appGrid.height)

                        function scrollTo(handleY) {
                            const travel = Math.max(1, rail.height - scrollHandle.height);
                            appGrid.contentY = maxScroll * Math.max(0, Math.min(1, handleY / travel));
                        }

                        Rectangle {
                            id: rail
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.dp(4)
                            radius: width / 2
                            color: Theme.outlineVariant
                            opacity: 0.4
                        }
                        Rectangle {
                            id: scrollHandle
                            x: rail.x
                            y: (rail.height - height) * Math.max(0, Math.min(1, appGrid.contentY / Math.max(1, appScrollBar.maxScroll)))
                            width: rail.width
                            height: Math.min(rail.height, Math.max(Theme.dp(32), rail.height * appGrid.height / Math.max(1, appGrid.contentHeight)))
                            radius: width / 2
                            color: Theme.onSurfaceVariant
                            opacity: scrollMouse.pressed || scrollMouse.containsMouse ? 0.9 : 0.65
                        }
                        MouseArea {
                            id: scrollMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            property real grabOffset: 0
                            onPressed: mouse => {
                                const onHandle = mouse.y >= scrollHandle.y && mouse.y <= scrollHandle.y + scrollHandle.height;
                                grabOffset = onHandle ? mouse.y - scrollHandle.y : scrollHandle.height / 2;
                                appScrollBar.scrollTo(mouse.y - grabOffset);
                            }
                            onPositionChanged: mouse => {
                                if (pressed) appScrollBar.scrollTo(mouse.y - grabOffset);
                            }
                        }
                    }
                    Column {
                        visible: root.visibleApps.length === 0
                        anchors.centerIn: parent
                        spacing: Theme.spaceMd
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "search_off"; size: Theme.dp(32); iconColor: Theme.primary }
                        Text { text: root.query ? "No apps found" : "Nothing here yet"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontTitle }
                    }
                }
            }
        }
        Item {
            anchors.fill: parent
            visible: root.pinMenuApp !== null
            z: 100
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: root.pinMenuApp = null }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.dp(20)
                width: Math.min(parent.width - Theme.dp(32), Theme.dp(340))
                height: pinActions.implicitHeight + Theme.dp(32)
                radius: Theme.dp(24)
                color: Theme.surfaceContainerHigh
                border.width: 1
                border.color: Theme.outlineVariant
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: pinActions
                    anchors.fill: parent
                    anchors.margins: Theme.dp(16)
                    spacing: Theme.spaceSm
                    Text {
                        Layout.fillWidth: true
                        text: root.pinMenuApp ? root.pinMenuApp.name : ""
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontTitle
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: DesktopItemsService.message || (ConfigService.isPinned(root.pinMenuApp) ? "Pinned in your dock" : "Add this app to your dock or Desktop")
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        wrapMode: Text.WordWrap
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm
                        Pill {
                            icon: ConfigService.isPinned(root.pinMenuApp) ? "keep_off" : "keep"
                            label: ConfigService.isPinned(root.pinMenuApp) ? "Unpin from dock" : "Pin to dock"
                            enabled: ConfigService.isPinned(root.pinMenuApp) || (ConfigService.pinnedApps || []).length < Theme.dockMaxPinned
                            onClicked: ConfigService.togglePin(root.pinMenuApp)
                        }
                        Pill {
                            icon: "desktop_windows"
                            label: "Pin to desktop"
                            enabled: !DesktopItemsService.busy
                            onClicked: DesktopItemsService.pinApp(root.pinMenuApp)
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Item { Layout.fillWidth: true }
                        Pill {
                            label: "Done"
                            fillColor: Theme.surfaceContainerHighest
                            contentColor: Theme.onSurface
                            onClicked: root.pinMenuApp = null
                        }
                    }
                }
            }
        }
    }
}
