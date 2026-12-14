import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.impl as QQC2Impl
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

Rectangle {
    id: root

    property var menuTargetItem: null
    property var menuData: null
    property var hoverTargetItem: null
    property string hoverLabel: ""
    property string hoverSublabel: ""
    property int dragPinIdx: -1
    property int dragTargetIdx: -1
    property real dragOffsetX: 0
    property var symbolicMap: ({})
    property var maskCacheMap: ({})
    property var _attemptedMasks: ({})
    property bool _symScanDone: false
    readonly property string maskScriptPath: Qt.resolvedUrl("../scripts/make-monochrome-mask.py").toString().replace(/^file:\/\//, "")
    readonly property string maskCacheDir: (Quickshell.env("HOME") || "/home/aran") + "/.cache/hyprquickshell/themed-icons"

    Process {
        id: symScanProc
        command: [
            "sh", "-c",
            "find -L /usr/share/icons \"$HOME/.local/share/icons\" \\( -name '*-symbolic.svg' -o -name '*-symbolic.png' \\) 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = ({});
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].trim();
                    if (!p) continue;
                    const base = p.split("/").pop().replace(/\.(svg|png)$/i, "").toLowerCase();
                    if (!map[base] || p.indexOf("/breeze") !== -1 || p.indexOf("/Adwaita/") !== -1 || p.indexOf("/char-white/") !== -1) {
                        map[base] = "file://" + p;
                    }
                }
                root.symbolicMap = map;
                root._symScanDone = true;
                root.ensureFallbackMasks();
            }
        }
    }

    Process {
        id: maskGenProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text.trim() || "{}");
                    if (parsed && typeof parsed === "object") {
                        const next = Object.assign({}, root.maskCacheMap);
                        for (const k in parsed) {
                            next[k] = parsed[k];
                        }
                        root.maskCacheMap = next;
                    }
                } catch (e) {}
            }
        }
    }

    function ensureFallbackMasks() {
        if (!ConfigService.dockThemedIcons || !_symScanDone) return;
        const slots = dockItems || [];
        const missing = [];
        for (let i = 0; i < slots.length; i++) {
            const s = slots[i];
            if (!s || s.kind !== "app") continue;
            if (resolveSymbolicIcon(s.iconName, s.pinId) !== "") continue;
            const src = Quickshell.iconPath(s.iconName || "application-x-executable", true);
            if (!src || maskCacheMap[src] || _attemptedMasks[src]) continue;
            _attemptedMasks[src] = true;
            missing.push(src);
        }
        if (missing.length === 0) return;
        maskGenProc.running = false;
        maskGenProc.command = ["python3", root.maskScriptPath, "--batch", root.maskCacheDir, JSON.stringify(missing)];
        maskGenProc.running = true;
    }

    onDockItemsChanged: ensureFallbackMasks()

    function _toplevelClass(t) {
        if (!t) return "";
        return ((t.wayland && t.wayland.appId) || (t.lastIpcObject && t.lastIpcObject.class) || "").trim();
    }

    function _matchesApp(t, app) {
        if (!t || !app) return false;
        const id = (app.id || "").toLowerCase().replace(/\.desktop$/, "");
        const startup = (app.startupClass || "").toLowerCase();
        const name = (app.name || "").toLowerCase();
        const cls = _toplevelClass(t).toLowerCase();
        if (!cls) return false;
        return cls === id || (startup && cls === startup) || cls === name || id.includes(cls) || cls.includes(id);
    }

    function resolveSymbolicIcon(iconName, pinId) {
        const map = root.symbolicMap;
        if (!map) return "";
        const candidates = [];
        const addCand = name => {
            if (!name) return;
            const n = ("" + name).trim().replace(/\.desktop$/i, "").toLowerCase();
            if (!n) return;
            candidates.push(n.endsWith("-symbolic") ? n : (n + "-symbolic"));
        };
        addCand(iconName);
        if (iconName && ("" + iconName).indexOf(".") !== -1) {
            addCand(("" + iconName).split(".").pop());
        }
        addCand(pinId);
        if (pinId && ("" + pinId).indexOf(".") !== -1) {
            addCand(("" + pinId).split(".").pop());
        }
        for (let i = 0; i < candidates.length; i++) {
            if (map[candidates[i]]) return map[candidates[i]];
        }
        return "";
    }

    function activateWindow(window) {
        const address = "" + ((window && (window.address || window.lastIpcObject?.address)) || "");
        const normalized = address.startsWith("0x") ? address : "0x" + address;
        if (/^0x[0-9a-fA-F]+$/.test(normalized))
            Quickshell.execDetached(["python3", Qt.resolvedUrl("../scripts/window-action.py").toString().replace("file://", ""), "activate", normalized]);
        else if (window && window.wayland) window.wayland.activate();
    }

    function _isMinimizedWindow(t) {
        if (!t) return false;
        const ws = t.workspace || (t.lastIpcObject && t.lastIpcObject.workspace);
        return Boolean(ws && ("" + (ws.name || "")) === "special:pixel-minimized");
    }

    function _isSpecialWorkspace(t) {
        if (!t) return false;
        const ws = t.workspace || (t.lastIpcObject && t.lastIpcObject.workspace);
        if (!ws) return false;
        const wsId = Number(ws.id);
        const wsName = "" + (ws.name || "");
        return (!isNaN(wsId) && wsId < 0) || wsName.indexOf("special:") === 0;
    }

    function matchingToplevel(app) {
        const list = Hyprland.toplevels.values || [];
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || _isSpecialWorkspace(t)) continue;
            if (_matchesApp(t, app)) return t;
        }
        return null;
    }

    readonly property var dockItems: {
        const out = [];
        const pins = ConfigService.pinnedApps || [];
        const pinnedApps = [];

        for (let i = 0; i < pins.length && pinnedApps.length < Theme.dockMaxPinned; i++) {
            const app = LauncherService.findApp(pins[i]);
            if (app) {
                pinnedApps.push(app);
                out.push({
                    kind: "app",
                    pinned: true,
                    pinIdx: i,
                    pinId: pins[i],
                    app: app,
                    title: app.name || pins[i],
                    iconName: app.icon || "application-x-executable",
                    runningWindow: matchingToplevel(app)
                });
            }
        }

        // Append running unpinned apps (deduplicated by app/class)
        const toplevels = Hyprland.toplevels.values || [];
        const unpinned = [];
        const seenClasses = ({});

        for (let i = 0; i < toplevels.length && unpinned.length < Theme.dockMaxUnpinned; i++) {
            const t = toplevels[i];
            if (!t || _isSpecialWorkspace(t)) continue;
            const cls = _toplevelClass(t);
            const clsKey = cls.toLowerCase();
            if (!clsKey || seenClasses[clsKey]) continue;

            let isAlreadyPinned = false;
            for (let p = 0; p < pinnedApps.length; p++) {
                if (_matchesApp(t, pinnedApps[p])) {
                    isAlreadyPinned = true;
                    break;
                }
            }
            if (isAlreadyPinned) continue;

            seenClasses[clsKey] = true;
            const resolved = LauncherService.findApp(cls);
            unpinned.push({
                kind: "app",
                pinned: false,
                pinIdx: -1,
                pinId: resolved ? (resolved.id || cls) : cls,
                app: resolved,
                title: (resolved && resolved.name) ? resolved.name : (t.title || cls),
                iconName: (resolved && resolved.icon) ? resolved.icon : (cls || "application-x-executable"),
                runningWindow: t
            });
        }

        if (out.length > 0 && unpinned.length > 0) {
            out.push({ kind: "divider" });
        }
        for (let i = 0; i < unpinned.length; i++) {
            out.push(unpinned[i]);
        }

        // Append macOS-style minimized windows section from special:pixel-minimized
        const minimized = [];
        for (let i = 0; i < toplevels.length && minimized.length < Theme.dockMaxUnpinned; i++) {
            const t = toplevels[i];
            if (!t || !_isMinimizedWindow(t)) continue;
            const cls = _toplevelClass(t);
            const resolved = cls ? LauncherService.findApp(cls) : null;
            minimized.push({
                kind: "minimized",
                pinned: false,
                pinIdx: -1,
                pinId: resolved ? (resolved.id || cls) : cls,
                app: resolved,
                title: (t.title && t.title.trim()) ? t.title : ((resolved && resolved.name) ? resolved.name : (cls || "Minimized window")),
                appName: (resolved && resolved.name) ? resolved.name : cls,
                iconName: (resolved && resolved.icon) ? resolved.icon : (cls || "application-x-executable"),
                runningWindow: t
            });
        }
        if (out.length > 0 && minimized.length > 0) {
            out.push({ kind: "divider" });
        }
        for (let i = 0; i < minimized.length; i++) {
            out.push(minimized[i]);
        }

        return out;
    }

    readonly property bool active: ConfigService.dockEnabled

    function notificationCountForItem(item) {
        if (!item || !NotificationService.history || NotificationService.history.length === 0) return 0;
        const app = item.app;
        const keys = [];
        function addKey(val) {
            if (!val) return;
            const clean = ("" + val).trim().toLowerCase().replace(/\.desktop$/, "");
            if (clean && keys.indexOf(clean) === -1) keys.push(clean);
            const parts = clean.split(".");
            const tail = parts[parts.length - 1];
            if (tail && tail !== clean && keys.indexOf(tail) === -1) keys.push(tail);
        }
        addKey(item.pinId);
        addKey(item.title);
        addKey(item.iconName);
        if (app) {
            addKey(app.id);
            addKey(app.name);
            addKey(app.startupClass);
            addKey(app.icon);
        }
        if (keys.length === 0) return 0;

        let count = 0;
        const hist = NotificationService.history;
        for (let i = 0; i < hist.length; i++) {
            const n = hist[i];
            if (!n) continue;
            const nName = (n.appName || "").trim().toLowerCase().replace(/\.desktop$/, "");
            const nIcon = (n.appIcon || "").trim().toLowerCase().replace(/\.desktop$/, "");
            if ((nName && keys.indexOf(nName) !== -1) || (nIcon && keys.indexOf(nIcon) !== -1)) {
                count++;
            }
        }
        return count;
    }

    function openContextMenu(targetItem, itemData) {
        hoverTargetItem = null;
        menuTargetItem = targetItem;
        menuData = itemData;
    }

    function closeContextMenu() {
        menuTargetItem = null;
        menuData = null;
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        symScanProc.running = true;
    }

    implicitWidth: dockRow.implicitWidth + Theme.dockPaddingH * 2
    implicitHeight: Theme.dockTotalHeight
    radius: Theme.dockShelfRadius
    color: Theme.islandFill
    border.width: Theme.borderOutline
    border.color: Theme.islandEdge

    Connections {
        target: ShellState
        function onActivePanelChanged() {
            root.closeContextMenu();
            root.hoverTargetItem = null;
            root.dragPinIdx = -1;
            root.dragTargetIdx = -1;
            root.dragOffsetX = 0;
        }
    }

    Row {
        id: dockRow
        anchors.top: parent.top
        anchors.topMargin: Theme.dockPaddingTop
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.spaceSm

        // First slot: 48px Primary Launcher Button
        Rectangle {
            id: launcherBtn
            readonly property bool isLauncherOpen: ShellState.activePanel === "appDrawer"
            width: Theme.dockButtonSize
            height: Theme.dockButtonSize
            radius: isLauncherOpen ? Theme.radiusArt : (height / 2)
            color: Theme.primary
            activeFocusOnTab: true

            Behavior on radius {
                NumberAnimation {
                    duration: Theme.durationState
                    easing.type: Theme.easingEnter
                }
            }

            Keys.onReturnPressed: event => { event.accepted = true; ShellState.toggleAppDrawer(); }
            Keys.onSpacePressed: event => { event.accepted = true; ShellState.toggleAppDrawer(); }

            StateLayer {
                radius: launcherBtn.radius
                hovered: lBtnMouse.containsMouse
                pressed: lBtnMouse.pressed
                focused: launcherBtn.activeFocus
                layerColor: Theme.onPrimary
            }

            Icon {
                anchors.centerIn: parent
                name: "apps"
                filled: true
                size: Theme.dockIconSize
                iconColor: Theme.onPrimary
            }

            MouseArea {
                id: lBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    if (!root.menuTargetItem && root.dragPinIdx < 0) {
                        root.hoverTargetItem = launcherBtn;
                        root.hoverLabel = "Applications";
                        root.hoverSublabel = "All apps";
                    }
                }
                onExited: {
                    if (root.hoverTargetItem === launcherBtn) root.hoverTargetItem = null;
                }
                onClicked: {
                    root.closeContextMenu();
                    ShellState.toggleAppDrawer();
                }
            }
        }

        // 2x28 Divider after Launcher Button
        Item {
            visible: root.dockItems.length > 0
            width: Theme.dockDividerWidth
            height: Theme.dockButtonSize

            Rectangle {
                anchors.centerIn: parent
                width: Theme.dockDividerWidth
                height: Theme.dockDividerHeight
                radius: width / 2
                color: Theme.outlineVariant
                opacity: Theme.alphaMuted
            }
        }

        Repeater {
            model: root.dockItems
            delegate: Item {
                id: slotItem
                required property var modelData
                required property int index

                readonly property bool isDivider: modelData.kind === "divider"
                readonly property bool isMinimized: !isDivider && modelData.kind === "minimized"
                readonly property bool isPinned: !isDivider && !isMinimized && !!modelData.pinned
                readonly property int pinIdx: isPinned ? modelData.pinIdx : -1
                readonly property bool isDraggingThis: isPinned && root.dragPinIdx === pinIdx
                readonly property var runningWindow: (!isDivider && modelData.runningWindow) ? modelData.runningWindow : null
                readonly property bool isRunning: !isMinimized && runningWindow !== null
                readonly property bool isFocused: isRunning && Hyprland.activeToplevel === runningWindow

                z: isDraggingThis ? 10 : 0
                width: isDivider ? Theme.dockDividerWidth : Theme.dockButtonSize
                height: Theme.dockButtonSize + Theme.dockPaddingBottom

                // Divider between pinned and running-only apps
                Item {
                    visible: slotItem.isDivider
                    width: Theme.dockDividerWidth
                    height: Theme.dockButtonSize

                    Rectangle {
                        anchors.centerIn: parent
                        width: Theme.dockDividerWidth
                        height: Theme.dockDividerHeight
                        radius: width / 2
                        color: Theme.outlineVariant
                        opacity: Theme.alphaMuted
                    }
                }

                // App icon + running indicator pill
                Column {
                    visible: !slotItem.isDivider
                    anchors.fill: parent
                    spacing: Math.round((Theme.dockPaddingBottom - Theme.dockDotSize) / 2)

                    Rectangle {
                        id: appBtn
                        readonly property string symbolicPath: ConfigService.dockThemedIcons
                                                               ? root.resolveSymbolicIcon(slotItem.modelData.iconName, slotItem.modelData.pinId)
                                                               : ""
                        readonly property string resolvedNormalPath: Quickshell.iconPath(slotItem.modelData.iconName || "application-x-executable", true)
                        readonly property string fallbackMaskPath: (ConfigService.dockThemedIcons && symbolicPath === "" && root.maskCacheMap[resolvedNormalPath])
                                                                   ? root.maskCacheMap[resolvedNormalPath]
                                                                   : ""
                        readonly property string themedIconSource: symbolicPath !== "" ? symbolicPath : fallbackMaskPath

                        width: Theme.dockButtonSize
                        height: Theme.dockButtonSize
                        radius: slotItem.isMinimized ? Theme.dp(12)
                              : ConfigService.dockIconShape === "rounded" ? Theme.dp(10)
                              : ConfigService.dockIconShape === "squircle" ? Theme.dockSquircleRadius : Theme.dockCircleRadius
                        color: slotItem.isMinimized ? Theme.surfaceContainerHighest
                               : !ConfigService.dockThemedIcons ? Theme.colorTransparent
                               : slotItem.isFocused ? Theme.primaryContainer : Theme.islandInset
                        border.width: slotItem.isMinimized ? Theme.borderOutline
                                    : (ConfigService.dockThemedIcons && slotItem.isFocused ? Theme.borderOutline : 0)
                        border.color: slotItem.isMinimized ? Theme.outlineVariant
                                    : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.52)
                        Behavior on color { ColorAnimation { duration: Theme.durationState } }
                        activeFocusOnTab: true
                        x: {
                            if (slotItem.isDraggingThis) return root.dragOffsetX;
                            if (root.dragPinIdx < 0 || !slotItem.isPinned) return 0;
                            const step = Theme.dockButtonSize + Theme.spaceSm;
                            if (root.dragPinIdx < root.dragTargetIdx && slotItem.pinIdx > root.dragPinIdx && slotItem.pinIdx <= root.dragTargetIdx) {
                                return -step;
                            }
                            if (root.dragPinIdx > root.dragTargetIdx && slotItem.pinIdx >= root.dragTargetIdx && slotItem.pinIdx < root.dragPinIdx) {
                                return step;
                            }
                            return 0;
                        }

                        Behavior on x {
                            enabled: !slotItem.isDraggingThis && root.dragPinIdx >= 0
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }

                        Keys.onReturnPressed: event => {
                            event.accepted = true;
                            if (slotItem.runningWindow) {
                                root.activateWindow(slotItem.runningWindow);
                            } else if (slotItem.modelData.app) {
                                LauncherService.launchApp(slotItem.modelData.app);
                            }
                        }
                        Keys.onSpacePressed: event => {
                            event.accepted = true;
                            if (slotItem.runningWindow) {
                                root.activateWindow(slotItem.runningWindow);
                            } else if (slotItem.modelData.app) {
                                LauncherService.launchApp(slotItem.modelData.app);
                            }
                        }

                        QQC2Impl.ColorImage {
                            id: symIcon
                            anchors.centerIn: parent
                            visible: ConfigService.dockThemedIcons && status === Image.Ready
                            width: Theme.dockIconSize
                            height: Theme.dockIconSize
                            sourceSize.width: Theme.dockIconSize
                            sourceSize.height: Theme.dockIconSize
                            fillMode: Image.PreserveAspectFit
                            source: appBtn.themedIconSource
                            color: slotItem.isFocused ? Theme.onPrimaryContainer : Theme.onSurface
                        }

                        IconImage {
                            id: normalIcon
                            anchors.centerIn: parent
                            visible: !symIcon.visible
                            width: Theme.dockIconSize
                            height: Theme.dockIconSize
                            source: appBtn.resolvedNormalPath
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !symIcon.visible && normalIcon.status !== Image.Ready
                            name: "web_asset"
                            size: Theme.dockIconSize
                            iconColor: ConfigService.dockThemedIcons ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                        }

                        StateLayer {
                            radius: appBtn.radius
                            hovered: dockMouse.containsMouse
                            pressed: dockMouse.pressed
                            focused: appBtn.activeFocus
                            layerColor: ConfigService.dockThemedIcons ? Theme.onPrimaryContainer : Theme.onSurface
                        }

                        // Minimized window corner badge
                        Rectangle {
                            visible: slotItem.isMinimized
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: Theme.dp(2)
                            anchors.bottomMargin: Theme.dp(2)
                            width: Theme.dp(16)
                            height: Theme.dp(16)
                            radius: height / 2
                            color: Theme.secondaryContainer
                            border.width: Theme.borderOutline
                            border.color: Theme.surfaceContainer

                            Icon {
                                anchors.centerIn: parent
                                name: "open_in_full"
                                size: Theme.dp(10)
                                iconColor: Theme.onSecondaryContainer
                            }
                        }

                        // Per-app unread notification count badge
                        Rectangle {
                            readonly property int count: slotItem.isDivider ? 0 : root.notificationCountForItem(slotItem.modelData)

                            visible: count > 0
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: Theme.dockBadgeOffset
                            anchors.rightMargin: Theme.dockBadgeOffset
                            width: Math.max(Theme.dockBadgeHeight, badgeText.implicitWidth + Theme.spaceXs * 2)
                            height: Theme.dockBadgeHeight
                            radius: height / 2
                            color: Theme.errorContainer
                            border.width: Theme.borderNone

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: parent.count > 99 ? "99+" : ("" + parent.count)
                                color: Theme.onErrorContainer
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.weight: Theme.weightMedium
                            }
                        }

                        MouseArea {
                            id: dockMouse
                            property real pressRowX: 0
                            property bool didDrag: false

                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: slotItem.isDraggingThis ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            onEntered: {
                                if (!root.menuTargetItem && root.dragPinIdx < 0) {
                                    root.hoverTargetItem = appBtn;
                                    root.hoverLabel = slotItem.modelData.title || "";
                                    root.hoverSublabel = slotItem.isMinimized
                                        ? ((slotItem.modelData.appName ? slotItem.modelData.appName + " · " : "") + "Minimized · Click to restore")
                                        : slotItem.isRunning
                                        ? (slotItem.modelData.pinned ? "Running · Pinned" : "Running")
                                        : "Pinned";
                                }
                            }
                            onExited: {
                                if (root.hoverTargetItem === appBtn) {
                                    root.hoverTargetItem = null;
                                }
                            }
                            onPressed: mouse => {
                                didDrag = false;
                                if (mouse.button === Qt.LeftButton && slotItem.isPinned) {
                                    pressRowX = dockMouse.mapToItem(dockRow, mouse.x, mouse.y).x;
                                }
                            }
                            onPositionChanged: mouse => {
                                if (!(mouse.buttons & Qt.LeftButton) || !slotItem.isPinned) return;
                                const curRowX = dockMouse.mapToItem(dockRow, mouse.x, mouse.y).x;
                                const dx = curRowX - pressRowX;
                                if (!didDrag && Math.abs(dx) > Theme.spaceSm) {
                                    didDrag = true;
                                    root.hoverTargetItem = null;
                                    root.closeContextMenu();
                                    root.dragPinIdx = slotItem.pinIdx;
                                }
                                if (didDrag) {
                                    const step = Theme.dockButtonSize + Theme.spaceSm;
                                    const maxIdx = Math.max(0, (ConfigService.pinnedApps ? ConfigService.pinnedApps.length : 1) - 1);
                                    const minOff = -(slotItem.pinIdx * step);
                                    const maxOff = (maxIdx - slotItem.pinIdx) * step;
                                    root.dragOffsetX = Math.max(minOff, Math.min(maxOff, dx));
                                    root.dragTargetIdx = Math.max(0, Math.min(maxIdx, slotItem.pinIdx + Math.round(root.dragOffsetX / step)));
                                }
                            }
                            onReleased: mouse => {
                                if (didDrag) {
                                    const fromIdx = root.dragPinIdx;
                                    const toIdx = root.dragTargetIdx;
                                    root.dragPinIdx = -1;
                                    root.dragTargetIdx = -1;
                                    root.dragOffsetX = 0;
                                    if (fromIdx >= 0 && toIdx >= 0 && fromIdx !== toIdx) {
                                        ConfigService.movePinnedApp(fromIdx, toIdx);
                                    }
                                }
                            }
                            onCanceled: {
                                didDrag = false;
                                if (slotItem.isDraggingThis) {
                                    root.dragPinIdx = -1;
                                    root.dragTargetIdx = -1;
                                    root.dragOffsetX = 0;
                                }
                            }
                            onClicked: mouse => {
                                if (didDrag) {
                                    didDrag = false;
                                    return;
                                }
                                if (mouse.button === Qt.RightButton) {
                                    if (root.menuTargetItem === appBtn) {
                                        root.closeContextMenu();
                                    } else {
                                        root.openContextMenu(appBtn, slotItem.modelData);
                                    }
                                    return;
                                }
                                root.closeContextMenu();
                                if (mouse.button === Qt.LeftButton && slotItem.runningWindow) {
                                    root.activateWindow(slotItem.runningWindow);
                                } else if (slotItem.modelData.app) {
                                    LauncherService.launchApp(slotItem.modelData.app);
                                }
                            }
                        }
                    }

                    // Running (6x4 onSurfaceVariant) / Focused (16x4 primary) indicator pill
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: slotItem.isFocused ? Theme.dockActiveDotWidth : (slotItem.isRunning ? Theme.dockRunningDotWidth : 0)
                        height: Theme.dockDotSize
                        radius: height / 2
                        color: slotItem.isFocused
                               ? Theme.primary
                               : (slotItem.isRunning ? Theme.onSurfaceVariant : Theme.colorTransparent)

                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }
                    }
                }
            }
        }
    }

    // Hover Tooltip Popup
    PopupWindow {
        id: dockTooltip
        readonly property bool shown: root.hoverTargetItem !== null && root.menuTargetItem === null && root.hoverLabel !== "" && root.QsWindow.window !== null
        property Item lastAnchorItem: null
        property string lastLabel: ""

        function _updateAnchor() {
            const win = root.QsWindow.window;
            const target = root.hoverTargetItem || dockTooltip.lastAnchorItem;
            if (!win || !win.contentItem || !target) return;
            dockTooltip.anchor.rect = win.contentItem.mapFromItem(
                target,
                Math.round((target.width - tipCard.width) / 2),
                -(tipCard.height + Theme.spaceMd),
                tipCard.width,
                tipCard.height
            );
        }

        Connections {
            target: root
            function onHoverTargetItemChanged() {
                if (dockTooltip.shown) {
                    dockTooltip.lastAnchorItem = root.hoverTargetItem;
                    dockTooltip.lastLabel = root.hoverLabel;
                    Qt.callLater(dockTooltip._updateAnchor);
                }
            }
            function onHoverLabelChanged() {
                if (dockTooltip.shown && root.hoverLabel !== "") {
                    dockTooltip.lastLabel = root.hoverLabel;
                    Qt.callLater(dockTooltip._updateAnchor);
                }
            }
        }

        visible: (shown || tipCard.opacity > 0.0) && lastAnchorItem !== null && root.QsWindow.window !== null
        color: Theme.colorTransparent
        anchor.window: root.QsWindow.window
        anchor.adjustment: PopupAdjustment.Flip
        anchor.onAnchoring: dockTooltip._updateAnchor()
        implicitWidth: tipCard.width
        implicitHeight: tipCard.height

        Rectangle {
            id: tipCard
            width: Math.min(Theme.dockMenuWidth, tipLabel.implicitWidth + Theme.spaceMd * 2)
            height: tipLabel.implicitHeight + Theme.spaceXs * 2
            radius: Theme.radiusChip
            color: Theme.onSurface
            border.width: Theme.borderNone
            opacity: dockTooltip.shown ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationDockTooltip
                    easing.type: dockTooltip.shown ? Theme.easingEnter : Theme.easingExit
                }
            }

            Text {
                id: tipLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, Theme.dockMenuWidth - Theme.spaceMd * 2)
                text: dockTooltip.lastLabel
                color: Theme.surface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontMediaArtist
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }
        }
    }

    // Right-Click Shortcuts Card Overlay (New window, Desktop actions, Pin/Unpin, Close)
    PanelWindow {
        id: dockContextMenu
        readonly property var d: root.menuData
        readonly property bool isPinned: d ? ConfigService.isPinned(d.pinId) : false
        readonly property bool isMinimized: Boolean(d && d.kind === "minimized")
        readonly property bool hasApp: d && d.app !== null && d.app !== undefined
        readonly property var desktopActions: (!isMinimized && hasApp && d.app.actions) ? d.app.actions : []
        readonly property bool isRunning: d && d.runningWindow !== null && d.runningWindow !== undefined

        property real anchorCenterX: 0

        function _updateAnchorX() {
            const win = root.QsWindow.window;
            if (!win || !win.contentItem || !root.menuTargetItem) return;
            const pt = win.contentItem.mapFromItem(root.menuTargetItem, root.menuTargetItem.width / 2, 0);
            anchorCenterX = pt.x;
        }

        function _actionIcon(action) {
            const key = ((action && (action.id || action.name)) || "").toLowerCase();
            if (key.includes("private") || key.includes("incognito")) return "visibility_off";
            if (key.includes("window")) return "open_in_new";
            if (key.includes("tab")) return "tab";
            if (key.includes("profile")) return "person";
            return "bolt";
        }

        screen: root.QsWindow.window ? root.QsWindow.window.screen : null
        visible: root.menuTargetItem !== null && d !== null && root.QsWindow.window !== null
        color: Theme.colorTransparent
        WlrLayershell.namespace: "pixel-dock-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: root
            function onMenuTargetItemChanged() {
                if (root.menuTargetItem) dockContextMenu._updateAnchorX();
            }
        }

        onVisibleChanged: {
            if (visible) {
                _updateAnchorX();
            } else if (root.menuTargetItem !== null) {
                root.closeContextMenu();
            }
        }

        // Outside-click dismiss
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: root.closeContextMenu()
        }

        Rectangle {
            id: menuCard
            x: Math.max(Theme.spaceMd, Math.min(dockContextMenu.width - width - Theme.spaceMd, Math.round(dockContextMenu.anchorCenterX - width / 2)))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.spaceMd + Theme.dockTotalHeight + Theme.spaceMd
            width: Theme.dockMenuWidth
            height: menuCol.implicitHeight + Theme.spaceMd * 2
            radius: Theme.dockMenuRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            // Consume clicks inside the menu card so backdrop does not dismiss
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            FocusScope {
                anchors.fill: parent
                focus: dockContextMenu.visible
                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    root.closeContextMenu();
                }
            }

            ColumnLayout {
                id: menuCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceMd
                spacing: Theme.spaceXs

                // Header
                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spaceSm
                    Layout.rightMargin: Theme.spaceSm
                    Layout.bottomMargin: Theme.spaceXs
                    text: dockContextMenu.d ? dockContextMenu.d.title : ""
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                // Restore Minimized Window
                DockMenuRow {
                    visible: dockContextMenu.isMinimized
                    rowIcon: "open_in_full"
                    rowLabel: "Restore window"
                    highlighted: true
                    onTriggered: {
                        if (dockContextMenu.d && dockContextMenu.d.runningWindow) {
                            root.activateWindow(dockContextMenu.d.runningWindow);
                        }
                        root.closeContextMenu();
                    }
                }

                // New Window (Exec of the desktop entry)
                DockMenuRow {
                    visible: !dockContextMenu.isMinimized
                    rowIcon: "open_in_new"
                    rowLabel: "New window"
                    rowEnabled: dockContextMenu.hasApp
                    onTriggered: {
                        if (dockContextMenu.d && dockContextMenu.d.app) {
                            LauncherService.launchApp(dockContextMenu.d.app);
                        }
                        root.closeContextMenu();
                    }
                }

                // Extra Desktop Actions from the .desktop entry
                Repeater {
                    model: dockContextMenu.desktopActions
                    delegate: DockMenuRow {
                        required property var modelData
                        rowIcon: dockContextMenu._actionIcon(modelData)
                        rowLabel: modelData.name || modelData.id || "Action"
                        onTriggered: {
                            if (dockContextMenu.d && dockContextMenu.d.app) {
                                LauncherService.recordLaunch(dockContextMenu.d.app);
                            }
                            if (modelData && modelData.execute) {
                                modelData.execute();
                            }
                            root.closeContextMenu();
                        }
                    }
                }

                // Pin / Unpin to Dock
                DockMenuRow {
                    visible: !dockContextMenu.isMinimized
                    rowIcon: dockContextMenu.isPinned ? "keep_off" : "push_pin"
                    rowLabel: dockContextMenu.isPinned ? "Unpin" : "Pin"
                    highlighted: !dockContextMenu.isPinned
                    onTriggered: {
                        if (dockContextMenu.d && dockContextMenu.d.pinId) {
                            ConfigService.togglePin(dockContextMenu.d.pinId);
                        }
                        root.closeContextMenu();
                    }
                }

                // Close Window via hyprctl (disabled if not running)
                DockMenuRow {
                    rowIcon: "close"
                    rowLabel: "Close"
                    rowEnabled: dockContextMenu.isRunning
                    destructive: dockContextMenu.isRunning
                    onTriggered: {
                        const w = dockContextMenu.d ? dockContextMenu.d.runningWindow : null;
                        const rawAddr = "" + ((w && (w.address || (w.lastIpcObject && w.lastIpcObject.address))) || "");
                        if (rawAddr) {
                            const cleanAddr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr);
                            Quickshell.execDetached([
                                "hyprctl", "dispatch",
                                "hl.dsp.window.close({ window = \"address:" + cleanAddr + "\" })"
                            ]);
                        }
                        root.closeContextMenu();
                    }
                }
            }
        }
    }

    component DockMenuRow: Rectangle {
        id: mRow

        property string rowIcon: ""
        property string rowLabel: ""
        property bool highlighted: false
        property bool destructive: false
        property bool rowEnabled: true

        signal triggered()

        Layout.fillWidth: true
        height: Theme.systemMenuRowHeight
        radius: height / 2
        color: Theme.colorTransparent
        opacity: mRow.rowEnabled ? 1.0 : Theme.alphaDisabled

        StateLayer {
            radius: mRow.radius
            enabled: mRow.rowEnabled
            hovered: mMouse.containsMouse
            pressed: mMouse.pressed
            focused: false
            layerColor: mRow.destructive ? Theme.error : Theme.onSurface
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceSm
            anchors.rightMargin: Theme.spaceSm
            spacing: Theme.spaceMd

            Icon {
                name: mRow.rowIcon
                filled: mRow.highlighted
                size: Theme.iconMd
                iconColor: !mRow.rowEnabled ? Theme.onSurfaceVariant : (mRow.destructive ? Theme.error : (mRow.highlighted ? Theme.primary : Theme.onSurfaceVariant))
            }

            Text {
                Layout.fillWidth: true
                text: mRow.rowLabel
                color: !mRow.rowEnabled ? Theme.onSurfaceVariant : (mRow.destructive ? Theme.error : Theme.onSurface)
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: mMouse
            anchors.fill: parent
            enabled: mRow.rowEnabled
            hoverEnabled: true
            cursorShape: mRow.rowEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (mRow.rowEnabled) mRow.triggered()
        }
    }
}
