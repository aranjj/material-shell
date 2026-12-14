pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

Singleton {
    id: root

    property string backend: "codex"
    property string endpoint: ""
    property string modelName: ""
    property bool hasKey: false
    property bool settingsOpen: false
    property string connectionStatus: "Configure a connection"
    property string progressText: "Connecting…"
    property bool backendConnected: false
    readonly property string activeAgent: backend === "codex" ? "Codex" : backend === "ollama" ? "Ollama" : backend === "local" ? "Local API" : "Cloud API"
    readonly property string modeLabel: activeAgent + (modelName ? " · " + modelName : "")
    property string requestJson: ""
    property string configJson: ""
    property string queuedConfigJson: ""
    property int responseId: -1
    readonly property string bridge: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/agent-backend.py"
    Component.onCompleted: configRequest({op: "load"})
    function cycleAgent() { settingsOpen = !settingsOpen; }
    function configRequest(data) {
        if (isThinking) {
            connectionStatus = "Stop the current response before changing connections.";
            return;
        }
        const payload = JSON.stringify(data);
        if (configProc.running) {
            queuedConfigJson = payload;
            return;
        }
        configJson = payload;
        configProc.running = true;
    }
    function saveConnection(kind, url, model, key, removeKey) {
        configRequest({op: "save", backend: kind, endpoint: url.trim(), model: model.trim(), key: key, removeKey: removeKey});
    }
    function _finishError(message) {
        const list = messages.slice();
        const i = list.findIndex(m => m.id === responseId);
        if (i >= 0) {
            list[i] = Object.assign({}, list[i], {
                text: (list[i].text ? list[i].text + "\n\n" : "") + message,
                toolChips: (list[i].toolChips || []).concat(["Connection error"])
            });
            messages = list;
        } else {
            _appendMessage("assistant", message, ["Connection error"], []);
        }
        isThinking = false;
        backendConnected = false;
    }
    function readEvent(line, config) {
        let event;
        try { event = JSON.parse(line); } catch (e) { return; }
        if (event.type === "config") {
            backend = event.config.backend; endpoint = event.config.endpoint;
            modelName = event.config.model; hasKey = event.config.hasKey;
            backendConnected = false;
            Qt.callLater(() => configRequest({op: "check"}));
        } else if (event.type === "status") {
            if (config) { connectionStatus = event.text; backendConnected = event.text.indexOf("Connected") === 0 || event.text.indexOf("sign-in available") >= 0; }
            else progressText = event.text;
        } else if (event.type === "tool" && isThinking) {
            const chip = executeAgentTool(event.name || "", event.arg || "");
            if (chip) {
                const list = messages.slice();
                const i = list.findIndex(m => m.id === responseId);
                if (i >= 0) {
                    const chips = (list[i].toolChips || []).slice();
                    chips.push(chip);
                    list[i] = Object.assign({}, list[i], {toolChips: chips});
                    messages = list;
                }
            }
        } else if (event.type === "reset_text" && isThinking) {
            const list = messages.slice();
            const i = list.findIndex(m => m.id === responseId);
            if (i >= 0) list[i] = Object.assign({}, list[i], {text: ""});
            messages = list;
        } else if (event.type === "delta" && isThinking) {
            const list = messages.slice();
            const i = list.findIndex(m => m.id === responseId);
            if (i >= 0) list[i] = Object.assign({}, list[i], {text: list[i].text + event.text});
            messages = list;
        } else if (event.type === "error") {
            if (config) connectionStatus = event.text;
            else _finishError(event.text);
        } else if (event.type === "done") {
            const list = messages.slice();
            const i = list.findIndex(m => m.id === responseId);
            if (i >= 0 && !list[i].text.trim()) {
                list[i] = Object.assign({}, list[i], {
                    text: (list[i].toolChips || []).length > 0
                        ? "Done." : "The provider returned an empty response. Try another model or connection."
                });
                messages = list;
            }
            isThinking = false;
            backendConnected = true;
        }
    }
    Process {
        id: configProc
        command: ["python3", root.bridge]
        stdinEnabled: true
        onStarted: { write(root.configJson + "\n"); root.configJson = ""; }
        stdout: SplitParser { onRead: data => root.readEvent(data, true) }
        onExited: (code, status) => {
            if (root.queuedConfigJson) {
                root.configJson = root.queuedConfigJson;
                root.queuedConfigJson = "";
                Qt.callLater(() => configProc.running = true);
            } else if (code !== 0) {
                root.backendConnected = false;
                root.connectionStatus = "Connection settings process failed.";
            }
        }
    }
    Process {
        id: chatProc
        command: ["python3", root.bridge]
        stdinEnabled: true
        onStarted: { write(root.requestJson + "\n"); root.requestJson = ""; }
        stdout: SplitParser { onRead: data => root.readEvent(data, false) }
        onExited: (code, status) => {
            if (root.isThinking) root._finishError("Connection ended before a response completed. Check connection settings.");
        }
    }
    Timer { interval: 180000; running: root.isThinking; onTriggered: { root.stopGeneration(); root.connectionStatus = "Request timed out"; } }

    property bool isThinking: false
    property bool attachWindowContext: false
    property bool attachClipboard: false
    property string draftText: ""
    property var messages: [] // [{ id, role, text, agent, contextLabel, toolChips, actions }]

    property int _nextId: 1
    property string _pendingPrompt: ""
    property string _pendingContext: ""

    readonly property var quickPrompts: [
        {
            label: "System status",
            icon: "monitoring",
            prompt: "Summarize battery, Wi-Fi, audio, and weather"
        },
        {
            label: "Night Light",
            icon: "nightlight",
            prompt: "Toggle Night Light for eye comfort"
        },
        {
            label: "Switch theme",
            icon: "contrast",
            prompt: "Toggle light or dark Material You theme"
        },
        {
            label: "Wallpapers",
            icon: "wallpaper",
            prompt: "Open the wallpaper picker"
        }
    ]

    readonly property string activeWindowLabel: {
        const t = Hyprland.activeToplevel;
        if (!t) return "Desktop";
        const cls = "" + ((t.lastIpcObject && t.lastIpcObject.class) || (t.wayland && t.wayland.appId) || "");
        const title = "" + (t.title || (t.lastIpcObject && t.lastIpcObject.title) || "");
        if (cls && title) return cls + " · " + title;
        return cls || title || "Desktop";
    }

    readonly property string shortWindowLabel: {
        const t = Hyprland.activeToplevel;
        if (!t) return "Desktop";
        const raw = "" + ((t.lastIpcObject && t.lastIpcObject.class) || (t.wayland && t.wayland.appId) || t.title || "Desktop");
        return raw.length > 16 ? (raw.substring(0, 15) + "…") : raw;
    }

    function toggleWindowContext() {
        attachWindowContext = !attachWindowContext;
        console.log("QS_DEBUG [Assistant]", "attachWindow=" + attachWindowContext);
    }

    function toggleClipboardContext() {
        attachClipboard = !attachClipboard;
        console.log("QS_DEBUG [Assistant]", "attachClipboard=" + attachClipboard);
    }

    function clearConversation() {
        isThinking = false;
        if (chatProc.running) chatProc.signal(15);
        messages = [];
    }
    function stopGeneration() {
        if (!isThinking) return;
        isThinking = false;
        if (chatProc.running) chatProc.signal(15);
        _appendMessage("assistant", "Response stopped.", [], []);
    }
    function sendPrompt(rawText) {
        const text = (rawText || "").trim();
        if (!text || isThinking || chatProc.running || configProc.running) return;
        settingsOpen = false;
        const context = attachWindowContext ? activeWindowLabel : "";
        _appendMessage("user", text, context ? [context] : [], []);
        // These built-in requests return live shell data and explicit action buttons.
        if (quickPrompts.some(p => p.prompt === text)) {
            const reply = _buildPreviewReply(text, context);
            _appendMessage("assistant", reply.text, reply.toolChips, reply.actions);
            return;
        }
        const history = messages.filter(m => m.text).slice(-24).map(m => ({role: m.role, content: m.text}));
        requestJson = JSON.stringify({op: "chat", messages: history, context: context, state: _currentStateSummary(), clipboard: attachClipboard});
        responseId = _nextId;
        _appendMessage("assistant", "", [], []);
        progressText = "Connecting…";
        isThinking = true;
        chatProc.running = true;
    }

    function runAction(actionId) {
        console.log("QS_DEBUG [Assistant]", "action=" + actionId);
        if (actionId === "toggle_nightlight") {
            NightLightService.toggle();
        } else if (actionId === "toggle_theme") {
            ThemeModeService.toggle();
        } else if (actionId === "open_wallpaper") {
            ShellState.toggleWallpaper();
        } else if (actionId === "open_qs_wifi") {
            ShellState.toggleQuickSettings("wifi");
        } else if (actionId === "open_qs_bt") {
            ShellState.toggleQuickSettings("bluetooth");
        } else if (actionId === "open_qs_audio") {
            ShellState.toggleQuickSettings("audio");
        } else if (actionId === "open_launcher") {
            ShellState.toggleLauncher();
        }
    }

    function _currentStateSummary() {
        const media = MediaService.hasPlayer
            ? ((MediaService.playing ? "playing" : "paused") + " '" + MediaService.title + "'")
            : "none";
        return "brightness=" + BrightnessService.percent + "%"
            + ", volume=" + AudioService.volumePercent + "%"
            + ", muted=" + AudioService.muted
            + ", media=" + media
            + ", theme=" + (ThemeModeService.isDark ? "dark" : "light")
            + ", nightlight=" + (NightLightService.active ? "on" : "off")
            + ", wifi=" + (NetworkService.wifiEnabled ? "on" : "off")
            + ", bluetooth=" + (BluetoothService.enabled ? "on" : "off")
            + ", dnd=" + (NotificationService.dnd ? "on" : "off")
            + ", power=" + PowerProfileService.profile;
    }

    function _parsePctTarget(raw, currentPct) {
        const s = (raw || "").trim().replace(/%$/, "");
        if (!s) return null;
        const val = parseFloat(s);
        if (isNaN(val)) return null;
        if (s[0] === "+" || s[0] === "-") return Math.max(0, Math.min(100, currentPct + val));
        return Math.max(0, Math.min(100, val));
    }

    function executeAgentTool(name, rawArg) {
        const tool = (name || "").trim().toLowerCase();
        const arg = (rawArg || "").trim();
        console.log("QS_DEBUG [Assistant]", "tool=" + tool, "arg=" + arg);
        if (tool === "brightness") {
            const pct = _parsePctTarget(arg, BrightnessService.percent);
            if (pct === null) return "";
            const clamped = Math.max(1, Math.round(pct));
            BrightnessService.setBrightness(clamped / 100.0);
            return "brightness · " + clamped + "%";
        }
        if (tool === "volume") {
            const pct = _parsePctTarget(arg, AudioService.volumePercent);
            if (pct === null) return "";
            const clamped = Math.round(pct);
            AudioService.setVolume(clamped / 100.0);
            return "volume · " + clamped + "%";
        }
        if (tool === "mute") {
            const a = arg.toLowerCase();
            if (a === "on" || a === "true" || a === "mute") {
                AudioService.setMuted(true);
                return "audio · muted";
            }
            if (a === "off" || a === "false" || a === "unmute") {
                AudioService.setMuted(false);
                return "audio · unmuted";
            }
            AudioService.toggleMute();
            return "audio · mute toggled";
        }
        if (tool === "media") {
            const a = arg.toLowerCase();
            if (a === "play") { MediaService.play(); return "media · play"; }
            if (a === "pause" || a === "stop") { MediaService.pause(); return "media · pause"; }
            if (a === "next" || a === "skip") { MediaService.next(); return "media · next"; }
            if (a === "prev" || a === "previous" || a === "back") { MediaService.previous(); return "media · prev"; }
            MediaService.togglePlaying();
            return "media · toggle";
        }
        if (tool === "open_url") {
            if (!/^https?:\/\/[^\s]+$/i.test(arg)) return "";
            Quickshell.execDetached(["xdg-open", arg]);
            const host = arg.replace(/^https?:\/\/(www\.)?/i, "").split("/")[0];
            return "open · " + host;
        }
        if (tool === "launch_app") {
            const q = arg.toLowerCase();
            if (!q) return "";
            const apps = LauncherService.allApplications;
            let match = null;
            for (let i = 0; i < apps.length; i++) {
                const a = apps[i];
                if (!a) continue;
                const an = (a.name || "").toLowerCase();
                const aid = (a.id || "").toLowerCase();
                if (an === q || aid === q || aid === q + ".desktop") { match = a; break; }
            }
            if (!match) {
                for (let i = 0; i < apps.length; i++) {
                    const a = apps[i];
                    if (!a) continue;
                    const an = (a.name || "").toLowerCase();
                    const aid = (a.id || "").toLowerCase();
                    if (an.indexOf(q) >= 0 || aid.indexOf(q) >= 0) { match = a; break; }
                }
            }
            if (!match) return "";
            LauncherService.launchApp(match);
            return "launch · " + (match.name || arg);
        }
        if (tool === "theme") {
            const a = arg.toLowerCase();
            if (a === "dark") ThemeModeService.setDark(true);
            else if (a === "light") ThemeModeService.setDark(false);
            else ThemeModeService.toggle();
            return "theme · " + (a === "dark" || a === "light" ? a : "toggle");
        }
        if (tool === "nightlight") {
            const a = arg.toLowerCase();
            if (a === "on" && !NightLightService.active) NightLightService.toggle();
            else if (a === "off" && NightLightService.active) NightLightService.toggle();
            else if (a !== "on" && a !== "off") NightLightService.toggle();
            return "night light · " + (a === "on" || a === "off" ? a : "toggle");
        }
        if (tool === "wifi") {
            const a = arg.toLowerCase();
            if (a === "on") NetworkService.setWifiEnabled(true);
            else if (a === "off") NetworkService.setWifiEnabled(false);
            else NetworkService.toggleWifi();
            return "wi-fi · " + (a === "on" || a === "off" ? a : "toggle");
        }
        if (tool === "bluetooth") {
            const a = arg.toLowerCase();
            if (a === "on") BluetoothService.setEnabled(true);
            else if (a === "off") BluetoothService.setEnabled(false);
            else BluetoothService.toggle();
            return "bluetooth · " + (a === "on" || a === "off" ? a : "toggle");
        }
        if (tool === "dnd") {
            const a = arg.toLowerCase();
            if (a === "on" && !NotificationService.dnd) NotificationService.toggleDnd();
            else if (a === "off" && NotificationService.dnd) NotificationService.toggleDnd();
            else if (a !== "on" && a !== "off") NotificationService.toggleDnd();
            return "dnd · " + (a === "on" || a === "off" ? a : "toggle");
        }
        if (tool === "power_profile") {
            const a = arg.toLowerCase();
            const target = a === "saver" ? "power-saver" : (a === "perf" ? "performance" : a);
            if (target !== "power-saver" && target !== "balanced" && target !== "performance") return "";
            PowerProfileService.setProfile(target);
            return "power · " + target;
        }
        if (tool === "wallpaper") {
            const a = arg.toLowerCase();
            if (a === "next") WallpaperService.next();
            else if (a === "prev" || a === "previous") WallpaperService.prev();
            else WallpaperService.random();
            return "wallpaper · " + (a || "random");
        }
        if (tool === "workspace") {
            if (!/^(\+1|-1|[1-9]|10)$/.test(arg)) return "";
            const wsArg = (arg === "+1" || arg === "-1") ? ("e" + arg) : arg;
            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", wsArg]);
            return "workspace · " + arg;
        }
        if (tool === "screenshot") {
            ShellState.toggleScreenshot();
            return "screenshot";
        }
        if (tool === "web_search") {
            return arg ? ("search · " + arg.slice(0, 40)) : "web search";
        }
        return "";
    }

    function _appendMessage(role, text, toolChips, actions) {
        const nextList = messages.slice();
        nextList.push({
            id: _nextId++,
            role: role,
            agent: activeAgent,
            text: text,
            toolChips: toolChips || [],
            actions: actions || []
        });
        messages = nextList;
    }

    function _buildPreviewReply(prompt, contextLabel) {
        const q = prompt.toLowerCase();
        const chips = contextLabel ? [contextLabel] : [];

        if (q.includes("status") || q.includes("battery") || q.includes("wifi") || q.includes("weather") || q.includes("audio")) {
            const bat = BatteryService.present ? (BatteryService.percentage + "% (" + BatteryService.stateText + ")") : "No battery";
            const net = NetworkService.connected ? ("Wi-Fi " + (NetworkService.ssid || "connected") + " (" + NetworkService.signal + "%)") : "Offline";
            const vol = AudioService.muted ? "Muted" : (AudioService.volumePercent + "%");
            const wx = WeatherService.available ? (WeatherService.tempC + "°C, " + WeatherService.condition) : "Weather unavailable";
            return {
                text: "Live system snapshot:\n• Battery: " + bat + "\n• Network: " + net + "\n• Volume: " + vol + "\n• Weather: " + wx,
                toolChips: ["battery", "network", "audio", "weather"],
                actions: [
                    { id: "open_qs_wifi", label: "Wi-Fi", icon: "wifi" },
                    { id: "open_qs_audio", label: "Audio", icon: "volume_up" }
                ]
            };
        }

        if (q.includes("night")) {
            return {
                text: "Night Light is currently " + (NightLightService.active ? "On" : "Off") + ". Use the action chip below to switch it.",
                toolChips: ["hyprsunset"],
                actions: [
                    { id: "toggle_nightlight", label: NightLightService.active ? "Turn Night Light Off" : "Turn Night Light On", icon: "nightlight" }
                ]
            };
        }

        if (q.includes("theme") || q.includes("dark") || q.includes("light")) {
            return {
                text: "Material You palette is currently in " + (ThemeModeService.isDark ? "Dark" : "Light") + " mode.",
                toolChips: ["matugen"],
                actions: [
                    { id: "toggle_theme", label: ThemeModeService.isDark ? "Switch to Light" : "Switch to Dark", icon: "contrast" }
                ]
            };
        }

        if (q.includes("wall")) {
            return {
                text: "Found " + WallpaperService.wallpapers.length + " wallpapers in " + WallpaperService.wallpapersDir + ".",
                toolChips: ["wallpaper"],
                actions: [
                    { id: "open_wallpaper", label: "Open Wallpaper Picker", icon: "wallpaper" }
                ]
            };
        }

        return {
            text: "Frontend ready for \"" + prompt + "\" (" + activeAgent + "). Connect your local or cloud agent backend inside AssistantService.qml to stream real responses and tool calls.",
            toolChips: chips,
            actions: [
                { id: "open_launcher", label: "Open Launcher", icon: "search" },
                { id: "open_qs_wifi", label: "Quick Settings", icon: "tune" }
            ]
        };
    }

}
