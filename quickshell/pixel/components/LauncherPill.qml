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

    readonly property bool isCalcMode: query.trim().startsWith("=") || LauncherService.looksLikeMath(query)
    readonly property bool isShellMode: query.trim().startsWith(">")
    readonly property bool isWebMode: query.trim().startsWith("?")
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
            contextRow = null;
            Hyprland.refreshToplevels();
            query = "";
            selectedIndex = 0;
            LauncherService.evaluateCalc("");
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    property var contextRow: null
    property int previousIndex: 0
    readonly property string scopeName: {
        const match = query.trim().match(/^(app|file|win|action):/i);
        return match ? match[1].toLowerCase() : "";
    }
    readonly property string term: scopeName ? query.trim().slice(scopeName.length + 1).trim() : query.trim()
    readonly property bool pathMode: term.startsWith("/") || term.startsWith("~")
    readonly property bool calcMode: !scopeName && isCalcMode
    readonly property var selected: resultRows[selectedIndex] || null

    onQueryChanged: {
        contextRow = null;
        selectedIndex = 0;
        const raw = query.trim();
        const mode = raw.match(/^(app|file|win|action):/i)?.[1]?.toLowerCase() || "";
        const text = mode ? raw.slice(mode.length + 1).trim() : raw;
        const math = !mode && LauncherService.looksLikeMath(raw);
        LauncherService.evaluateCalc(math ? raw.replace(/^=/, "") : "");
        const browse = text.startsWith("/") || text.startsWith("~");
        const local = !mode && !math && !LauncherService.commandRows(text, false).length && !LauncherService.browserUrl(raw) && !/^(?:[>@?]|(?:task|timer|volume|brightness)\s|www\.)/i.test(raw) && !raw.includes("://") && raw !== "help";
        LauncherService.searchFiles(mode === "file" || (local && (browse || text.length >= 3)) ? text : "");
        Qt.callLater(() => resultList.positionViewAtBeginning());
    }
    onResultRowsChanged: if (selectedIndex >= resultRows.length) selectedIndex = 0

    function fill(value) {
        query = value;
        searchInput.forceActiveFocus();
        searchInput.cursorPosition = value.length;
    }
    function action(title, iconName, run, subtitle = "Quick action") {
        return {kind:"action", title, iconName, run, subtitle};
    }
    function hint(title, subtitle, iconName = "info") {
        return {kind:"hint", title, subtitle, iconName};
    }
    function suggestions() {
        return [
            ["app:", "Applications", "Search by name, initials or keyword", "apps"],
            ["win:", "Open windows", "Switch workspaces or restore a minimized window", "filter_none"],
            ["file:", "Files and folders", "Search your home folder or browse ~/ with Tab", "folder"],
            ["action:", "Quick actions", "Settings, audio, display and more", "tune"],
            ["=", "Calculate or convert", "Try 12 km to mi or sqrt(144) · Enter copies", "calculate"],
            ["volume ", "Set volume", "Try volume 35 or brightness 70", "volume_up"],
            ["timer ", "Set a timer", "Try timer 15m or timer 45s", "timer"],
            ["task ", "Add a task", "Type a reminder for the Tasks widget", "task_alt"],
            ["?", "Search the web", "Ctrl + Enter searches the web directly", "travel_explore"],
            ["@", "Ask Agent", "Send a question to the assistant", "auto_awesome"],
            [">", "Run a command", "Run in the background or in a terminal", "terminal"]
        ].map(a => ({kind:"fill", value:a[0], title:a[0]+"   "+a[1], subtitle:a[2], iconName:a[3]}));
    }
    function quickActions(q) {
        const entries = [
            ["Wi-Fi", "wifi", "wifi internet network wireless", () => ShellState.openQuickSettingsPage("wifi")],
            ["Bluetooth", "bluetooth", "bt headphones devices pair", () => ShellState.openQuickSettingsPage("bluetooth")],
            ["Sound settings", "volume_up", "audio volume speaker input output", () => ShellState.openQuickSettingsPage("audio")],
            ["Quick settings", "tune", "controls", () => ShellState.openQuickSettingsPage("main")],
            ["Settings", "settings", "preferences", () => ShellState.openSettings()],
            ["Clipboard history", "content_paste", "paste", () => ShellState.openClipboard()],
            ["Emoji picker", "emoji_emotions", "symbols", () => ShellState.openEmojis()],
            ["Screenshot", "screenshot_monitor", "capture snip", () => ShellState.openScreenshot()],
            ["Wallpaper picker", "wallpaper", "background", () => ShellState.toggleWallpaper()],
            ["App drawer", "apps", "applications", () => ShellState.openAppDrawer()],
            ["Window overview", "dashboard", "workspaces", () => ShellState.openOverview()],
            ["Notification center", "notifications", "alerts", () => ShellState.openNotifications()],
            ["Add widgets", "widgets", "gallery", () => ShellState.openWidgetGallery()],
            ["Toggle Do Not Disturb", "notifications_off", "dnd silence", () => NotificationService.toggleDnd()],
            ["Toggle night light", "nightlight", "blue light", () => NightLightService.toggle()],
            ["Toggle dark mode", "dark_mode", "theme light mode", () => ThemeModeService.toggle()],
            ["Toggle keep awake", "coffee", "caffeine", () => CaffeineService.toggle()],
            ["Toggle microphone mute", "mic", "mic unmute", () => AudioService.toggleMicMute()],
            ["Toggle sound mute", "volume_off", "mute unmute", () => AudioService.toggleMute()],
            ["Play or pause", "play_arrow", "music media", () => MediaService.togglePlaying()],
            ["Next track", "skip_next", "skip song", () => MediaService.next()],
            ["Previous track", "skip_previous", "song", () => MediaService.previous()],
            ["Lock", "lock", "lockscreen", () => SystemInfoService.lockScreen(), "Lock this session"],
            ["Sleep", "bedtime", "suspend", () => SystemInfoService.sleepSystem(), "Lock and suspend"],
            ["Restart", "restart_alt", "reboot", () => SystemInfoService.restartSystem(), "Restart this computer", true],
            ["Power off", "power_settings_new", "shutdown", () => SystemInfoService.shutdownSystem(), "Shut down this computer", true]
        ];
        for (const tab of ["appearance","effects","lockscreen","modules","dock","system"]) {
            entries.push([tab === "lockscreen" ? "Lock screen settings" : tab[0].toUpperCase()+tab.slice(1)+" settings",
                "settings",tab, () => ShellState.openSettingsTab(tab)]);
        }
        const normalize = s => s.toLowerCase().replace(/[\s-]+/g,"");
        const key = normalize(q);
        return entries.map((e, order) => {
            const name = normalize(e[0]);
            const powerAlias = e[4] && e[2] === key;
            const score = !key ? 1 : (name === key || powerAlias) ? 1100 : name.startsWith(key) ? 600
                : e[2].split(" ").includes(key) ? 510 : name.includes(key) || normalize(e[2]).includes(key) ? 300 : 0;
            const subtitle = e[5] ? e[4] + " · Confirmation required" : e[4];
            return Object.assign(action(e[0], e[1], e[3], subtitle), {score, order, confirm: !!e[5]});
        }).filter(a => a.score > 0).sort((a,b) => b.score-a.score || a.order-b.order);
    }
    function windowRows(q) {
        const rows = [];
        for (const w of Hyprland.toplevels.values) {
            const info = w.lastIpcObject || {};
            const name = info.class || w.wayland?.appId || "";
            const title = w.title || info.title || name;
            const address = String(w.address || info.address || "").replace(/^0x/,"");
            if (!title || !/^[a-fA-F0-9]+$/.test(address)) continue;
            const score = Math.max(LauncherService.fuzzyScore(q,title),LauncherService.fuzzyScore(q,name));
            if (score <= 0) continue;
            const ws = info.workspace?.name || w.workspace?.name;
            rows.push({kind:"window", title, address, score, iconName:"filter_none",
                subtitle:"Switch to " + name + (ws ? (ws === "special:pixel-minimized" ? " · Minimized" : " · Workspace "+ws) : "")});
        }
        return rows.sort((a,b) => b.score-a.score);
    }
    function contextActions(row) {
        if (row.confirm) return [
            {kind:"back", title:"Cancel", subtitle:"Return to search", iconName:"arrow_back"},
            action(row.title + " now", row.iconName, row.run, "Unsaved changes may be lost")
        ];
        const result = [Object.assign({},row,{subtitle:"Open · Esc to go back"})];
        if (row.kind === "app") {
            const app = row.app;
            if (!app) return [];
            result.push(action(ConfigService.isPinned(app) ? "Unpin from dock" : "Pin to dock","push_pin",() => ConfigService.togglePin(app)));
            for (const a of app.actions || [])
                result.push(action(a.name, "open_in_new", () => a.execute(), row.title));
            result.push(action("Copy application ID", "content_copy", () => LauncherService.copyText(app.id)));
        } else if (row.kind === "file") {
            result.push(action("Open containing folder","folder_open",() => LauncherService.openFile(row.path.slice(0,row.path.lastIndexOf("/")) || "/")));
            result.push(action("Copy path","content_copy",() => LauncherService.copyText(row.path)));
            if (row.isDir) result.push(action("Open terminal here","terminal",() => Quickshell.execDetached(["kitty","--directory",row.path])));
        }
        result.push(action("Copy name","content_copy",() => LauncherService.copyText(row.title)));
        return result;
    }
    function more(row) {
        if (!row || contextRow || (!row.confirm && !["app","file","window"].includes(row.kind))) return;
        previousIndex = selectedIndex;
        selectedIndex = 0;
        contextRow = row;
        resultList.positionViewAtBeginning();
    }
    function back() {
        if (!contextRow) { ShellState.closePanel(); return; }
        contextRow = null;
        selectedIndex = Math.max(0,Math.min(previousIndex,resultRows.length-1));
        resultList.positionViewAtIndex(selectedIndex,ListView.Contain);
    }
    readonly property var resultRows: {
        if (!isOpen && !panelShown) return [];
        if (contextRow) return contextActions(contextRow);
        const q = term;
        if (!query.trim()) return [];
        if (q.toLowerCase() === "help" && !scopeName) return suggestions();
        if (!scopeName && /^(timer|task|brightness|volume)$/i.test(q)) {
            const example = { timer: "15m", task: "Buy coffee", brightness: "60", volume: "35" }[q.toLowerCase()];
            return [{kind:"fill", value:q+" ", title:q+" "+example, subtitle:"Example · Enter to start typing", iconName:"edit"}];
        }
        if (isShellMode) {
            const cmd = q.slice(1).trim();
            return cmd ? LauncherService.commandRows(cmd, true)
                       : [hint("Run a command", "Type a shell command after >","terminal")];
        }
        if (isWebMode) return q.length > 1 ? [web(q.slice(1).trim())] : [hint("Search the web","Type a query after ?")];
        if (isAssistantMode) return [{kind:"assistant",prompt:q.slice(1).trim(),title:"Ask "+AssistantService.activeAgent,subtitle:q.slice(1).trim() || "Open assistant",iconName:"auto_awesome"}];
        const url = scopeName ? "" : LauncherService.browserUrl(q);
        if (url) return [
            action("Open in browser", "open_in_browser", () => Quickshell.execDetached(["xdg-open", url]), url),
            web(q),
            action("Copy URL", "content_copy", () => LauncherService.copyText(url), url)
        ];
        if (calcMode) {
            const result = LauncherService.calcResult;
            return [result ? {kind:"calc",title:result,subtitle:"Calculator · Enter to copy",iconName:"calculate"}
                : hint(LauncherService.calcPending ? "Calculating…" : "Calculate or convert", "Try =sqrt(144) or 12 km to mi","calculate")];
        }
        const files = LauncherService.fileResults.map(f => ({kind:"file",path:f.path,isDir:f.isDir,title:f.name,
            subtitle:f.path.replace(LauncherService.homeDir+"/","~/"),iconName:f.isDir?"folder":"description"}));
        if (scopeName === "file" || (!scopeName && pathMode)) {
            if (!q) return [{kind:"fill",value:"~/",title:"Browse home folder",subtitle:"Or type a file name",iconName:"home"}];
            if (files.length) return files;
            return [hint(LauncherService.filePending?"Searching…":"No matching files","Try a shorter name or browse ~/","folder")];
        }
        if (scopeName === "win") { const matches = windowRows(q); return matches.length ? matches : [hint("No matching windows","Try win: to see all open windows")]; }
        if (scopeName === "action") { const matches = quickActions(q); return matches.length ? matches : [hint("No matching actions","Try action: to see all actions")]; }
        const apps = LauncherService.searchApps(q,scopeName ? 50 : 6).map(a => ({
            kind:"app", app:a, title:a.name || a.id, subtitle:a.genericName || a.comment || "Application"}));
        if (scopeName === "app") return apps.length ? apps : [hint("No matching applications","Try app: to see suggestions")];
        const out = [];
        const timer = q.match(/^timer\s+(\d+(?:\.\d+)?)\s*(h|hr|hours?|m|min|minutes?|s|sec|seconds?)?$/i);
        if (timer) {
            const unit = (timer[2] || "m")[0].toLowerCase();
            const seconds = Math.round(Number(timer[1]) * (unit === "h" ? 3600 : unit === "s" ? 1 : 60));
            if (seconds < 10 || seconds > 86400) return [hint("Choose 10 seconds to 24 hours","Example · timer 15m")];
            return [action((TimerService.timerRunning?"Replace timer · ":"Start timer · ")+TimerService.formatClock(seconds),"timer",
                () => {TimerService.setTimerDuration(seconds);TimerService.startTimer();},"Timer widget")];
        }
        if (/^task\s+./i.test(q)) return [action("Add task · "+q.slice(5),"task_alt",()=>TasksService.addTask(q.slice(5).trim()),"Tasks widget")];
        const level = q.match(/^(volume|brightness)\s+(\d{1,3})%?$/i);
        if (level && Number(level[2]) > 100) return [hint("Choose a value from 0 to 100","Example · volume 35")];
        if (level) {
            const audio = level[1].toLowerCase() === "volume";
            return [action("Set "+level[1]+" to "+level[2]+"%",audio?"volume_up":"brightness_6",
                () => audio ? AudioService.setVolume(Number(level[2])/100) : BrightnessService.setBrightness(Number(level[2])/100))];
        }
        const actions = quickActions(q);
        const windows = windowRows(q);
        const exact = actions.filter(a => a.score >= 1000);
        const topApps = apps.slice(0,3);
        const matches = actions.filter(a=>a.score<1000).slice(0,2);
        const strong = matches.filter(a=>a.score>=510);
        const firstApp = topApps[0]?.title.toLowerCase().startsWith(q.toLowerCase()) ? topApps.shift() : null;
        out.push(...exact);
        if (firstApp) out.push(firstApp);
        if (!exact.length) out.push(...LauncherService.commandRows(q, false));
        out.push(...strong, ...windows.slice(0,1), ...topApps, ...matches.filter(a=>a.score<510), ...windows.slice(1,2));
        if (!out.length && LauncherService.filePending) out.push(hint("Searching files…","Local results","folder"));
        out.push(...files.slice(0,6),...apps.slice(3));
        if (files.length > 6) out.push({kind:"fill",value:"file:"+q,title:"Show more files",subtitle:"Filter to files and folders",iconName:"folder_open"});
        if (!LauncherService.filePending) out.push(web(q));
        return out;
    }
    function web(q) {
        return {kind:"web",webQuery:q,title:"Search the web for “"+q+"”",subtitle:"Open in browser",iconName:"travel_explore"};
    }
    function activateRow(row) {
        if (!row || row.kind === "hint") return;
        if (row.confirm) { more(row); return; }
        if (row.kind === "back") { back(); return; }
        if (row.kind === "fill") { fill(row.value); return; }
        ShellState.closePanel();
        switch (row.kind) {
        case "action": row.run(); break;
        case "calc": LauncherService.copyText(row.title); break;
        case "shell": LauncherService.runShellCommand(row.cmd,row.inTerminal); break;
        case "web": LauncherService.searchWeb(row.webQuery); break;
        case "file": LauncherService.openFile(row.path); break;
        case "app": LauncherService.launchApp(row.app); break;
        case "window":
            Quickshell.execDetached(["python3",decodeURIComponent(Qt.resolvedUrl("../scripts/window-action.py").toString().slice(7)),"activate","0x"+row.address]);
            break;
        case "assistant":
            ShellState.openAssistant();
            if (row.prompt) AssistantService.sendPrompt(row.prompt);
            break;
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: { root.panelShown = false; root.contextRow = null; root.query = ""; }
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
                PanelMotion { opening: root.animOpen }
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
                        PanelMotion { opening: root.animOpen }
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
                                cursorDelegate: AccentCaret {}
                                selectionColor: Theme.primary
                                selectedTextColor: Theme.onPrimary
                                id: searchInput
                                clip: true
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
                                    text: "Search apps, files, windows and actions  ·  Type help"
                                    color: Theme.onSurfaceVariant
                                    font: searchInput.font
                                    elide: Text.ElideRight
                                }

                                Keys.onPressed: event => {
                                    const ctrl = event.modifiers & Qt.ControlModifier;
                                    const row = root.selected;
                                    if (ctrl && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.term && !root.scopeName && !root.isShellMode && !root.isAssistantMode && !root.isWebMode) {
                                        root.activateRow(root.web(root.term));
                                    } else if (ctrl && event.key === Qt.Key_K) {
                                        if (root.contextRow) root.back(); else root.more(row);
                                    } else if (ctrl && event.key === Qt.Key_C && !selectedText && row) {
                                        LauncherService.copyText(row.path || row.title);
                                    } else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                                        root.activateRow(root.resultRows[event.key - Qt.Key_1]);
                                    } else if (ctrl && event.key === Qt.Key_L) {
                                        selectAll();
                                    } else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                                        const step = event.key === Qt.Key_PageDown ? Theme.launcherMaxRows : -Theme.launcherMaxRows;
                                        root.selectedIndex = Math.max(0, Math.min(root.resultRows.length - 1, root.selectedIndex + step));
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    } else if (event.key === Qt.Key_Tab && row) {
                                        if (row.kind === "fill") root.fill(row.value);
                                        else if (row.isDir) root.fill(row.path + "/");
                                        else root.more(row);
                                    } else if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
                                        root.activateRow(row);
                                    } else return;
                                    event.accepted = true;
                                }
                                Keys.onEscapePressed: event => { event.accepted = true; root.back(); }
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
                            }

                            Rectangle {
                                id: clrBtn
                                visible: root.query !== ""
                                implicitWidth: Theme.smallBtnSize
                                implicitHeight: Theme.smallBtnSize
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
                        readonly property int availableRows: Math.max(1, Math.floor(
                            (overlayWin.height * (root.inlineModeActive ? 1 : 1 - Theme.launcherTopRatio)
                             - scaleBox.baseBarHeight - Theme.spaceXl * 2 - (root.inlineModeActive ? scaleBox.inlineBottomGap : 0)) / Theme.launcherRowHeight))
                        height: Math.min(availableRows, Theme.launcherMaxRows, root.resultRows.length) * Theme.launcherRowHeight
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
                                        textFormat: Text.PlainText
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
                                        textFormat: Text.PlainText
                                        text: resRow.modelData.subtitle
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightRegular
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    visible: resRow.isSelected && !root.contextRow && ["app","file","window"].includes(resRow.modelData.kind)
                                    text: resRow.modelData.isDir ? "Tab  ·  Ctrl K" : "Ctrl K"
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }

                                Text {
                                    visible: resRow.index < 8 && !root.inlineModeActive && !resRow.isSelected
                                    text: "Ctrl " + (resRow.index + 1)
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }

                                // Trailing Pin / Unpin button for app rows
                                Rectangle {
                                    id: pinBtn
                                    visible: resRow.isAppRow && (rowMouse.containsMouse || pinMouse.containsMouse || resRow.isPinnedApp)
                                    implicitWidth: Theme.smallBtnSize
                                    implicitHeight: Theme.smallBtnSize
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
                                }
                                onPositionChanged: mouse => {
                                    if (lastMouseX < 0 || lastMouseY < 0) {
                                        lastMouseX = mouse.x;
                                        lastMouseY = mouse.y;
                                        return;
                                    }
                                    if (Math.abs(mouse.x - lastMouseX) + Math.abs(mouse.y - lastMouseY) >= 2) {
                                        lastMouseX = mouse.x;
                                        lastMouseY = mouse.y;
                                        root.selectedIndex = resRow.index;
                                    }
                                }
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: event => {
                                    if (event.button === Qt.RightButton) root.more(resRow.modelData);
                                    else root.activateRow(resRow.modelData);
                                }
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
                        text: "No matches"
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
