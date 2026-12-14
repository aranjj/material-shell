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

Scope {
    id: root

    readonly property bool isOverlayOpen: ShellState.activePanel === "launcher"
    readonly property bool isInlineOpen: ShellState.activePanel === "launcherInline"
    readonly property bool isOpen: isOverlayOpen || isInlineOpen
    property bool panelShown: false
    property bool animOpen: false
    property bool inlineModeActive: false
    property string query: ""
    property int selectedIndex: 0
    property bool hoverSelectArmed: false

    readonly property bool isCalcMode: query.trim().startsWith("=") || LauncherService.looksLikeMath(query)
    readonly property bool isShellMode: query.trim().startsWith(">")
    readonly property bool isWebMode: query.trim().startsWith("?")
    readonly property bool isFileMode: query.trim().startsWith("/") || query.trim().startsWith("~")
    readonly property bool isAssistantMode: query.trim().startsWith("@")

    IpcHandler {
        target: "launcher"
        function toggle(): void { ShellState.toggleLauncher(); }
        function inline(): void { ShellState.toggleLauncherInline(); }
        function open(): void {
            if (ShellState.activePanel !== "launcher") ShellState.toggleLauncher();
        }
        function close(): void { ShellState.closePanel(); }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            inlineModeActive = isInlineOpen;
            query = "";
            selectedIndex = 0;
            hoverSelectArmed = false;
            LauncherService.evaluateCalc("");
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    onQueryChanged: {
        selectedIndex = 0;
        hoverSelectArmed = false;
        const trimmed = query.trim();
        if (trimmed.startsWith("=")) {
            LauncherService.evaluateCalc(trimmed.substring(1));
        } else if (LauncherService.looksLikeMath(trimmed)) {
            LauncherService.evaluateCalc(trimmed);
        } else {
            LauncherService.evaluateCalc("");
        }
        LauncherService.searchFiles(trimmed);
    }

    readonly property var resultRows: {
        const trimmed = query.trim();
        if (trimmed.length === 0) return [];

        if (trimmed.startsWith("=")) {
            const expr = trimmed.substring(1).trim();
            if (!expr) {
                return [{
                    kind: "calc_hint",
                    title: "Type a math expression after =",
                    subtitle: "Powered by qalc (e.g. =sqrt(144), =15% * 850)",
                    iconName: "calculate"
                }];
            }
            const res = LauncherService.calcPending ? "Calculating..." : (LauncherService.calcResult || "...");
            return [{
                kind: "calc",
                title: "= " + res,
                subtitle: "Calculator · Press Enter to copy",
                iconName: "calculate"
            }];
        }

        if (isShellMode) {
            const cmd = trimmed.replace(/^>+/, "").trim();
            if (!cmd) {
                return [{
                    kind: "shell_hint",
                    title: "Type a shell command after >",
                    subtitle: "Example: >kitty or >pkill firefox",
                    iconName: "terminal"
                }];
            }
            return [
                {
                    kind: "shell",
                    cmd: cmd,
                    inTerminal: false,
                    title: "Run: " + cmd,
                    subtitle: "Execute command in background",
                    iconName: "terminal"
                },
                {
                    kind: "shell",
                    cmd: cmd,
                    inTerminal: true,
                    title: "Run in terminal: " + cmd,
                    subtitle: "Open in kitty",
                    iconName: "open_in_new"
                }
            ];
        }

        if (isWebMode) {
            const wq = trimmed.substring(1).trim();
            return [{
                kind: "web",
                webQuery: wq,
                title: wq ? ("Search web: " + wq) : "Type query after ?",
                subtitle: wq ? "Open default browser search" : "Example: ?material you guidelines",
                iconName: "travel_explore"
            }];
        }

        if (isAssistantMode) {
            const aq = trimmed.substring(1).trim();
            return [{
                kind: "assistant",
                prompt: aq,
                title: aq ? ("Ask " + AssistantService.activeAgent + ": " + aq) : ("Open " + AssistantService.activeAgent),
                subtitle: aq ? "Send prompt to Assistant drawer" : "Example: @Summarize system status",
                iconName: "auto_awesome"
            }];
        }

        if (isFileMode) {
            const files = LauncherService.fileResults || [];
            const fRows = [];
            for (let i = 0; i < files.length; i++) {
                fRows.push({
                    kind: "file",
                    path: files[i].path,
                    title: files[i].name,
                    subtitle: files[i].path,
                    iconName: "description"
                });
            }
            if (fRows.length === 0) {
                fRows.push({
                    kind: "file",
                    path: trimmed.startsWith("~") ? (LauncherService.homeDir + trimmed.substring(1)) : trimmed,
                    title: "Open path: " + trimmed,
                    subtitle: "File / directory",
                    iconName: "folder_open"
                });
            }
            return fRows;
        }

        const out = [];

        // Auto-detected math result at top
        if (LauncherService.looksLikeMath(trimmed)) {
            const res = LauncherService.calcPending ? "Calculating..." : (LauncherService.calcResult || "...");
            out.push({
                kind: "calc",
                title: "= " + res,
                subtitle: "Calculator · Press Enter to copy",
                iconName: "calculate"
            });
        }

        const appCap = trimmed ? Math.max(1, Theme.launcherMaxRows - (out.length + 2)) : Theme.launcherMaxRows;
        const apps = LauncherService.searchApps(trimmed, appCap);
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i];
            out.push({
                kind: "app",
                app: a,
                title: a.name || a.id,
                subtitle: a.comment || a.genericName || ""
            });
        }

        // For any non-empty query, include Run Command and Web Search options
        if (trimmed.length > 0) {
            if (out.length < Theme.launcherMaxRows) {
                out.push({
                    kind: "shell",
                    cmd: trimmed,
                    inTerminal: false,
                    title: "Run command: " + trimmed,
                    subtitle: "Execute in shell",
                    iconName: "terminal"
                });
            }
            if (out.length < Theme.launcherMaxRows) {
                out.push({
                    kind: "web",
                    webQuery: trimmed,
                    title: "Search web for \"" + trimmed + "\"",
                    subtitle: "Search in default browser",
                    iconName: "travel_explore"
                });
            }
        }

        return out;
    }

    function activateRow(row) {
        if (!row) return;
        if (row.kind === "calc") {
            LauncherService.copyCalcResult();
            ShellState.closePanel();
        } else if (row.kind === "shell") {
            if (!row.cmd) return;
            LauncherService.runShellCommand(row.cmd, !!row.inTerminal);
            ShellState.closePanel();
        } else if (row.kind === "web") {
            if (!row.webQuery) return;
            LauncherService.searchWeb(row.webQuery);
            ShellState.closePanel();
        } else if (row.kind === "file") {
            if (!row.path) return;
            LauncherService.openFile(row.path);
            ShellState.closePanel();
        } else if (row.kind === "assistant") {
            ShellState.openAssistant();
            if (row.prompt) AssistantService.sendPrompt(row.prompt);
        } else if (row.kind === "app") {
            LauncherService.launchApp(row.app);
            ShellState.closePanel();
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: root.panelShown = false
    }

    // ── Bottom Shelf (Left Search Pill + Centered Dock, above tiled windows) ─
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: idlePillWin
            required property ShellScreen modelData
            screen: modelData

            readonly property bool anyBottomVisible: bottomDock.active || ConfigService.showSearchPill || ConfigService.showAssistantPill
            readonly property int shelfContentHeight: bottomDock.active ? Theme.dockTotalHeight : (anyBottomVisible ? Theme.launcherPillHeight : 0)

            visible: anyBottomVisible || root.isOpen
            color: Theme.colorTransparent
            WlrLayershell.namespace: "pixel-search-pill"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusiveZone: shelfContentHeight

            anchors {
                bottom: true
                left: true
                right: true
            }
            margins {
                bottom: anyBottomVisible ? Theme.spaceMd : 0
            }

            implicitHeight: shelfContentHeight > 0 ? (shelfContentHeight + Theme.spaceXs) : 1
            mask: Region {
                Region { item: (!root.isInlineOpen && ConfigService.showSearchPill && ConfigService.widgetsEnabled) ? idlePill : emptyHitbox }
                Region { item: bottomDock.active ? bottomDock : emptyHitbox }
                Region { item: ConfigService.showAssistantPill ? assistantPill : emptyHitbox }
            }

            Item {
                id: emptyHitbox
                width: 0
                height: 0
            }

            Item {
                id: shelfContainer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: idlePillWin.shelfContentHeight

                LiveWidgetPill {
                    id: idlePill
                    screenName: idlePillWin.modelData.name
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spaceMd
                    width: bottomDock.active
                           ? Math.min(Theme.launcherPillWidth, Math.max(Theme.launcherPillMinWidth, Math.floor((idlePillWin.width - bottomDock.implicitWidth) / 2) - Theme.spaceMd - Theme.spaceLg))
                           : Math.min(Theme.launcherPillWidth, idlePillWin.width - Theme.spaceMd * 2)
                    y: bottomDock.active ? Math.round((Theme.dockTotalHeight - Theme.launcherPillHeight) / 2) : 0
                    visible: !root.isInlineOpen && ConfigService.showSearchPill && ConfigService.widgetsEnabled
                }

                Dock {
                    id: bottomDock
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    visible: bottomDock.active
                }

                // Bottom-Right Personal Assistant Trigger Pill: Background Mouse-Tracking AI Glow
                Canvas {
                    id: aiGlowCanvas
                    property real hoverX: assistantPill.width * 0.5
                    property real hoverY: assistantPill.height * 0.5
                    readonly property int pad: Theme.aiGlowSpread

                    x: assistantPill.x - pad
                    y: assistantPill.y - pad
                    width: assistantPill.width + pad * 2
                    height: assistantPill.height + pad * 2
                    visible: ConfigService.showAssistantPill && opacity > 0
                    opacity: (assistantMouse.containsMouse || assistantPill.activeFocus) ? 1.0 : 0.0
                    renderStrategy: Canvas.Cooperative

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    function roundedPath(ctx, rx, ry, rw, rh, rad) {
                        const r = Math.min(rad, rw / 2, rh / 2);
                        ctx.beginPath();
                        ctx.moveTo(rx + r, ry);
                        ctx.lineTo(rx + rw - r, ry);
                        ctx.arcTo(rx + rw, ry, rx + rw, ry + r, r);
                        ctx.lineTo(rx + rw, ry + rh - r);
                        ctx.arcTo(rx + rw, ry + rh, rx + rw - r, ry + rh, r);
                        ctx.lineTo(rx + r, ry + rh);
                        ctx.arcTo(rx, ry + rh, rx, ry + rh - r, r);
                        ctx.lineTo(rx, ry + r);
                        ctx.arcTo(rx, ry, rx + r, ry, r);
                        ctx.closePath();
                    }

                    onPaint: {
                        if (width <= 0 || height <= 0) return;
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const pw = assistantPill.width;
                        const ph = assistantPill.height;
                        const pr = assistantPill.radius;
                        const gx = hoverX + pad;
                        const gy = hoverY + pad;
                        const span = Math.max(Theme.aiGlowMinRadius, pw * Theme.aiGlowRadiusRatio);

                        ctx.save();
                        ctx.globalCompositeOperation = "source-over";

                        // 4-color Google AI spectrum oriented relative to cursor position
                        const grad = ctx.createLinearGradient(gx - span, gy - ph * 0.6, gx + span, gy + ph * 0.6);
                        grad.addColorStop(0.00, Theme.aiGlowRed);
                        grad.addColorStop(0.33, Theme.aiGlowYellow);
                        grad.addColorStop(0.66, Theme.aiGlowGreen);
                        grad.addColorStop(1.00, Theme.aiGlowBlue);

                        // Subtle translucent interior aura visible through glass pill
                        roundedPath(ctx, pad, pad, pw, ph, pr);
                        ctx.globalAlpha = Theme.aiGlowFillAlpha;
                        ctx.fillStyle = grad;
                        ctx.fill();

                        // Smooth multi-step Gaussian-like halo around pill perimeter
                        ctx.strokeStyle = grad;
                        const rings = [
                            { lw: 16, alpha: 0.03 },
                            { lw: 13, alpha: 0.05 },
                            { lw: 10, alpha: 0.09 },
                            { lw: 7, alpha: 0.15 },
                            { lw: 4.5, alpha: 0.28 },
                            { lw: 2, alpha: Theme.aiGlowRimAlpha }
                        ];
                        for (let i = 0; i < rings.length; i++) {
                            roundedPath(ctx, pad, pad, pw, ph, pr);
                            ctx.lineWidth = rings[i].lw;
                            ctx.globalAlpha = rings[i].alpha;
                            ctx.stroke();
                        }

                        // Mask with a focused cursor-centered radial spotlight
                        ctx.globalCompositeOperation = "destination-in";
                        ctx.globalAlpha = 1.0;
                        const spotR = span * 0.78;
                        const mask = ctx.createRadialGradient(gx, gy, 0, gx, gy, spotR);
                        mask.addColorStop(0.00, "rgba(0, 0, 0, 1.0)");
                        mask.addColorStop(0.35, "rgba(0, 0, 0, 0.72)");
                        mask.addColorStop(0.70, "rgba(0, 0, 0, 0.20)");
                        mask.addColorStop(1.00, "rgba(0, 0, 0, 0.0)");
                        ctx.fillStyle = mask;
                        ctx.fillRect(0, 0, width, height);
                        ctx.restore();
                    }
                }

                // Bottom-Right Personal Assistant Trigger Pill
                Rectangle {
                    id: assistantPill
                    readonly property bool assistantOpen: ShellState.activePanel === "assistant"
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceMd
                    width: Math.min(Theme.assistantPillWidth, Math.max(Theme.assistantBadgeSize + Theme.spaceLg * 2, idlePillWin.width - Theme.spaceMd * 2 - (bottomDock.active ? Math.floor((idlePillWin.width + bottomDock.implicitWidth) / 2) + Theme.spaceLg : idlePill.width + Theme.spaceLg)))
                    height: Theme.launcherPillHeight
                    y: bottomDock.active ? Math.round((Theme.dockTotalHeight - Theme.launcherPillHeight) / 2) : 0
                    visible: ConfigService.showAssistantPill
                    radius: assistantOpen ? Theme.radiusTileActive : (height / 2)
                    color: assistantOpen ? Theme.primaryContainer : Theme.islandFill
                    border.width: Theme.borderOutline
                    border.color: Theme.islandEdge
                    activeFocusOnTab: true

                    onWidthChanged: if (aiGlowCanvas.visible) aiGlowCanvas.requestPaint()
                    onRadiusChanged: if (aiGlowCanvas.visible) aiGlowCanvas.requestPaint()
                    onActiveFocusChanged: {
                        if (activeFocus && !assistantMouse.containsMouse) {
                            aiGlowCanvas.hoverX = width * 0.5;
                            aiGlowCanvas.hoverY = height * 0.5;
                            aiGlowCanvas.requestPaint();
                        }
                    }

                    Keys.onReturnPressed: event => { event.accepted = true; ShellState.toggleAssistant(idlePillWin.modelData.name); }
                    Keys.onSpacePressed: event => { event.accepted = true; ShellState.toggleAssistant(idlePillWin.modelData.name); }

                    Behavior on radius {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    StateLayer {
                        radius: assistantPill.radius
                        hovered: assistantMouse.containsMouse
                        pressed: assistantMouse.pressed
                        focused: assistantPill.activeFocus
                        layerColor: assistantPill.assistantOpen ? Theme.onPrimaryContainer : Theme.onSurface
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceSm
                        anchors.rightMargin: Theme.spaceLg
                        spacing: Theme.dp(10)

                        Rectangle {
                            Layout.preferredWidth: Theme.liveWidgetBadgeSize
                            Layout.preferredHeight: Theme.liveWidgetBadgeSize
                            radius: Theme.dp(14)
                            color: assistantPill.assistantOpen ? Theme.primary : Theme.primaryContainer
                            Icon {
                                anchors.centerIn: parent
                                name: "auto_awesome"
                                filled: true
                                size: Theme.iconMd
                                iconColor: assistantPill.assistantOpen ? Theme.onPrimary : Theme.onPrimaryContainer
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Ask Agent"
                            color: assistantPill.assistantOpen ? Theme.onPrimaryContainer : Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: assistantMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            aiGlowCanvas.hoverX = mouseX;
                            aiGlowCanvas.hoverY = mouseY;
                            aiGlowCanvas.requestPaint();
                        }
                        onPositionChanged: mouse => {
                            aiGlowCanvas.hoverX = mouse.x;
                            aiGlowCanvas.hoverY = mouse.y;
                            aiGlowCanvas.requestPaint();
                        }
                        onClicked: ShellState.toggleAssistant(idlePillWin.modelData.name)
                    }
                }
            }
        }
    }

    // ── Centered Expanded Launcher Overlay (Alt+Space) ───────────────────────
    PanelWindow {
        id: overlayWin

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

        visible: root.panelShown && Quickshell.screens.length > 0
        color: Theme.colorTransparent
        WlrLayershell.namespace: "pixel-launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
            readonly property bool dockLikelyActive: ConfigService.dockEnabled && ConfigService.pinnedApps && ConfigService.pinnedApps.length > 0
            readonly property int inlineBottomGap: Theme.spaceMd + (dockLikelyActive ? Math.floor((Theme.dockTotalHeight - Theme.launcherPillHeight) / 2) : 0)
            readonly property bool hasResults: resultList.visible

            readonly property int baseBarWidth: root.inlineModeActive ? Theme.launcherPillWidth : Math.min(Theme.launcherOverlayWidth, parent.width - Theme.spaceXl * 2)
            readonly property int baseBarHeight: root.inlineModeActive ? Theme.launcherPillHeight : Theme.launcherOverlayPillHeight

            x: root.inlineModeActive ? Theme.spaceMd : Math.round((parent.width - width) / 2)
            y: root.inlineModeActive
               ? Math.max(Theme.spaceLg, parent.height - inlineBottomGap - height)
               : Math.round(parent.height * Theme.launcherTopRatio)
            width: baseBarWidth
            height: cardHeightBox.height
            transformOrigin: root.inlineModeActive ? Item.BottomLeft : Item.Top
            scale: root.animOpen ? 1.0 : Theme.panelEnterScale

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            // Smooth height & clip wrapper (1 NumberAnimation: height)
            Item {
                id: cardHeightBox
                readonly property int targetHeight: scaleBox.hasResults
                    ? (scaleBox.baseBarHeight + Theme.spaceSm + resultList.height + Theme.spaceSm)
                    : scaleBox.baseBarHeight

                width: parent.width
                height: targetHeight
                clip: true

                Behavior on height {
                    enabled: root.panelShown
                    NumberAnimation {
                        duration: Theme.durationPanel
                        easing.type: scaleBox.hasResults ? Theme.easingEnter : Theme.easingExit
                    }
                }

                // Inner card fade wrapper (1 NumberAnimation: opacity)
                Item {
                    id: launcherCard
                    anchors.fill: parent
                    opacity: root.animOpen ? 1.0 : 0.0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durationPanel
                            easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                        }
                    }

                    // Frosted glass card background (1 NumberAnimation: radius)
                    Rectangle {
                        id: cardBg
                        anchors.fill: parent
                        radius: scaleBox.hasResults ? Theme.radiusWindow : (scaleBox.baseBarHeight / 2)
                        color: Theme.glassSurfaceContainer
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder

                        Behavior on radius {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }
                    }

                    // Absorb clicks inside card
                    MouseArea {
                        anchors.fill: parent
                    }

                    Item {
                        id: cardBody
                        anchors.fill: parent

                        // Search Pill Header (fixed position in centered mode; pinned bottom in inline mode)
                        Item {
                            id: searchHeader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            y: root.inlineModeActive ? (cardHeightBox.height - height) : 0
                            height: scaleBox.baseBarHeight

                            // Subtle translucent glass highlight fades in when results appear (never opaque)
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: Theme.spaceXs
                                radius: height / 2
                                color: Theme.glassSurfaceContainerHigh
                                opacity: scaleBox.hasResults ? 1.0 : 0.0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durationPanel
                                        easing.type: Theme.easingEnter
                                    }
                                }
                            }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spaceLg
                            anchors.rightMargin: Theme.spaceSm
                            spacing: Theme.spaceMd

                            Icon {
                                name: root.isCalcMode ? "calculate" : (root.isShellMode ? "terminal" : "search")
                                filled: root.isCalcMode || root.isShellMode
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
                                font.weight: Theme.weightRegular
                                text: root.query
                                onTextChanged: root.query = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    visible: !searchInput.text
                                    text: "Search apps, files, and the web"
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
                                    if (root.resultRows.length > 0) {
                                        root.selectedIndex = (root.selectedIndex + 1) % root.resultRows.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onUpPressed: event => {
                                    event.accepted = true;
                                    if (root.resultRows.length > 0) {
                                        root.selectedIndex = (root.selectedIndex - 1 + root.resultRows.length) % root.resultRows.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onReturnPressed: event => {
                                    event.accepted = true;
                                    if (root.resultRows.length > 0) {
                                        root.activateRow(root.resultRows[root.selectedIndex]);
                                    }
                                }
                            }

                            Rectangle {
                                id: clrBtn
                                visible: root.query !== ""
                                width: Theme.smallBtnSize
                                height: Theme.smallBtnSize
                                radius: height / 2
                                color: Theme.colorTransparent
                                activeFocusOnTab: visible || activeFocus

                                Keys.onReturnPressed: event => {
                                    event.accepted = true;
                                    root.query = "";
                                    searchInput.forceActiveFocus();
                                }
                                Keys.onSpacePressed: event => {
                                    event.accepted = true;
                                    root.query = "";
                                    searchInput.forceActiveFocus();
                                }

                                StateLayer {
                                    radius: parent.radius
                                    hovered: clrMouse.containsMouse
                                    pressed: clrMouse.pressed
                                    focused: clrBtn.activeFocus
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Theme.iconSm
                                    iconColor: Theme.onSurfaceVariant
                                }

                                MouseArea {
                                    id: clrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.query = "";
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Results List (up to 8 × 56px rows; fades in smoothly below search pill)
                    ListView {
                        id: resultList
                        visible: root.resultRows.length > 0
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Theme.spaceSm
                        anchors.rightMargin: Theme.spaceSm
                        y: root.inlineModeActive ? Theme.spaceSm : (searchHeader.height + Theme.spaceSm)
                        height: Math.min(Theme.launcherMaxRows, root.resultRows.length) * Theme.launcherRowHeight
                        clip: true
                        opacity: scaleBox.hasResults ? 1.0 : 0.0
                        model: root.resultRows
                        currentIndex: root.selectedIndex

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durationPanel
                                easing.type: Theme.easingEnter
                            }
                        }

                        delegate: Rectangle {
                            id: resRow
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property bool isAppRow: modelData.kind === "app" && modelData.app !== undefined && modelData.app !== null
                            readonly property bool isPinnedApp: isAppRow && ConfigService.isPinned(modelData.app)
                            readonly property var tonalBgs: [Theme.primaryContainer, Theme.tertiaryContainer, Theme.secondaryContainer, Theme.surfaceContainerHighest]
                            readonly property var tonalFgs: [Theme.onPrimaryContainer, Theme.onTertiaryContainer, Theme.onSecondaryContainer, Theme.onSurface]

                            width: resultList.width
                            height: Theme.launcherRowHeight
                            radius: Theme.radiusCard
                            color: isSelected ? Theme.glassSurfaceContainerHigh : Theme.colorTransparent

                            StateLayer {
                                radius: resRow.radius
                                hovered: rowMouse.containsMouse
                                pressed: rowMouse.pressed
                                focused: resRow.isSelected && searchInput.activeFocus
                            }

                            RowLayout {
                                z: 1
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spaceSm
                                anchors.rightMargin: Theme.spaceMd
                                spacing: Theme.spaceMd

                                // 40px circular tonal icon background
                                Rectangle {
                                    Layout.preferredWidth: Theme.launcherIconBgSize
                                    Layout.preferredHeight: Theme.launcherIconBgSize
                                    radius: height / 2
                                    color: resRow.modelData.kind === "app" ? Theme.surfaceContainerHigh : resRow.tonalBgs[resRow.index % 4]

                                    Icon {
                                        visible: resRow.modelData.kind !== "app"
                                        anchors.centerIn: parent
                                        name: resRow.modelData.iconName || "apps"
                                        filled: true
                                        size: Theme.iconMd
                                        iconColor: resRow.tonalFgs[resRow.index % 4]
                                    }

                                    Loader {
                                        active: resRow.modelData.kind === "app"
                                        anchors.centerIn: parent
                                        width: Theme.launcherIconSize
                                        height: Theme.launcherIconSize
                                        sourceComponent: IconImage {
                                            source: Quickshell.iconPath((resRow.modelData.app && resRow.modelData.app.icon) ? resRow.modelData.app.icon : "application-x-executable", true)
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: resRow.modelData.title
                                        color: Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightMedium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: resRow.modelData.subtitle !== ""
                                        Layout.fillWidth: true
                                        text: resRow.modelData.subtitle
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightRegular
                                        elide: Text.ElideRight
                                    }
                                }

                                // Trailing Pin / Unpin button for app rows
                                Rectangle {
                                    id: pinBtn
                                    visible: resRow.isAppRow && (rowMouse.containsMouse || pinMouse.containsMouse || resRow.isPinnedApp)
                                    width: Theme.smallBtnSize
                                    height: Theme.smallBtnSize
                                    radius: height / 2
                                    color: resRow.isPinnedApp ? Theme.secondaryContainer : Theme.colorTransparent
                                    z: 2

                                    StateLayer {
                                        radius: pinBtn.radius
                                        hovered: pinMouse.containsMouse
                                        pressed: pinMouse.pressed
                                        focused: false
                                        layerColor: resRow.isPinnedApp ? Theme.onSecondaryContainer : Theme.onSurface
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "push_pin"
                                        filled: resRow.isPinnedApp
                                        size: Theme.iconSm
                                        iconColor: resRow.isPinnedApp ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: pinMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            mouse.accepted = true;
                                            ConfigService.togglePin(resRow.modelData.app);
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                property real lastMouseX: -1
                                property real lastMouseY: -1
                                onEntered: {
                                    lastMouseX = mouseX;
                                    lastMouseY = mouseY;
                                    if (root.hoverSelectArmed) root.selectedIndex = resRow.index;
                                }
                                onPositionChanged: mouse => {
                                    if (lastMouseX < 0 || lastMouseY < 0) {
                                        lastMouseX = mouse.x;
                                        lastMouseY = mouse.y;
                                        return;
                                    }
                                    if (Math.abs(mouse.x - lastMouseX) + Math.abs(mouse.y - lastMouseY) >= 2) {
                                        root.hoverSelectArmed = true;
                                        lastMouseX = mouse.x;
                                        lastMouseY = mouse.y;
                                        root.selectedIndex = resRow.index;
                                    }
                                }
                                onClicked: root.activateRow(resRow.modelData)
                            }
                        }
                    }

                    // Empty search message
                    Text {
                        visible: root.query.trim().length > 0 && root.resultRows.length === 0
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: searchHeader.height + Theme.spaceMd
                        horizontalAlignment: Text.AlignHCenter
                        text: "No matching applications"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                    }
                }
            }
        }
    }
    }
}
