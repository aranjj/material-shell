import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "clipboard"
    property bool panelShown: false
    property bool animOpen: false
    property string searchQuery: ""
    property int selectedIndex: 0
    property int thumbRev: 0
    readonly property bool hasPreview: filteredItems.length > 0

    readonly property var filteredItems: {
        const all = ClipboardService.items || [];
        const q = searchQuery.trim().toLowerCase();
        if (!q) return all;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            const hay = (it.isImage ? ("image " + it.preview) : it.preview).toLowerCase();
            if (hay.includes(q)) out.push(it);
        }
        return out;
    }

    readonly property var currentItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
        ? filteredItems[selectedIndex]
        : null

    IpcHandler {
        target: "clipboard"
        function toggle(): void { ShellState.toggleClipboard(); }
        function open(): void { ShellState.openClipboard(); }
        function close(): void { ShellState.closePanel(); }
    }

    Connections {
        target: ClipboardService
        function onThumbReady(id) {
            root.thumbRev++;
        }
    }

    onCurrentItemChanged: {
        ClipboardService.requestPreview(currentItem);
    }

    onFilteredItemsChanged: {
        if (selectedIndex >= filteredItems.length) {
            selectedIndex = Math.max(0, filteredItems.length - 1);
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            searchQuery = "";
            selectedIndex = 0;
            ClipboardService.refresh();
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
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
        }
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
    WlrLayershell.namespace: "pixel-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Outside-click dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(root.hasPreview ? Theme.clipboardWidth : Theme.dp(480), parent.width - Theme.spaceXl * 2)
        height: Math.min(root.hasPreview ? Theme.clipboardHeight : Theme.dp(390), parent.height - Theme.spaceXl * 2)
        Behavior on width { NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter } }
        Behavior on height { NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter } }
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner panel card (1 NumberAnimation: opacity)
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

            // Absorb clicks inside panel
            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.dp(2)
                        Text { text: "Clipboard"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.dp(22); font.weight: Font.Medium }
                        Text { text: ClipboardService.items.length + " saved items"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                    }
                    Pill { icon: "close"; fillColor: Theme.surfaceContainerHigh; onClicked: ShellState.closePanel() }
                }

                // Top Header + Search Bar + Clear All
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Rectangle {
                        Layout.fillWidth: true
                        height: Theme.inputHeight
                        radius: height / 2
                        color: Theme.surfaceContainerHigh
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spaceMd
                            anchors.rightMargin: Theme.spaceMd
                            spacing: Theme.spaceSm

                            Icon {
                                name: "content_paste"
                                filled: true
                                size: Theme.iconMd
                                iconColor: Theme.primary
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                text: root.searchQuery
                                onTextChanged: {
                                    root.searchQuery = text;
                                    root.selectedIndex = 0;
                                }

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    visible: !searchInput.text
                                    text: "Search clipboard history..."
                                    color: Theme.onSurfaceVariant
                                    font: searchInput.font
                                    elide: Text.ElideRight
                                }

                                Keys.onEscapePressed: event => {
                                    event.accepted = true;
                                    ShellState.closePanel();
                                }
                                Keys.onDownPressed: event => {
                                    event.accepted = true;
                                    if (root.filteredItems.length > 0) {
                                        root.selectedIndex = (root.selectedIndex + 1) % root.filteredItems.length;
                                        clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onUpPressed: event => {
                                    event.accepted = true;
                                    if (root.filteredItems.length > 0) {
                                        root.selectedIndex = (root.selectedIndex - 1 + root.filteredItems.length) % root.filteredItems.length;
                                        clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onReturnPressed: event => {
                                    event.accepted = true;
                                    if (root.currentItem) {
                                        ShellState.closePanel();
                                        ClipboardService.copyItem(root.currentItem, true);
                                    }
                                }
                                Keys.onDeletePressed: event => {
                                    event.accepted = true;
                                    if (root.currentItem) ClipboardService.deleteItem(root.currentItem);
                                }
                            }
                        }
                    }

                    Pill {
                        visible: ClipboardService.items.length > 0
                        icon: "delete_sweep"
                        label: "Clear"
                        fillColor: Theme.errorContainer
                        contentColor: Theme.onErrorContainer
                        stateLayerColor: Theme.onErrorContainer
                        onClicked: ClipboardService.wipeAll()
                    }
                }

                // Two-Pane Split: List (left) + Preview (right)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Theme.spaceMd

                    // Left History List
                    Rectangle {
                        Layout.preferredWidth: root.hasPreview ? Theme.clipboardListWidth : -1
                        Layout.fillWidth: !root.hasPreview
                        Layout.fillHeight: true
                        radius: Theme.radiusCard
                        color: Theme.surfaceContainerHigh
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder
                        clip: true

                        ListView {
                            id: clipList
                            anchors.fill: parent
                            anchors.margins: Theme.spaceXs
                            spacing: Theme.spaceXs
                            model: root.filteredItems
                            currentIndex: root.selectedIndex

                            delegate: Rectangle {
                                id: cRow
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === root.selectedIndex

                                width: clipList.width
                                height: Theme.listRowHeight + Theme.spaceSm
                                Behavior on color { ColorAnimation { duration: Theme.durationState } }
                                radius: isSel ? Theme.radiusArt : Theme.radiusChip
                                color: isSel ? Theme.primaryContainer : Theme.colorTransparent

                                StateLayer {
                                    radius: cRow.radius
                                    hovered: cMouse.containsMouse
                                    pressed: cMouse.pressed
                                    layerColor: cRow.isSel ? Theme.onPrimaryContainer : Theme.onSurface
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.spaceSm
                                    anchors.rightMargin: Theme.spaceXs
                                    spacing: Theme.spaceSm

                                    Icon {
                                        name: cRow.modelData.isImage ? "image" : "notes"
                                        filled: cRow.isSel
                                        size: Theme.iconSm
                                        iconColor: cRow.isSel ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        text: cRow.modelData.isImage ? "Image" : cRow.modelData.preview.replace(/\s+/g, " ").trim()
                                        color: cRow.isSel ? Theme.onPrimaryContainer : Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontLabel
                                        font.weight: cRow.isSel ? Theme.weightMedium : Theme.weightRegular
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: cMouse.containsMouse || delMouse.containsMouse || cRow.isSel
                                        width: Theme.widgetArrowSize
                                        height: Theme.widgetArrowSize
                                        radius: height / 2
                                        color: Theme.colorTransparent
                                        z: 2

                                        StateLayer {
                                            radius: parent.radius
                                            hovered: delMouse.containsMouse
                                            pressed: delMouse.pressed
                                            layerColor: Theme.error
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            size: Theme.iconSm
                                            iconColor: cRow.isSel ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                mouse.accepted = true;
                                                ClipboardService.deleteItem(cRow.modelData);
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.selectedIndex === cRow.index) {
                                            ShellState.closePanel();
                                            ClipboardService.copyItem(cRow.modelData, true);
                                        } else {
                                            root.selectedIndex = cRow.index;
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            visible: root.filteredItems.length === 0
                            anchors.centerIn: parent
                            width: parent.width - Theme.spaceXl * 2
                            spacing: Theme.spaceMd
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Theme.dp(60); height: width; radius: Theme.dp(22)
                                color: Theme.secondaryContainer
                                Icon { anchors.centerIn: parent; name: root.searchQuery ? "search_off" : "content_paste"; size: Theme.iconLg; iconColor: Theme.onSecondaryContainer }
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: ClipboardService.loading ? "Loading clipboard…" : root.searchQuery ? "No matches" : "Your clipboard is empty"
                                color: Theme.onSurface
                                font.family: Theme.fontUi; font.pixelSize: Theme.fontBody; font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: root.searchQuery ? "Try another search" : "Copy text or an image to see it here"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel
                            }
                        }

                    }

                    // Right Preview Card
                    Rectangle {
                        visible: root.hasPreview
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radiusCard
                        color: Theme.surfaceContainerHigh
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spaceLg
                            spacing: Theme.spaceMd

                            Flickable {
                                visible: root.currentItem && !root.currentItem.isImage
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: previewTextItem.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Text {
                                    id: previewTextItem
                                    width: parent.width
                                    textFormat: Text.PlainText
                                    text: ClipboardService.decodedPreview
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontLabel
                                    wrapMode: Text.WrapAnywhere
                                }
                            }

                            Item {
                                visible: root.currentItem && root.currentItem.isImage
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    source: (root.currentItem && root.currentItem.isImage)
                                            ? (root.currentItem.thumbSource + "?r=" + root.thumbRev)
                                            : ""
                                }
                            }

                            Item {
                                visible: !root.currentItem
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    text: "Select an item to preview"
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontLabel
                                }
                            }

                            RowLayout {
                                visible: root.currentItem !== null
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Text {
                                    Layout.fillWidth: true
                                    text: root.currentItem
                                          ? (root.currentItem.isImage
                                             ? "Image entry"
                                             : (ClipboardService.decodedPreview.length + " chars"))
                                          : ""
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.features: ({ "tnum": 1 })
                                }

                                Pill {
                                    icon: "content_copy"
                                    label: "Copy"
                                    fillColor: Theme.glassSurfaceContainerHighest
                                    contentColor: Theme.onSurface
                                    onClicked: {
                                        if (root.currentItem) {
                                            ClipboardService.copyItem(root.currentItem, false);
                                            ShellState.closePanel();
                                        }
                                    }
                                }

                                Pill {
                                    icon: "content_paste_go"
                                    iconFilled: true
                                    label: "Paste"
                                    fillColor: Theme.primary
                                    contentColor: Theme.onPrimary
                                    stateLayerColor: Theme.onPrimary
                                    onClicked: {
                                        if (root.currentItem) {
                                            ShellState.closePanel();
                                            ClipboardService.copyItem(root.currentItem, true);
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
}
