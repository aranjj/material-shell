pragma ComponentBehavior: Bound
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

    readonly property bool isOpen: ShellState.activePanel === "wallpaper"
    property bool panelShown: false
    property bool animOpen: false
    property string query: ""
    property int selectedIndex: 0
    property string collection: "All"
    readonly property string selectedPath: filteredWallpapers[selectedIndex] || ""
    readonly property bool currentSelection: selectedPath !== "" && selectedPath === WallpaperService.currentWallpaper
    readonly property var collections: {
        const names = ["All"];
        for (const path of WallpaperService.wallpapers) {
            const name = folderFor(path);
            if (!names.includes(name)) names.push(name);
        }
        return names;
    }
    function folderFor(path) {
        const relative = path.substring(WallpaperService.wallpapersDir.length + 1);
        return relative.includes("/") ? relative.split("/")[0] : "Main collection";
    }
    function titleFor(path) {
        return WallpaperService.fileName(path).replace(/\.[^.]+$/, "").replace(/[_-]+/g, " ");
    }
    function imageUrl(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""; }
    function moveSelection(delta) {
        selectedIndex = Math.max(0, Math.min(filteredWallpapers.length - 1, selectedIndex + delta));
        wallGrid.positionViewAtIndex(selectedIndex, GridView.Contain);
    }
    function applySelection() {
        if (selectedPath && preview.status === Image.Ready && !currentSelection)
            WallpaperService.select(selectedPath);
    }
    onCollectionChanged: selectedIndex = 0

    IpcHandler {
        target: "wallpaper"
        function picker(): void { ShellState.toggleWallpaper(); }
        function toggle(): void { ShellState.toggleWallpaper(); }
        function open(): void {
            if (ShellState.activePanel !== "wallpaper") ShellState.toggleWallpaper();
        }
        function close(): void { ShellState.closePanel(); }
        function random(): void { WallpaperService.random(); }
        function next(): void { WallpaperService.next(); }
        function prev(): void { WallpaperService.prev(); }
    }

    readonly property var filteredWallpapers: {
        const list = WallpaperService.wallpapers || [];
        const q = query.trim().toLowerCase();
        const out = [];
        for (const path of list) {
            if (collection !== "All" && folderFor(path) !== collection) continue;
            if (!q || WallpaperService.fileName(path).toLowerCase().includes(q)) out.push(path);
        }
        return out;
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            query = "";
            collection = "All";
            WallpaperService.scan();
            const curIdx = filteredWallpapers.indexOf(WallpaperService.currentWallpaper);
            selectedIndex = curIdx >= 0 ? curIdx : 0;
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    onQueryChanged: selectedIndex = 0
    onFilteredWallpapersChanged: selectedIndex = Math.max(0, Math.min(selectedIndex, filteredWallpapers.length - 1))

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: root.panelShown = false
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const targetName = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        if (targetName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === targetName) return screens[i];
            }
        }
        return screens[0];
    }

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-wallpaper-picker"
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
        id: scaleContainer
        Keys.onEscapePressed: event => { event.accepted = true; ShellState.closePanel(); }
        anchors.centerIn: parent
        width: Math.min(Theme.dp(1060), root.width - Theme.dp(48))
        height: Math.min(Theme.dp(720), root.height - Theme.dp(100))
        scale: root.animOpen ? 1 : Theme.panelEnterScale
        opacity: root.animOpen ? 1 : 0
        Behavior on scale { PanelMotion { opening: root.animOpen } }
        Behavior on opacity { PanelMotion { opening: root.animOpen } }
        Rectangle {
            anchors.fill: parent
            radius: Theme.dp(32)
            color: Theme.glassSurfaceContainer
            border.width: 1
            border.color: Theme.glassBorder
            MouseArea { anchors.fill: parent }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.dp(24)
            spacing: Theme.dp(20)
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceMd
                Rectangle {
                    Layout.preferredWidth: Theme.dp(48)
                    Layout.preferredHeight: width
                    radius: Theme.dp(18)
                    color: Theme.primaryContainer
                    Icon { anchors.centerIn: parent; name: "wallpaper"; size: Theme.dp(26); iconColor: Theme.onPrimaryContainer }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.dp(2)
                    Text { text: "Make yourself at home"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.dp(26); font.weight: Font.Medium }
                    Text { text: "Wallpaper & style"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel }
                }
                Item { Layout.fillWidth: true }
                Pill {
                    icon: "close"
                    fillColor: Theme.surfaceContainerHighest
                    contentColor: Theme.onSurface
                    onClicked: ShellState.closePanel()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.dp(24)
                Rectangle {
                    Layout.preferredWidth: scaleContainer.width * 0.40
                    Layout.fillHeight: true
                    radius: Theme.dp(28)
                    color: Theme.surface
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Theme.dp(16)
                        spacing: Theme.dp(16)
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Your desktop"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody; font.weight: Font.Medium }
                            Text { text: root.currentSelection ? "CURRENT" : "PREVIEW"; color: Theme.primary; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold; font.letterSpacing: 1 }
                        }
                        ClippingRectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.dp(24)
                            color: Theme.surfaceContainerHighest
                            Image {
                                id: preview
                                opacity: status === Image.Ready ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.durationPanel } }
                                anchors.fill: parent
                                source: root.imageUrl(root.selectedPath)
                                sourceSize.width: Theme.dp(1000)
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                            }
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0; color: "#35000000" }
                                    GradientStop { position: 0.5; color: "transparent" }
                                    GradientStop { position: 1; color: "#85000000" }
                                }
                            }
                            Column {
                                visible: preview.status === Image.Ready
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: Theme.dp(24)
                                spacing: Theme.dp(2)
                                Text { text: ClockService.localeTimeText; color: "white"; font.family: Theme.fontUi; font.pixelSize: Theme.dp(46); font.weight: Font.Medium; style: Text.Outline; styleColor: "#40000000" }
                                Text { text: Qt.formatDate(ClockService.currentDate, "dddd, MMMM d"); color: "white"; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; style: Text.Outline; styleColor: "#40000000" }
                            }
                            Rectangle {
                                visible: preview.status === Image.Ready
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottomMargin: Theme.dp(20)
                                width: dockPreview.implicitWidth + Theme.dp(24)
                                height: Theme.dp(44)
                                radius: height / 2
                                color: Theme.glassSurfaceContainerHigh
                                Row {
                                    id: dockPreview
                                    anchors.centerIn: parent
                                    spacing: Theme.dp(16)
                                    Repeater {
                                        model: ["apps", "folder", "language", "photo_library"]
                                        delegate: Icon { required property string modelData; name: modelData; size: Theme.dp(22); iconColor: Theme.onSurface }
                                    }
                                }
                            }
                            Text {
                                anchors.centerIn: parent
                                width: parent.width - Theme.dp(32)
                                horizontalAlignment: Text.AlignHCenter
                                visible: preview.status !== Image.Ready
                                text: !root.selectedPath ? "Choose your next view" : preview.status === Image.Error ? "This image couldn’t be loaded" : "Loading preview…"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                wrapMode: Text.WordWrap
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.titleFor(root.selectedPath) || "Your collection awaits"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontTitle
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm
                            Row {
                                spacing: Theme.dp(4)
                                Repeater {
                                    model: [Theme.primary, Theme.secondaryContainer, Theme.tertiaryContainer, Theme.primaryContainer]
                                    delegate: Rectangle { required property color modelData; width: Theme.dp(16); height: width; radius: width / 2; color: modelData }
                                }
                            }
                            Text { Layout.fillWidth: true; text: "Adapts your shell colors"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
                        }
                        Pill {
                            Layout.fillWidth: true
                            label: root.currentSelection ? "Currently on your desktop" : "Apply wallpaper"
                            icon: root.currentSelection ? "check_circle" : "check"
                            fillColor: Theme.primary
                            contentColor: Theme.onPrimary
                            stateLayerColor: Theme.onPrimary
                            enabled: root.selectedPath !== "" && preview.status === Image.Ready && !root.currentSelection
                            onClicked: root.applySelection()
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Theme.dp(14)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.dp(48)
                        radius: height / 2
                        color: Theme.surfaceContainerHigh
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.dp(16)
                            anchors.rightMargin: Theme.dp(16)
                            spacing: Theme.spaceSm
                            Icon { name: "search"; size: Theme.iconMd; iconColor: Theme.onSurfaceVariant }
                            TextInput {
                                cursorDelegate: AccentCaret {}
                                selectedTextColor: Theme.onPrimary
                                id: searchInput
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                color: Theme.onSurface
                                selectionColor: Theme.primary
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                text: root.query
                                onTextChanged: root.query = text
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !searchInput.text; text: "Find a wallpaper"; color: Theme.onSurfaceVariant; font: searchInput.font }
                                Keys.onEscapePressed: event => { event.accepted = true; ShellState.closePanel(); }
                                Keys.onDownPressed: event => { event.accepted = true; root.moveSelection(wallGrid.columns); }
                                Keys.onUpPressed: event => { event.accepted = true; root.moveSelection(-wallGrid.columns); }
                                Keys.onLeftPressed: event => { if (text.length === 0) { event.accepted = true; root.moveSelection(-1); } }
                                Keys.onRightPressed: event => { if (text.length === 0) { event.accepted = true; root.moveSelection(1); } }
                                Keys.onReturnPressed: event => { event.accepted = true; root.applySelection(); }
                            }
                        }
                    }
                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.dp(36)
                        contentWidth: collectionRow.implicitWidth
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.HorizontalFlick
                        Row {
                            id: collectionRow
                            spacing: Theme.spaceSm
                            Repeater {
                                model: root.collections
                                delegate: Pill {
                                    required property string modelData
                                    label: modelData
                                    icon: root.collection === modelData ? "check" : ""
                                    implicitHeight: Theme.dp(34)
                                    fillColor: root.collection === modelData ? Theme.secondaryContainer : Theme.surfaceContainerHigh
                                    contentColor: root.collection === modelData ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
                                    onClicked: root.collection = modelData
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: WallpaperService.scanning ? "Finding your wallpapers…" : root.filteredWallpapers.length + " wallpapers"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel }
                        Pill {
                            icon: "shuffle"
                            label: "Surprise me"
                            enabled: root.filteredWallpapers.length > 1
                            fillColor: Theme.surfaceContainerHigh
                            contentColor: Theme.onSurface
                            onClicked: {
                                root.selectedIndex = (root.selectedIndex + 1 + Math.floor(Math.random() * (root.filteredWallpapers.length - 1))) % root.filteredWallpapers.length;
                                wallGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        GridView {
                            id: wallGrid
                            readonly property int columns: width < Theme.dp(420) ? 2 : 3
                            anchors.fill: parent
                            clip: true
                            cellWidth: width / columns
                            cellHeight: cellWidth * 0.82 + Theme.dp(28)
                            model: root.filteredWallpapers
                            currentIndex: root.selectedIndex
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Item {
                                id: wallCell
                                required property string modelData
                                required property int index
                                readonly property bool chosen: root.selectedIndex === index
                                width: wallGrid.cellWidth
                                height: wallGrid.cellHeight
                                Column {
                                    anchors.fill: parent
                                    anchors.margins: Theme.dp(5)
                                    spacing: Theme.dp(6)
                                    Rectangle {
                                        width: parent.width
                                        height: width * 0.82
                                        radius: Theme.dp(22)
                                        color: Theme.colorTransparent
                                        border.width: wallCell.chosen ? Theme.dp(2) : 0
                                        border.color: Theme.primary
                                        ClippingRectangle {
                                            anchors.fill: parent
                                            anchors.margins: wallCell.chosen ? Theme.dp(5) : 0
                                            radius: Theme.dp(18)
                                            color: Theme.surfaceContainerHigh
                                            Behavior on anchors.margins { NumberAnimation { duration: Theme.durationState } }
                                            Image { anchors.fill: parent; source: root.imageUrl(wallCell.modelData); sourceSize.width: 360; asynchronous: true; fillMode: Image.PreserveAspectCrop }
                                            Rectangle {
                                                visible: WallpaperService.currentWallpaper === wallCell.modelData
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: Theme.dp(8)
                                                width: Theme.dp(26); height: width; radius: width / 2
                                                color: Theme.primaryContainer
                                                Icon { anchors.centerIn: parent; name: "check"; size: Theme.dp(16); iconColor: Theme.onPrimaryContainer }
                                            }
                                            StateLayer { anchors.fill: parent; radius: Theme.dp(18); hovered: tileMouse.containsMouse; pressed: tileMouse.pressed }
                                            MouseArea {
                                                id: tileMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: { root.selectedIndex = wallCell.index; searchInput.forceActiveFocus(); }
                                            }
                                        }
                                    }
                                    Text { width: parent.width; text: root.titleFor(wallCell.modelData); color: wallCell.chosen ? Theme.primary : Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
                                }
                            }
                        }
                        Column {
                            visible: root.filteredWallpapers.length === 0
                            anchors.centerIn: parent
                            width: parent.width
                            spacing: Theme.spaceMd
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "image_search"; size: Theme.dp(40); iconColor: Theme.primary }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.query ? "No wallpapers match your search" : "No wallpapers here yet"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody; wrapMode: Text.WordWrap }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.query ? "Try another name or collection." : "Add images to your wallpaper folder."; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; wrapMode: Text.WordWrap }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Pill {
                            icon: "folder_open"
                            label: "Open folder"
                            fillColor: Theme.surfaceContainerHigh
                            contentColor: Theme.onSurface
                            onClicked: Quickshell.execDetached(["xdg-open", WallpaperService.wallpapersDir])
                        }
                        Item { Layout.fillWidth: true }
                        Pill {
                            icon: "refresh"
                            fillColor: Theme.surfaceContainerHigh
                            contentColor: Theme.onSurface
                            enabled: !WallpaperService.scanning
                            onClicked: WallpaperService.scan()
                        }
                    }
                }
            }
        }
    }
}
