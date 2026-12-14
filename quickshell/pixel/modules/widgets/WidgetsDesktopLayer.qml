pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Widgets
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../primitives"
import "../../services"

Scope {
    id: root

    readonly property bool desktopEnabled: ConfigService.widgetsEnabled && ConfigService.widgetsDesktopEnabled

    onDesktopEnabledChanged: {
        if (!desktopEnabled && ShellState.desktopWidgetEditMode) {
            ShellState.setDesktopEdit(false);
        }
    }

    Variants {
        model: root.desktopEnabled || ConfigService.parallax ? Quickshell.screens : []

        PanelWindow {
            id: desktopWin
            required property var modelData

            readonly property string screenName: modelData ? modelData.name : ""
            readonly property var area: WidgetsService.desktopWorkArea(modelData)
            readonly property var screenInstances: root.desktopEnabled ? WidgetsService.desktopInstancesFor(screenName) : []
            // Keep delegates alive when a saved widget changes size or position.
            readonly property string widgetIds: JSON.stringify(screenInstances.map(widget => widget.id))
            readonly property bool editMode: ShellState.desktopWidgetEditMode
            readonly property bool fullscreenCovered: {
                const wss = Hyprland.workspaces ? Hyprland.workspaces.values : [];
                for (let i = 0; i < wss.length; i++) {
                    const ws = wss[i];
                    if (ws && ws.active && ws.monitor && ws.monitor.name === screenName) {
                        return Boolean(ws.hasFullscreen);
                    }
                }
                return false;
            }

            property int maskRevision: 0

            // Active drag state (Phase 6 ghost & collision rejection)
            property string draggingId: ""
            property var multiDragIds: []
            property real multiDragDx: 0
            property real multiDragDy: 0
            property var selectedIds: []

            function moveSelection(dx, dy) {
                const items = WidgetsService.desktopInstancesFor(screenName).filter(i => i && i.type === "desktopentry");
                if (items.length === 0) return;
                if (selectedIds.length === 0) {
                    selectedIds = [items[0].id];
                    return;
                }
                const cur = items.find(i => i.id === selectedIds[0]) || items[0];
                const cx = cur.cell ? (cur.cell[0] || 0) : 0;
                const cy = cur.cell ? (cur.cell[1] || 0) : 0;
                let best = null;
                let bestScore = 1e9;
                for (let i = 0; i < items.length; i++) {
                    const it = items[i];
                    if (it.id === cur.id) continue;
                    const ix = it.cell ? (it.cell[0] || 0) : 0;
                    const iy = it.cell ? (it.cell[1] || 0) : 0;
                    const ddx = ix - cx;
                    const ddy = iy - cy;
                    if (dx > 0 && ddx <= 0) continue;
                    if (dx < 0 && ddx >= 0) continue;
                    if (dy > 0 && ddy <= 0) continue;
                    if (dy < 0 && ddy >= 0) continue;
                    const primary = dx !== 0 ? Math.abs(ddx) : Math.abs(ddy);
                    const secondary = dx !== 0 ? Math.abs(ddy) : Math.abs(ddx);
                    const score = primary * 10 + secondary;
                    if (score < bestScore) { bestScore = score; best = it; }
                }
                if (best) selectedIds = [best.id];
            }
            property bool marqueeActive: false
            property real marqueeStartX: 0
            property real marqueeStartY: 0
            property real marqueeCurX: 0
            property real marqueeCurY: 0
            readonly property real marqueeX: Math.min(marqueeStartX, marqueeCurX)
            readonly property real marqueeY: Math.min(marqueeStartY, marqueeCurY)
            readonly property real marqueeW: Math.abs(marqueeCurX - marqueeStartX)
            readonly property real marqueeH: Math.abs(marqueeCurY - marqueeStartY)
            property int ghostCol: 0
            property int ghostRow: 0
            property int ghostW: 2
            property int ghostH: 1
            property bool ghostValid: true

            function slotMaskItem(idx) {
                const _rev = maskRevision;
                if (editMode) return idx === 0 ? editBackdrop : emptyHitbox;
                const slots = [];
                const ch = widgetContainer.children;
                for (let i = 0; i < ch.length; i++) {
                    if (ch[i] && ch[i].objectName === "desktopWidgetSlot") {
                        slots.push(ch[i]);
                    }
                }
                return (idx < slots.length) ? slots[idx] : emptyHitbox;
            }

            screen: modelData
            visible: root.desktopEnabled || ConfigService.parallax
            color: Theme.colorTransparent
            WlrLayershell.namespace: "pixel-widgets-desktop"
            WlrLayershell.layer: WlrLayer.Background
            // Idle desktop content must not retain keyboard focus when an app opens.
            WlrLayershell.keyboardFocus: editMode ? WlrKeyboardFocus.Exclusive
                                                 : (selectedIds.length > 0 ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // The background layer never blocks regular windows. A full desktop
            // region also avoids the old 24-item input-mask limit for shortcuts.
            mask: Region { item: !root.desktopEnabled ? emptyHitbox : desktopWin.editMode ? editBackdrop : widgetContainer }

            Image {
                id: movingWallpaper
                readonly property var monitor: Hyprland.monitorFor(desktopWin.modelData)
                readonly property int workspace: monitor?.activeWorkspace?.id || 1
                readonly property real travel: desktopWin.width * 0.016
                width: desktopWin.width + travel * 2
                height: desktopWin.height
                anchors.verticalCenter: parent.verticalCenter
                x: -travel * (1 + Math.tanh((workspace - 3) / 3))
                Behavior on x { NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                source: ConfigService.parallax && WallpaperService.currentWallpaper ? "file://" + WallpaperService.currentWallpaper : ""
                sourceSize.width: Math.ceil(width * (desktopWin.modelData.scale || 1))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }

            // One reduced wallpaper texture per monitor. Cards sample only their
            // own region, following both drag animations and workspace travel.
            Image {
                id: frostSource
                readonly property real ratio: 0.25
                width: (ConfigService.parallax ? movingWallpaper.width : desktopWin.width) * ratio
                height: desktopWin.height * ratio
                source: root.desktopEnabled && Theme.glassIntensity > 0 && WallpaperService.currentWallpaper
                    ? "file://" + WallpaperService.currentWallpaper : ""
                sourceSize.width: Math.ceil(width)
                sourceSize.height: Math.ceil(height)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
                clip: true
                layer.enabled: status === Image.Ready
            }
            MultiEffect {
                id: frost
                anchors.fill: frostSource
                visible: false
                source: frostSource
                autoPaddingEnabled: false
                blurEnabled: frostSource.status === Image.Ready
                blurMax: 16
                blur: Theme.glassIntensity * 0.8
                layer.enabled: blurEnabled
            }

            Item {
                id: emptyHitbox
                width: 0
                height: 0
            }

            MouseArea {
                id: editBackdrop
                anchors.fill: parent
                enabled: desktopWin.editMode
                onClicked: ShellState.setDesktopEdit(false)
            }

            FocusScope {
                id: desktopFocus
                anchors.fill: parent
                focus: true
                Keys.onLeftPressed: event => { if (!desktopWin.editMode && desktopWin.selectedIds.length > 0) { event.accepted = true; desktopWin.moveSelection(-1, 0); } }
                Keys.onRightPressed: event => { if (!desktopWin.editMode && desktopWin.selectedIds.length > 0) { event.accepted = true; desktopWin.moveSelection(1, 0); } }
                Keys.onUpPressed: event => { if (!desktopWin.editMode && desktopWin.selectedIds.length > 0) { event.accepted = true; desktopWin.moveSelection(0, -1); } }
                Keys.onDownPressed: event => { if (!desktopWin.editMode && desktopWin.selectedIds.length > 0) { event.accepted = true; desktopWin.moveSelection(0, 1); } }
                Keys.onReturnPressed: event => {
                    if (!desktopWin.editMode && desktopWin.selectedIds.length > 0) {
                        event.accepted = true;
                        const inst = WidgetsService.findInstance(desktopWin.selectedIds[0]);
                        if (inst && inst.type === "desktopentry" && inst.config && inst.config.path) {
                            desktopWin.selectedIds = [];
                            DesktopItemsService.open(inst.config.path);
                        }
                    }
                }
                Keys.onEnterPressed: event => Keys.onReturnPressed(event)
                Keys.onEscapePressed: event => {
                    if (desktopWin.editMode) {
                        event.accepted = true;
                        ShellState.setDesktopEdit(false);
                    } else if (desktopWin.selectedIds.length > 0) {
                        event.accepted = true;
                        desktopWin.selectedIds = [];
                    }
                }
            }

            // Cell grid outlines visible only while editing
            Item {
                id: gridOverlay
                visible: desktopWin.editMode
                x: desktopWin.area.originX
                y: desktopWin.area.originY
                width: desktopWin.area.cols * desktopWin.area.cellWidth + Math.max(0, desktopWin.area.cols - 1) * desktopWin.area.gap
                height: desktopWin.area.rows * desktopWin.area.cellHeight + Math.max(0, desktopWin.area.rows - 1) * desktopWin.area.gap

                Repeater {
                    model: desktopWin.editMode ? (desktopWin.area.cols * desktopWin.area.rows) : 0

                    delegate: Rectangle {
                        required property int index
                        readonly property int col: index % desktopWin.area.cols
                        readonly property int row: Math.floor(index / desktopWin.area.cols)
                        x: col * (desktopWin.area.cellWidth + desktopWin.area.gap)
                        y: row * (desktopWin.area.cellHeight + desktopWin.area.gap)
                        width: desktopWin.area.cellWidth
                        height: desktopWin.area.cellHeight
                        radius: Theme.radiusWindow
                        color: Theme.colorTransparent
                        border.width: Theme.borderOutline
                        border.color: Qt.rgba(Theme.outlineVariant.r, Theme.outlineVariant.g, Theme.outlineVariant.b, Theme.alphaDivider)
                    }
                }
            }

            // Desktop widgets surface
            Item {
                id: widgetContainer
                visible: root.desktopEnabled
                x: desktopWin.area.originX
                y: desktopWin.area.originY
                width: desktopWin.area.cols * desktopWin.area.cellWidth + Math.max(0, desktopWin.area.cols - 1) * desktopWin.area.gap
                height: desktopWin.area.rows * desktopWin.area.cellHeight + Math.max(0, desktopWin.area.rows - 1) * desktopWin.area.gap

                MouseArea {
                    anchors.fill: parent
                    enabled: !desktopWin.editMode
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: mouse => {
                        if (mouse.button !== Qt.LeftButton) return;
                        desktopWin.selectedIds = [];
                        desktopWin.marqueeStartX = mouse.x;
                        desktopWin.marqueeStartY = mouse.y;
                        desktopWin.marqueeCurX = mouse.x;
                        desktopWin.marqueeCurY = mouse.y;
                        desktopWin.marqueeActive = true;
                    }
                    onPositionChanged: mouse => {
                        if (!desktopWin.marqueeActive) return;
                        desktopWin.marqueeCurX = mouse.x;
                        desktopWin.marqueeCurY = mouse.y;
                        const mx = desktopWin.marqueeX;
                        const my = desktopWin.marqueeY;
                        const mw = desktopWin.marqueeW;
                        const mh = desktopWin.marqueeH;
                        const list = WidgetsService.desktopInstancesFor(desktopWin.screenName);
                        const stepX = desktopWin.area.cellWidth + desktopWin.area.gap;
                        const stepY = desktopWin.area.cellHeight + desktopWin.area.gap;
                        const hits = [];
                        for (let i = 0; i < list.length; i++) {
                            const inst = list[i];
                            if (!inst || inst.type !== "desktopentry") continue;
                            const c = inst.cell ? (inst.cell[0] || 0) : 0;
                            const r = inst.cell ? (inst.cell[1] || 0) : 0;
                            const w = inst.size ? (inst.size[0] || 1) : 1;
                            const h = inst.size ? (inst.size[1] || 1) : 1;
                            const ix = c * stepX;
                            const iy = r * stepY;
                            const iw = w * desktopWin.area.cellWidth + Math.max(0, w - 1) * desktopWin.area.gap;
                            const ih = h * desktopWin.area.cellHeight + Math.max(0, h - 1) * desktopWin.area.gap;
                            if (mx < ix + iw && mx + mw > ix && my < iy + ih && my + mh > iy) {
                                hits.push(inst.id);
                            }
                        }
                        desktopWin.selectedIds = hits;
                    }
                    onReleased: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const pt = widgetContainer.mapToItem(desktopWin.contentItem, mouse.x, mouse.y);
                            ShellState.openWidgetMenu("__desktop__", desktopWin.screenName, pt.x, pt.y);
                            return;
                        }
                        desktopWin.marqueeActive = false;
                    }
                    onCanceled: desktopWin.marqueeActive = false
                }

                Rectangle {
                    id: marqueeBox
                    visible: desktopWin.marqueeActive && (desktopWin.marqueeW > 3 || desktopWin.marqueeH > 3)
                    z: 30
                    x: desktopWin.marqueeX
                    y: desktopWin.marqueeY
                    width: desktopWin.marqueeW
                    height: desktopWin.marqueeH
                    radius: Theme.dp(8)
                    color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.16)
                    border.width: Theme.borderOutline
                    border.color: Theme.primary
                }

                // Snap-to-cell drag ghost preview (blue valid / red on collision)
                Rectangle {
                    id: dropGhost
                    visible: desktopWin.draggingId !== ""
                    z: 2
                    x: desktopWin.ghostCol * (desktopWin.area.cellWidth + desktopWin.area.gap)
                    y: desktopWin.ghostRow * (desktopWin.area.cellHeight + desktopWin.area.gap)
                    width: desktopWin.ghostW * desktopWin.area.cellWidth + Math.max(0, desktopWin.ghostW - 1) * desktopWin.area.gap
                    height: desktopWin.ghostH * desktopWin.area.cellHeight + Math.max(0, desktopWin.ghostH - 1) * desktopWin.area.gap
                    radius: Theme.radiusWindow
                    color: desktopWin.ghostValid
                           ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, Theme.alphaFocus)
                           : Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, Theme.alphaFocus * 2)
                    border.width: Theme.widgetDashedWidth
                    border.color: desktopWin.ghostValid ? Theme.primary : Theme.error

                    Behavior on x {
                        NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                    }
                    Behavior on y {
                        NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                    }
                }

                Repeater {
                    id: widgetRepeater
                    model: JSON.parse(desktopWin.widgetIds)

                    onItemAdded: desktopWin.maskRevision += 1
                    onItemRemoved: desktopWin.maskRevision += 1

                    delegate: Item {
                        id: desktopSlot
                        objectName: "desktopWidgetSlot"
                        required property string modelData
                        readonly property var instance: desktopWin.screenInstances.find(widget => widget.id === modelData) || ({})

                        readonly property int col: instance.cell ? (instance.cell[0] || 0) : 0
                        readonly property int row: instance.cell ? (instance.cell[1] || 0) : 0
                        readonly property int spanW: instance.size ? (instance.size[0] || 2) : 2
                        readonly property int spanH: instance.size ? (instance.size[1] || 1) : 1
                        readonly property var spec: WidgetRegistry.specFor(instance.type)
                        readonly property bool isSelected: ShellState.desktopSelectedWidgetId === instance.id
                        readonly property bool isDragging: desktopWin.draggingId === instance.id || (desktopWin.draggingId !== "" && desktopWin.multiDragIds.indexOf(instance.id) >= 0)

                        property real dragOffsetX: 0
                        property real dragOffsetY: 0
                        readonly property real effectiveDx: (desktopWin.draggingId !== "" && desktopWin.multiDragIds.indexOf(instance.id) >= 0) ? desktopWin.multiDragDx : dragOffsetX
                        readonly property real effectiveDy: (desktopWin.draggingId !== "" && desktopWin.multiDragIds.indexOf(instance.id) >= 0) ? desktopWin.multiDragDy : dragOffsetY

                        readonly property real restX: col * (desktopWin.area.cellWidth + desktopWin.area.gap)
                        readonly property real restY: row * (desktopWin.area.cellHeight + desktopWin.area.gap)

                        x: isDragging ? (restX + effectiveDx) : restX
                        y: isDragging ? (restY + effectiveDy) : restY
                        z: isDragging ? 10 : (isSelected ? 5 : 1)
                        readonly property int previewW: resizeGrip.previewActive ? resizeGrip.choice[0] : spanW
                        readonly property int previewH: resizeGrip.previewActive ? resizeGrip.choice[1] : spanH
                        width: spanW * desktopWin.area.cellWidth + Math.max(0, spanW - 1) * desktopWin.area.gap
                        height: spanH * desktopWin.area.cellHeight + Math.max(0, spanH - 1) * desktopWin.area.gap

                        Behavior on width {
                            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                        }
                        Behavior on height {
                            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                        }

                        Behavior on x {
                            enabled: !desktopSlot.isDragging
                            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                        }
                        Behavior on y {
                            enabled: !desktopSlot.isDragging
                            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                        }

                        Rectangle {
                            opacity: !desktopWin.editMode && desktopWin.selectedIds.indexOf(desktopSlot.instance.id) >= 0 ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
                            anchors.fill: parent
                            radius: Theme.radiusWindow
                            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.18)
                            border.width: Theme.borderOutline
                            border.color: Theme.primary
                        }

                        Loader {
                            anchors.fill: parent
                            active: frost.blurEnabled && !desktopWin.fullscreenCovered
                                && desktopSlot.instance.type !== "desktopentry" && desktopSlot.instance.config?.background !== false
                            sourceComponent: ClippingRectangle {
                                radius: desktopSlot.instance.type === "media" ? Theme.radiusWindow
                                    : Math.min(Theme.dp(28), Math.min(width, height) * 0.28)
                                color: Theme.colorTransparent
                                ShaderEffectSource {
                                    anchors.fill: parent
                                    sourceItem: frost
                                    smooth: true
                                    sourceRect: Qt.rect(
                                        (widgetContainer.x + desktopSlot.x - (ConfigService.parallax ? movingWallpaper.x : 0)) * frostSource.ratio,
                                        (widgetContainer.y + desktopSlot.y) * frostSource.ratio,
                                        width * frostSource.ratio, height * frostSource.ratio)
                                }
                            }
                        }

                        // Right-click context menu (below WidgetInstanceHost so child hover cursors stay crisp)
                        MouseArea {
                            anchors.fill: parent
                            enabled: !desktopWin.editMode
                            acceptedButtons: Qt.RightButton
                            onClicked: mouse => {
                                const pt = desktopSlot.mapToItem(desktopWin.contentItem, mouse.x, mouse.y);
                                ShellState.openWidgetMenu(desktopSlot.instance.id, desktopWin.screenName, pt.x, pt.y);
                            }
                        }

                        WidgetInstanceHost {
                            anchors.fill: parent
                            instanceData: desktopSlot.instance
                            editMode: desktopWin.editMode
                            fullscreenCovered: desktopWin.fullscreenCovered
                            activeVisible: desktopWin.visible && !desktopWin.fullscreenCovered
                        }

                        Rectangle {
                            visible: resizeGrip.previewActive
                            z: 20
                            width: desktopSlot.previewW * desktopWin.area.cellWidth + (desktopSlot.previewW - 1) * desktopWin.area.gap
                            height: desktopSlot.previewH * desktopWin.area.cellHeight + (desktopSlot.previewH - 1) * desktopWin.area.gap
                            radius: Theme.dp(28)
                            color: resizeGrip.valid ? Theme.primaryContainer : Theme.errorContainer
                            opacity: 0.85
                            border.width: Theme.dp(2)
                            border.color: resizeGrip.valid ? Theme.primary : Theme.error
                            Text {
                                anchors.centerIn: parent
                                text: WidgetRegistry.sizeName(resizeGrip.choice) + (resizeGrip.valid ? "" : " · Blocked")
                                color: resizeGrip.valid ? Theme.onPrimaryContainer : Theme.onErrorContainer
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                            }
                        }

                        // Dashed rounded outline drawn on Canvas during editMode
                        Canvas {
                            id: dashedOutline
                            visible: desktopWin.editMode
                            anchors.fill: parent

                            readonly property color strokeCol: desktopSlot.isSelected ? Theme.primary : Theme.outlineVariant
                            onStrokeColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const lw = Theme.widgetDashedWidth;
                                const half = lw / 2;
                                const r = Math.min(Theme.radiusWindow, Math.min(width, height) / 2);
                                ctx.save();
                                ctx.strokeStyle = strokeCol.toString();
                                ctx.lineWidth = lw;
                                ctx.setLineDash([Theme.spaceSm, Theme.spaceXs]);
                                ctx.beginPath();
                                ctx.roundedRect(half, half, Math.max(1, width - lw), Math.max(1, height - lw), r, r);
                                ctx.stroke();
                                ctx.restore();
                            }
                        }

                        // Edit-mode drag & select surface (also enabled for desktopentry outside editMode)
                        MouseArea {
                            id: dragArea
                            readonly property bool isDesktopEntry: Boolean(desktopSlot.instance && desktopSlot.instance.type === "desktopentry")
                            anchors.fill: parent
                            visible: desktopWin.editMode || isDesktopEntry
                            enabled: desktopWin.editMode || isDesktopEntry
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: (pressed && didDrag) ? Qt.ClosedHandCursor : (desktopWin.editMode ? Qt.OpenHandCursor : Qt.PointingHandCursor)

                            property real pressGlobalX: 0
                            property real pressGlobalY: 0
                            property bool didDrag: false

                            onPressed: mouse => {
                                if (mouse.button === Qt.RightButton) return;
                                ShellState.desktopSelectedWidgetId = desktopSlot.instance.id;
                                const pt = desktopSlot.mapToItem(widgetContainer, mouse.x, mouse.y);
                                pressGlobalX = pt.x;
                                pressGlobalY = pt.y;
                                didDrag = false;
                                desktopSlot.dragOffsetX = 0;
                                desktopSlot.dragOffsetY = 0;
                            }

                            onPositionChanged: mouse => {
                                if (!(pressedButtons & Qt.LeftButton)) return;
                                const pt = desktopSlot.mapToItem(widgetContainer, mouse.x, mouse.y);
                                const dx = pt.x - pressGlobalX;
                                const dy = pt.y - pressGlobalY;
                                if (!didDrag && Math.abs(dx) + Math.abs(dy) >= Theme.spaceXs) {
                                    didDrag = true;
                                    desktopWin.draggingId = desktopSlot.instance.id;
                                    if (!desktopWin.editMode && isDesktopEntry && desktopWin.selectedIds.indexOf(desktopSlot.instance.id) >= 0 && desktopWin.selectedIds.length > 1) {
                                        desktopWin.multiDragIds = desktopWin.selectedIds.slice();
                                    } else {
                                        desktopWin.multiDragIds = [];
                                        if (!desktopWin.editMode) desktopWin.selectedIds = [];
                                    }
                                    desktopWin.ghostW = desktopSlot.spanW;
                                    desktopWin.ghostH = desktopSlot.spanH;
                                }
                                if (didDrag) {
                                    desktopSlot.dragOffsetX = dx;
                                    desktopSlot.dragOffsetY = dy;
                                    desktopWin.multiDragDx = dx;
                                    desktopWin.multiDragDy = dy;
                                    const step = desktopWin.area.cellWidth + desktopWin.area.gap;
                                    const maxC = Math.max(0, desktopWin.area.cols - desktopSlot.spanW);
                                    const maxR = Math.max(0, desktopWin.area.rows - desktopSlot.spanH);
                                    const rawCol = Math.round((desktopSlot.restX + dx) / step);
                                    const rawRow = Math.round((desktopSlot.restY + dy) / (desktopWin.area.cellHeight + desktopWin.area.gap));
                                    const snapC = Math.max(0, Math.min(maxC, rawCol));
                                    const snapR = Math.max(0, Math.min(maxR, rawRow));
                                    desktopWin.ghostCol = snapC;
                                    desktopWin.ghostRow = snapR;
                                    if (desktopWin.multiDragIds.length > 1) {
                                        const dCol = snapC - desktopSlot.col;
                                        const dRow = snapR - desktopSlot.row;
                                        let allFree = true;
                                        for (let i = 0; i < desktopWin.multiDragIds.length; i++) {
                                            const inst = WidgetsService.findInstance(desktopWin.multiDragIds[i]);
                                            if (!inst) { allFree = false; break; }
                                            const ic = (inst.cell ? (inst.cell[0] || 0) : 0) + dCol;
                                            const ir = (inst.cell ? (inst.cell[1] || 0) : 0) + dRow;
                                            const iw = inst.size ? (inst.size[0] || 1) : 1;
                                            const ih = inst.size ? (inst.size[1] || 1) : 1;
                                            if (ic < 0 || ir < 0 || ic + iw > desktopWin.area.cols || ir + ih > desktopWin.area.rows) {
                                                allFree = false; break;
                                            }
                                            const list = WidgetsService.desktopInstancesFor(desktopWin.screenName);
                                            for (let j = 0; j < list.length; j++) {
                                                const o = list[j];
                                                if (desktopWin.multiDragIds.indexOf(o.id) >= 0) continue;
                                                const oc = o.cell ? (o.cell[0] || 0) : 0;
                                                const orow = o.cell ? (o.cell[1] || 0) : 0;
                                                const ow = o.size ? (o.size[0] || 1) : 1;
                                                const oh = o.size ? (o.size[1] || 1) : 1;
                                                if (ic < oc + ow && ic + iw > oc && ir < orow + oh && ir + ih > orow) {
                                                    allFree = false; break;
                                                }
                                            }
                                            if (!allFree) break;
                                        }
                                        desktopWin.ghostValid = allFree;
                                    } else {
                                        desktopWin.ghostValid = WidgetsService.isAreaFree(
                                            desktopWin.screenName,
                                            snapC,
                                            snapR,
                                            desktopSlot.spanW,
                                            desktopSlot.spanH,
                                            desktopSlot.instance.id,
                                            desktopWin.area.cols,
                                            desktopWin.area.rows
                                        );
                                    }
                                }
                            }

                            onDoubleClicked: mouse => {
                                if (mouse.button === Qt.LeftButton && !desktopWin.editMode && isDesktopEntry) {
                                    desktopWin.selectedIds = [];
                                    DesktopItemsService.open(desktopSlot.instance.config.path);
                                }
                            }

                            onReleased: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    const pt = desktopSlot.mapToItem(desktopWin.contentItem, mouse.x, mouse.y);
                                    ShellState.openWidgetMenu(desktopSlot.instance.id, desktopWin.screenName, pt.x, pt.y);
                                    return;
                                }
                                if (didDrag) {
                                    if (desktopWin.ghostValid) {
                                        if (desktopWin.multiDragIds.length > 1) {
                                            const dCol = desktopWin.ghostCol - desktopSlot.col;
                                            const dRow = desktopWin.ghostRow - desktopSlot.row;
                                            const moves = [];
                                            for (let i = 0; i < desktopWin.multiDragIds.length; i++) {
                                                const inst = WidgetsService.findInstance(desktopWin.multiDragIds[i]);
                                                if (!inst) continue;
                                                moves.push({
                                                    id: inst.id,
                                                    col: (inst.cell ? (inst.cell[0] || 0) : 0) + dCol,
                                                    row: (inst.cell ? (inst.cell[1] || 0) : 0) + dRow
                                                });
                                            }
                                            WidgetsService.moveDesktopCells(moves, desktopWin.screenName);
                                        } else {
                                            WidgetsService.moveDesktopCell(
                                                desktopSlot.instance.id,
                                                desktopWin.screenName,
                                                desktopWin.ghostCol,
                                                desktopWin.ghostRow
                                            );
                                        }
                                    }
                                    desktopWin.draggingId = "";
                                    desktopWin.multiDragIds = [];
                                    desktopWin.multiDragDx = 0;
                                    desktopWin.multiDragDy = 0;
                                    desktopSlot.dragOffsetX = 0;
                                    desktopSlot.dragOffsetY = 0;
                                    didDrag = false;
                                } else if (!desktopWin.editMode && isDesktopEntry && mouse.button === Qt.LeftButton) {
                                    desktopWin.selectedIds = [desktopSlot.instance.id];
                                    desktopFocus.forceActiveFocus();
                                }
                            }

                            onCanceled: {
                                desktopWin.draggingId = "";
                                desktopWin.multiDragIds = [];
                                desktopWin.multiDragDx = 0;
                                desktopWin.multiDragDy = 0;
                                desktopSlot.dragOffsetX = 0;
                                desktopSlot.dragOffsetY = 0;
                                didDrag = false;
                            }
                        }

                        // Handle pill (top-left) in editMode
                        Rectangle {
                            visible: desktopWin.editMode
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: Theme.spaceSm
                            width: Theme.widgetEditBtnSize
                            height: Theme.widgetEditBtnSize
                            radius: Theme.widgetEditBtnSize / 2
                            color: desktopSlot.isSelected ? Theme.primary : Theme.glassSurfaceContainerHigh
                            border.width: Theme.borderOutline
                            border.color: Theme.glassBorder

                            Icon {
                                anchors.centerIn: parent
                                name: "drag_indicator"
                                size: Theme.iconSm
                                iconColor: desktopSlot.isSelected ? Theme.onPrimary : Theme.onSurface
                            }
                        }

                        // Top-right action controls (more + X)
                        Row {
                            visible: desktopWin.editMode
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: Theme.spaceSm
                            spacing: Theme.spaceXs

                            Rectangle {
                                width: Theme.widgetEditBtnSize
                                height: Theme.widgetEditBtnSize
                                radius: Theme.widgetEditBtnSize / 2
                                color: Theme.glassSurfaceContainerHigh
                                border.width: Theme.borderOutline
                                border.color: Theme.glassBorder

                                StateLayer {
                                    radius: parent.radius
                                    layerColor: Theme.onSurface
                                    hovered: moreMouse.containsMouse
                                    pressed: moreMouse.pressed
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "more_vert"
                                    size: Theme.iconSm
                                    iconColor: Theme.onSurface
                                }

                                MouseArea {
                                    id: moreMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const pt = desktopSlot.mapToItem(desktopWin.contentItem, desktopSlot.width, Theme.spaceLg);
                                        ShellState.openWidgetMenu(desktopSlot.instance.id, desktopWin.screenName, pt.x, pt.y);
                                    }
                                }
                            }

                            Rectangle {
                                width: Theme.widgetEditBtnSize
                                height: Theme.widgetEditBtnSize
                                radius: Theme.widgetEditBtnSize / 2
                                color: Theme.errorContainer

                                StateLayer {
                                    radius: parent.radius
                                    layerColor: Theme.onErrorContainer
                                    hovered: delMouse.containsMouse
                                    pressed: delMouse.pressed
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Theme.iconSm
                                    iconColor: Theme.onErrorContainer
                                }

                                MouseArea {
                                    id: delMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: WidgetsService.removeInstance(desktopSlot.instance.id)
                                }
                            }
                        }

                        Rectangle {
                            visible: desktopWin.editMode && desktopSlot.spec && WidgetRegistry.sizesFor(desktopSlot.spec, "desktop").length > 1
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: Theme.spaceSm
                            width: Theme.dp(30)
                            height: width
                            radius: width / 2
                            color: Theme.primary

                            Icon {
                                anchors.centerIn: parent
                                name: "south_east"
                                size: Theme.iconSm
                                iconColor: Theme.onPrimary
                            }

                            MouseArea {
                                id: resizeGrip
                                anchors.fill: parent
                                cursorShape: Qt.SizeFDiagCursor
                                preventStealing: true
                                property var choice: [desktopSlot.spanW, desktopSlot.spanH]
                                property point startPoint
                                property bool previewActive: false
                                readonly property bool valid: WidgetsService.isAreaFree(desktopWin.screenName,
                                    desktopSlot.col, desktopSlot.row, choice[0], choice[1],
                                    desktopSlot.instance.id, desktopWin.area.cols, desktopWin.area.rows)
                                onPressed: mouse => {
                                    choice = [desktopSlot.spanW, desktopSlot.spanH];
                                    previewActive = true;
                                    startPoint = mapToItem(widgetContainer, mouse.x, mouse.y);
                                    ShellState.desktopSelectedWidgetId = desktopSlot.instance.id;
                                }
                                onPositionChanged: mouse => {
                                    if (!previewActive) return;
                                    const point = mapToItem(widgetContainer, mouse.x, mouse.y);
                                    const area = desktopWin.area;
                                    const stepX = area.cellWidth + area.gap;
                                    const stepY = area.cellHeight + area.gap;
                                    let nearest = [desktopSlot.spanW, desktopSlot.spanH];
                                    let distance = Infinity;
                                    for (const size of WidgetRegistry.sizesFor(desktopSlot.spec, "desktop")) {
                                        const dx = (size[0] - desktopSlot.spanW) * stepX - (point.x - startPoint.x);
                                        const dy = (size[1] - desktopSlot.spanH) * stepY - (point.y - startPoint.y);
                                        const score = dx * dx + dy * dy;
                                        if (score < distance) {
                                            distance = score;
                                            nearest = size;
                                        }
                                    }
                                    choice = nearest;
                                }
                                onCanceled: previewActive = false
                                onReleased: {
                                    if (valid && (choice[0] !== desktopSlot.spanW || choice[1] !== desktopSlot.spanH))
                                        WidgetsService.resizeInstance(desktopSlot.instance.id, choice);
                                    previewActive = false;
                                }
                            }
                        }
                    }
                }
            }

            // Floating edit banner
            Rectangle {
                visible: desktopWin.editMode
                anchors.top: parent.top
                anchors.topMargin: Theme.qsTopMargin
                anchors.horizontalCenter: parent.horizontalCenter
                width: editBarRow.implicitWidth + Theme.spaceLg * 2
                height: Theme.pillMinHeight + Theme.spaceSm
                radius: height / 2
                color: Theme.glassSurfaceContainerHigh
                border.width: Theme.borderOutline
                border.color: Theme.glassBorder

                RowLayout {
                    id: editBarRow
                    anchors.centerIn: parent
                    spacing: Theme.spaceMd

                    Icon {
                        name: "open_with"
                        size: Theme.iconSm
                        iconColor: Theme.primary
                    }

                    Text {
                        text: "Arrange your desktop"
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                    }

                    Pill {
                        icon: "add"
                        label: "Add widget"
                        fillColor: Theme.primaryContainer
                        contentColor: Theme.onPrimaryContainer
                        onClicked: ShellState.openWidgetGallery(desktopWin.screenName)
                    }

                    Pill {
                        icon: "apps"
                        label: "Pin app"
                        onClicked: { ShellState.setDesktopEdit(false); ShellState.openAppDrawer(); }
                    }
                    Pill {
                        icon: "create_new_folder"
                        label: "Pin folder"
                        onClicked: DesktopItemsService.pinFolder()
                    }
                    Pill {
                        icon: "folder_open"
                        label: "Desktop"
                        onClicked: DesktopItemsService.openDesktop()
                    }
                    Pill {
                        icon: "check"
                        iconFilled: true
                        label: "Done"
                        fillColor: Theme.primary
                        contentColor: Theme.onPrimary
                        onClicked: ShellState.setDesktopEdit(false)
                    }
                }
            }
        }
    }
}
