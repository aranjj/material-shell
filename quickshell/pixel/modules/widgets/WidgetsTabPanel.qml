pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../primitives"
import "../../services"

PanelWindow {
    id: root

    readonly property bool tabModuleActive: ConfigService.widgetsEnabled && ConfigService.widgetsTabEnabled
    readonly property bool isOpen: tabModuleActive && ShellState.activePanel === "liveWidgets"
    property bool panelShown: false
    property bool animOpen: false
    property bool editMode: false

    IpcHandler {
        target: "widgets"
        function toggle(): void { ShellState.toggleLiveWidgets(); }
        function gallery(): void { ShellState.toggleWidgetGallery(); }
        function edit(): void { ShellState.toggleDesktopEdit(); }
        function next(): void { ShellState.widgetNext(); }
        function prev(): void { ShellState.widgetPrev(); }
    }

    IpcHandler {
        target: "livewidgets"
        function toggle(): void { ShellState.toggleLiveWidgets(); }
        function open(): void { ShellState.openLiveWidgets(); }
        function close(): void { ShellState.closePanel(); }
    }

    onTabModuleActiveChanged: {
        if (!tabModuleActive) {
            panelShown = false;
            animOpen = false;
            editMode = false;
            if (ShellState.activePanel === "liveWidgets") ShellState.closePanel();
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            editMode = false;
            panelShown = true;
            animOpen = true;
        } else {
            editMode = false;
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

    readonly property bool fullscreenCovered: {
        if (!screen) return false;
        const wss = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wss.length; i++) {
            const ws = wss[i];
            if (ws && ws.active && ws.monitor && ws.monitor.name === screen.name) {
                return Boolean(ws.hasFullscreen);
            }
        }
        return false;
    }

    visible: tabModuleActive && panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-live-widgets"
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

    // Layout changes update existing delegates so their geometry can animate.
    readonly property string widgetIds: JSON.stringify(WidgetsService.tabInstances.map(widget => widget.id))
    readonly property int baseCellWidth: Theme.widgetCellWidth
    readonly property int columns: Theme.widgetTabColumns
    readonly property int panelW: Math.min(width - Theme.barOuterMargin * 2,
        columns * baseCellWidth + (columns - 1) * Theme.widgetCellGap + Theme.spaceLg * 2 + Theme.spaceMd)
    readonly property int gridInnerW: Math.max(1, panelW - Theme.spaceLg * 2 - Theme.spaceMd)
    readonly property var computedLayout: tabModuleActive ? WidgetsService.tabLayout(gridInnerW, columns)
        : ({ items: [], cellW: baseCellWidth, cellH: Theme.widgetCellHeight, contentHeight: 0 })
    readonly property int screenH: height > 0 ? height : 1080
    readonly property int maxPanelH: Math.min(Math.floor(screenH * Theme.widgetTabMaxHeightRatio), Math.max(Theme.widgetCellHeight * 2, screenH - Theme.widgetTabTopSafeMargin - Theme.assistantBottomMargin))
    readonly property int desiredGridH: computedLayout.items.length > 0 ? Math.max(Theme.widgetCellHeight, computedLayout.contentHeight) : Theme.widgetCellHeight
    readonly property int desiredPanelH: Math.min(maxPanelH, headerRow.implicitHeight + Theme.spaceLg + Theme.spaceMd + desiredGridH + Theme.spaceLg)

    Item {
        id: scaleBox
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.bottomMargin: Theme.assistantBottomMargin
        anchors.leftMargin: Theme.barOuterMargin
        width: root.panelW
        height: root.desiredPanelH
        transformOrigin: Item.BottomLeft
        scale: root.animOpen ? 1.0 : 0.96
        transform: Translate {
            y: root.animOpen ? 0 : Theme.spaceLg
            Behavior on y { NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter } }
        }

        Behavior on width {
            NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
        }
        Behavior on height {
            NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            clip: true
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
            }

            FocusScope {
                anchors.fill: parent
                focus: root.isOpen
                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    if (root.editMode) root.editMode = false;
                    else ShellState.closePanel();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: Theme.spaceLg
                anchors.leftMargin: Theme.spaceLg
                anchors.rightMargin: Theme.spaceLg
                anchors.bottomMargin: Theme.spaceLg
                spacing: Theme.spaceMd

                RowLayout {
                    id: headerRow
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.dp(2)
                        Text {
                            Layout.fillWidth: true
                            text: root.editMode ? "Arrange widgets" : "Your widgets"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontTitle
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.editMode ? "Drag handles to resize" : root.computedLayout.items.length + " pinned · At a glance"
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    Pill {
                        icon: "add"
                        label: "Add"
                        fillColor: Theme.primaryContainer
                        contentColor: Theme.onPrimaryContainer
                        stateLayerColor: Theme.onPrimaryContainer
                        onClicked: ShellState.openWidgetGallery(root.screen ? root.screen.name : "")
                    }

                    Pill {
                        icon: root.editMode ? "check" : "tune"
                        iconFilled: root.editMode
                        label: root.editMode ? "Done" : "Edit"
                        fillColor: root.editMode ? Theme.primary : Theme.surfaceContainerHighest
                        contentColor: root.editMode ? Theme.onPrimary : Theme.onSurface
                        stateLayerColor: root.editMode ? Theme.onPrimary : Theme.onSurface
                        onClicked: root.editMode = !root.editMode
                    }

                    Rectangle {
                        Layout.preferredWidth: Theme.smallBtnSize
                        Layout.preferredHeight: Theme.smallBtnSize
                        radius: Theme.smallBtnSize / 2
                        color: Theme.surfaceContainerHighest

                        StateLayer {
                            radius: parent.radius
                            layerColor: Theme.onSurface
                            hovered: collapseMouse.containsMouse
                            pressed: collapseMouse.pressed
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "expand_more"
                            size: Theme.iconMd
                            iconColor: Theme.onSurface
                        }

                        MouseArea {
                            id: collapseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.closePanel()
                        }
                    }
                }

                // Keep a full card's content reachable when the grid exceeds the panel.
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        id: gridFlick
                        anchors.fill: parent
                        anchors.rightMargin: Theme.spaceMd
                        clip: true
                        contentWidth: width
                        contentHeight: gridCanvas.height
                        boundsBehavior: Flickable.StopAtBounds

                        // Empty state
                        ColumnLayout {
                            visible: root.computedLayout.items.length === 0
                            anchors.centerIn: parent
                            spacing: Theme.spaceSm

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "Make this space yours"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                            }
                        }

                        Item {
                            id: gridCanvas
                            width: gridFlick.width
                            height: Math.max(gridFlick.height, root.computedLayout.contentHeight + Theme.spaceSm)

                            Behavior on height {
                                NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                            }

                            Repeater {
                            model: root.tabModuleActive && root.panelShown ? JSON.parse(root.widgetIds) : []

                            delegate: Item {
                                id: tileSlot
                                required property string modelData
                                readonly property var layoutItem: root.computedLayout.items.find(item => item.instance.id === modelData)
                                required property int index

                                x: layoutItem ? layoutItem.x : 0
                                y: layoutItem ? layoutItem.y : 0
                                width: layoutItem ? layoutItem.width : 0
                                height: layoutItem ? layoutItem.height : 0

                                Behavior on width {
                                    NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                                }
                                Behavior on height {
                                    NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                                }

                                Behavior on x {
                                    NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                                }
                                Behavior on y {
                                    NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                                }

                                WidgetInstanceHost {
                                    anchors.fill: parent
                                    instanceData: tileSlot.layoutItem ? tileSlot.layoutItem.instance : ({})
                                    editMode: root.editMode
                                    fullscreenCovered: root.fullscreenCovered
                                    activeVisible: root.panelShown
                                }

                                // Right-click opens context menu
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.RightButton
                                    onClicked: mouse => {
                                        const pt = tileSlot.mapToItem(root.contentItem, mouse.x, mouse.y);
                                        ShellState.openWidgetMenu(
                                            tileSlot.layoutItem.instance.id,
                                            root.screen ? root.screen.name : "",
                                            pt.x,
                                            pt.y
                                        );
                                    }
                                }

                                // Edit-mode subtle dashed frame
                                Rectangle {
                                    visible: root.editMode
                                    anchors.fill: parent
                                    radius: Theme.radiusWindow
                                    color: Theme.colorTransparent
                                    border.width: Theme.widgetDashedWidth
                                    border.color: Theme.primary
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: Theme.spaceSm
                                    visible: root.editMode && sizes.length > 1
                                    readonly property var sizes: WidgetRegistry.sizesFor(WidgetRegistry.specFor(tileSlot.layoutItem?.instance.type), "tab")
                                    width: sizeLabel.implicitWidth + Theme.spaceLg
                                    height: Theme.smallBtnSize
                                    radius: height / 2
                                    color: grip.pressed ? Theme.primary : Theme.surfaceContainerHighest
                                    border.width: Theme.borderOutline
                                    border.color: Theme.primary

                                    Text {
                                        id: sizeLabel
                                        anchors.centerIn: parent
                                        text: WidgetRegistry.sizeName(grip.pressed ? grip.choice : (tileSlot.layoutItem?.instance.size ?? [])) + "  ↘"
                                        color: grip.pressed ? Theme.onPrimary : Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontLabel
                                    }

                                    MouseArea {
                                        id: grip
                                        anchors.fill: parent
                                        preventStealing: true
                                        cursorShape: Qt.SizeFDiagCursor
                                        property point startPoint
                                        property var choice: tileSlot.layoutItem?.instance.size ?? []
                                        readonly property bool valid: Boolean(tileSlot.layoutItem) && WidgetsService.canResizeInstance(tileSlot.layoutItem.instance.id, choice)
                                        onPressed: mouse => {
                                            choice = tileSlot.layoutItem.instance.size;
                                            startPoint = mapToItem(root.contentItem, mouse.x, mouse.y);
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return;
                                            const point = mapToItem(root.contentItem, mouse.x, mouse.y);
                                            const stepX = root.computedLayout.cellW + Theme.widgetCellGap;
                                            const stepY = root.computedLayout.cellH + Theme.widgetCellGap;
                                            const w = tileSlot.layoutItem.w + (point.x - startPoint.x) / stepX;
                                            const h = tileSlot.layoutItem.h + (point.y - startPoint.y) / stepY;
                                            let distance = Infinity;
                                            for (const size of parent.sizes) {
                                                const score = (w - size[0]) ** 2 + (h - size[1]) ** 2;
                                                if (score < distance) {
                                                    distance = score;
                                                    choice = size;
                                                }
                                            }
                                        }
                                        onCanceled: choice = tileSlot.layoutItem?.instance.size ?? []
                                        onReleased: {
                                            if (valid && (choice[0] !== tileSlot.layoutItem.w || choice[1] !== tileSlot.layoutItem.h))
                                                WidgetsService.resizeInstance(tileSlot.layoutItem.instance.id, choice);
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: grip.pressed
                                    z: 20
                                    width: grip.choice[0] * Theme.widgetCellWidth + (grip.choice[0] - 1) * Theme.widgetCellGap
                                    height: grip.choice[1] * Theme.widgetCellHeight + (grip.choice[1] - 1) * Theme.widgetCellGap
                                    radius: Theme.dp(28)
                                    color: grip.valid ? Theme.primaryContainer : Theme.errorContainer
                                    opacity: 0.85
                                    border.width: Theme.dp(2)
                                    border.color: grip.valid ? Theme.primary : Theme.error
                                    Text {
                                        anchors.centerIn: parent
                                        text: WidgetRegistry.sizeName(grip.choice) + (grip.valid ? "" : " · Blocked")
                                        color: grip.valid ? Theme.onPrimaryContainer : Theme.onErrorContainer
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontLabel
                                    }
                                }

                                // Tab edit overlay actions (up, down, more, remove)
                                Row {
                                    visible: root.editMode
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: Theme.spaceSm
                                    spacing: Theme.spaceXs

                                    EditPillBtn {
                                        icon: "arrow_upward"
                                        enabled: tileSlot.index > 0
                                        onClicked: WidgetsService.reorderTab(tileSlot.index, tileSlot.index - 1)
                                    }
                                    EditPillBtn {
                                        icon: "arrow_downward"
                                        enabled: tileSlot.index < (root.computedLayout.items.length - 1)
                                        onClicked: WidgetsService.reorderTab(tileSlot.index, tileSlot.index + 1)
                                    }
                                    EditPillBtn {
                                        icon: "more_vert"
                                        onClicked: {
                                            const pt = tileSlot.mapToItem(root.contentItem, tileSlot.width, Theme.spaceLg);
                                            ShellState.openWidgetMenu(
                                                tileSlot.layoutItem.instance.id,
                                                root.screen ? root.screen.name : "",
                                                pt.x,
                                                pt.y
                                            );
                                        }
                                    }
                                    EditPillBtn {
                                        icon: "close"
                                        destructive: true
                                        onClicked: WidgetsService.removeInstance(tileSlot.layoutItem.instance.id)
                                    }
                                }
                            }
                        }
                    }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Theme.dp(3)
                        radius: width / 2
                        color: Theme.colorTransparent
                        visible: gridFlick.contentHeight > gridFlick.height + Theme.dp(2)
                        opacity: gridFlick.moving ? 0.68 : 0.34
                        Behavior on opacity { NumberAnimation { duration: Theme.durationState } }

                        Rectangle {
                            width: parent.width
                            height: Math.max(Theme.dp(28), parent.height * gridFlick.height / gridFlick.contentHeight)
                            y: (parent.height - height) * gridFlick.contentY / Math.max(1, gridFlick.contentHeight - gridFlick.height)
                            radius: width / 2
                            color: Theme.onSurfaceVariant
                        }
                    }

                    // 24px top fade mask when scrolled down
                    Rectangle {
                        visible: gridFlick.contentY > Theme.spaceXs
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Theme.spaceXl
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.surfaceContainer }
                            GradientStop { position: 1.0; color: Theme.colorTransparent }
                        }
                    }

                    // 24px bottom fade mask when more content exists below
                    Rectangle {
                        visible: gridFlick.contentY + gridFlick.height + Theme.spaceXs < gridFlick.contentHeight
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Theme.spaceXl
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.colorTransparent }
                            GradientStop { position: 1.0; color: Theme.surfaceContainer }
                        }
                    }
                }
            }
        }
    }

    component EditPillBtn: Rectangle {
        id: ebtn
        property string icon: ""
        property bool destructive: false
        signal clicked()

        width: Theme.widgetEditBtnSize
        height: Theme.widgetEditBtnSize
        radius: Theme.widgetEditBtnSize / 2
        color: ebtn.destructive ? Theme.errorContainer : Theme.glassSurfaceContainerHigh
        border.width: Theme.borderOutline
        border.color: Theme.glassBorder
        opacity: enabled ? Theme.alphaFull : Theme.alphaDisabled

        StateLayer {
            radius: parent.radius
            layerColor: ebtn.destructive ? Theme.onErrorContainer : Theme.onSurface
            hovered: eMouse.containsMouse && ebtn.enabled
            pressed: eMouse.pressed && ebtn.enabled
        }

        Icon {
            anchors.centerIn: parent
            name: ebtn.icon
            size: Theme.iconSm
            iconColor: ebtn.destructive ? Theme.onErrorContainer : Theme.onSurface
        }

        MouseArea {
            id: eMouse
            anchors.fill: parent
            enabled: ebtn.enabled
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: ebtn.clicked()
        }
    }
}
