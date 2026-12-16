pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string xdgConfigHome: Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config")
    readonly property string configDir: homeDir + "/.config/hyprquickshell"
    readonly property string configPath: configDir + "/config.json"
    readonly property string hypridleConfPath: xdgConfigHome + "/hypr/hypridle.conf"

    property real uiScale: 1.0
    property string weatherLocation: ""
    property var barMonitors: []
    property bool dockEnabled: true
    property string dockIconShape: "circle"
    property bool accentPointer: true
    function setAccentPointer(value) { accentPointer = value; _saveConfig(); }
    onAccentPointerChanged: pointerDelay.restart()
    Connections {
        target: Theme
        function onPrimaryChanged() { if (root.accentPointer) pointerDelay.restart(); }
    }
    Timer {
        id: pointerDelay
        running: true
        interval: 400
        onTriggered: {
            if (!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) return;
            if (!root.accentPointer && !pointerJob.applied) return;
            if (pointerJob.running) { restart(); return; }
            pointerJob.command = ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/accent-cursor.py").toString().slice(7)),
                                  root.accentPointer ? Theme.primary.toString() : "off", Theme.onPrimary.toString()];
            pointerJob.applied = root.accentPointer;
            pointerJob.running = true;
        }
    }
    Process {
        id: pointerJob
        property bool applied: false
        onExited: code => {
            if (code !== 0) console.warn("Accent pointer update failed", code);
        }
    }

    readonly property var seekDefaults: ({ style: "ticks", reactive: true, sensitivity: 0.6, speed: "Normal" })
    property var seekbar: seekDefaults
    function setSeekOption(key, value) {
        if (seekDefaults[key] === undefined || seekbar[key] === value) return;
        seekbar = Object.assign({}, seekbar, { [key]: value });
        _saveConfig();
    }

    property bool parallax: true
    property bool drawerThemed: false
    function setParallax(value) { parallax = value; _saveConfig(); }
    function setDrawerThemed(value) { drawerThemed = value; _saveConfig(); }
    property bool dockThemedIcons: true
    readonly property var lockDefaults: ({ depth: false, style: "Classic", position: "Left", accent: "Primary", size: 0.12, dim: 0.1, notifications: "App + count" })
    property var lockLook: lockDefaults

    function setLockOption(key, value) {
        if (lockDefaults[key] === undefined) return;
        lockLook = Object.assign({}, lockLook, { [key]: value });
        _saveConfig();
    }

    property real shellGlass: 0
    onShellGlassChanged: Theme.glassIntensity = shellGlass
    property var pinnedApps: ["kitty", "firefox", "org.kde.dolphin", "code-oss", "discord"]
    property bool showDesktopWidget: true
    property bool showSearchPill: true
    property bool showAssistantPill: true
    property bool showMediaPill: true
    property bool monochromeTray: true
    property var trayPinned: []
    property var trayHidden: []
    function setMonochromeTray(value) { monochromeTray = value; _saveConfig(); }
    function setTrayPlacement(key, mode) {
        if (!key) return;
        const pins = trayPinned.filter(k => k !== key);
        const hidden = trayHidden.filter(k => k !== key);
        if (mode === "pin") pins.unshift(key);
        if (mode === "hide") hidden.push(key);
        trayPinned = pins.slice(0, 4);
        trayHidden = hidden;
        _saveConfig();
    }
    property bool showSystemTray: true
    property bool todayEnabled: true
    property bool notificationsEnabled: true
    property bool widgetsEnabled: true
    property bool widgetsDesktopEnabled: true
    property bool desktopIconsEnabled: true
    property bool widgetsTabEnabled: true
    property var widgetCalendarSources: []
    property var widgetPages: ["weather", "upnext", "system"]
    property bool widgetsWrap: false
    property bool screenCornersEnabled: true
    property bool floatingWindowsEnabled: true
    property bool defaultFloating: false

    // Hyprland 0.57 compositor effects
    property bool blurEnabled: true
    property int blurVariant: 0
    property bool blurProportional: false
    property bool blurXray: false
    property bool blurPopups: false
    property bool wobbleEnabled: false
    property real wobbleIntensity: 0.2
    property bool glowEnabled: false
    property bool lockscreenBlur: false
    property bool warpOnMonitorChange: false

    // Hyprsunset & Hypridle configuration
    property int nightLightTemp: 3000
    property int nightLightGamma: 100
    property bool hypridleEnabled: true
    property bool hypridleLockBeforeSleep: true
    property int hypridleDimTimeout: 150
    property int hypridleLockTimeout: 300
    property int hypridleDpmsTimeout: 330
    property int hypridleSuspendTimeout: 1800

    function setNightLightTemp(temp) {
        const clamped = Math.max(1500, Math.min(6500, Math.round(temp / 50) * 50));
        nightLightTemp = clamped;
        NightLightService.setTemperature(clamped);
        _saveConfig();
    }

    function setNightLightGamma(gamma) {
        const clamped = Math.max(40, Math.min(100, Math.round(gamma / 5) * 5));
        nightLightGamma = clamped;
        NightLightService.setGamma(clamped);
        _saveConfig();
    }

    function setHypridleSetting(key, value) {
        if (key === "enabled") hypridleEnabled = !!value;
        else if (key === "lockBeforeSleep") hypridleLockBeforeSleep = !!value;
        else if (key === "dimTimeout") hypridleDimTimeout = Math.max(0, Math.round(Number(value) || 0));
        else if (key === "lockTimeout") hypridleLockTimeout = Math.max(0, Math.round(Number(value) || 0));
        else if (key === "dpmsTimeout") hypridleDpmsTimeout = Math.max(0, Math.round(Number(value) || 0));
        else if (key === "suspendTimeout") hypridleSuspendTimeout = Math.max(0, Math.round(Number(value) || 0));
        else return;
        hypridleTimer.restart();
        _saveConfig();
    }

    function applyHypridlePreset(dim, lock, dpms, suspend) {
        hypridleDimTimeout = Math.max(0, Math.round(Number(dim) || 0));
        hypridleLockTimeout = Math.max(0, Math.round(Number(lock) || 0));
        hypridleDpmsTimeout = Math.max(0, Math.round(Number(dpms) || 0));
        hypridleSuspendTimeout = Math.max(0, Math.round(Number(suspend) || 0));
        hypridleTimer.restart();
        _saveConfig();
    }

    function setHyprEffect(key, value) {
        if (key === "blurEnabled") blurEnabled = !!value;
        else if (key === "blurVariant") blurVariant = Math.max(0, Math.min(10, Math.round(Number(value) || 0)));
        else if (key === "blurProportional") blurProportional = !!value;
        else if (key === "blurXray") blurXray = !!value;
        else if (key === "blurPopups") blurPopups = !!value;
        else if (key === "wobbleEnabled") wobbleEnabled = !!value;
        else if (key === "wobbleIntensity") wobbleIntensity = Math.max(0.05, Math.min(1.0, Number(value) || 0.2));
        else if (key === "glowEnabled") glowEnabled = !!value;
        else if (key === "lockscreenBlur") lockscreenBlur = !!value;
        else if (key === "warpOnMonitorChange") warpOnMonitorChange = !!value;
        else return;
        hyprEffectsTimer.restart();
        _saveConfig();
    }

    onUiScaleChanged: {
        Theme.uiScale = uiScale;
        console.log("QS_DEBUG [Config]", "uiScale=" + uiScale);
    }
    onWeatherLocationChanged: {
        WeatherService.location = weatherLocation;
        console.log("QS_DEBUG [Config]", "weatherLocation=" + (weatherLocation || "auto"));
    }
    onDockEnabledChanged: console.log("QS_DEBUG [Config]", "dockEnabled=" + dockEnabled)

    function _applyJson(raw) {
        try {
            const c = JSON.parse(raw);
            if (!c || typeof c !== "object") return;
            if (typeof c.uiScale === "number" && c.uiScale >= 0.5 && c.uiScale <= 2.5) {
                uiScale = c.uiScale;
            }
            if (typeof c.weatherLocation === "string") {
                weatherLocation = c.weatherLocation;
            }
            if (Array.isArray(c.barMonitors)) {
                barMonitors = c.barMonitors;
            }
            if (c.dock && typeof c.dock === "object") {
                if (c.dock.enabled !== undefined) dockEnabled = !!c.dock.enabled;
                if (c.dock.iconShape === "rounded" || c.dock.iconShape === "circle" || c.dock.iconShape === "squircle") dockIconShape = c.dock.iconShape;
                if (c.dock.themedIcons !== undefined) dockThemedIcons = !!c.dock.themedIcons;
                if (Array.isArray(c.dock.pinned)) pinnedApps = c.dock.pinned;
                else if (Array.isArray(c.dock.pinnedApps)) pinnedApps = c.dock.pinnedApps;
            }
            if (c.appearance && typeof c.appearance.glass === "number" && Number.isFinite(c.appearance.glass))
                shellGlass = Math.max(0, Math.min(1, c.appearance.glass));
            else if (c.dock && typeof c.dock.appDrawerGlass === "number" && Number.isFinite(c.dock.appDrawerGlass))
                shellGlass = Math.max(0, Math.min(1, c.dock.appDrawerGlass));
            monochromeTray = c.appearance?.monochromeTray !== false;
            trayPinned = Array.isArray(c.tray?.pinned) ? c.tray.pinned.slice(0, 4) : [];
            trayHidden = Array.isArray(c.tray?.hidden) ? c.tray.hidden : [];
            accentPointer = c.appearance?.accentPointer !== false;
            seekbar = Object.assign({}, seekDefaults, c.seekbar || {});
            parallax = c.appearance?.parallax !== false;
            drawerThemed = c.appearance?.drawerThemed === true;
            const look = c.appearance?.lockScreen || {};
            lockLook = Object.assign({}, lockDefaults, look, {
                size: Number.isFinite(look.size) ? Math.max(0.07, Math.min(0.14, look.size)) : lockDefaults.size,
                dim: Number.isFinite(look.dim) ? Math.max(0, Math.min(0.6, look.dim)) : lockDefaults.dim
            });
            if (c.modules && typeof c.modules === "object") {
                if (c.modules.desktopWidget !== undefined) showDesktopWidget = !!c.modules.desktopWidget;
                if (c.modules.searchPill !== undefined) showSearchPill = !!c.modules.searchPill;
                if (c.modules.assistantPill !== undefined) showAssistantPill = !!c.modules.assistantPill;
                if (c.modules.mediaPill !== undefined) showMediaPill = !!c.modules.mediaPill;
                if (c.modules.systemTray !== undefined) showSystemTray = !!c.modules.systemTray;
                if (c.modules.floatingWindows !== undefined) floatingWindowsEnabled = !!c.modules.floatingWindows;
                if (c.modules.defaultFloating !== undefined) defaultFloating = !!c.modules.defaultFloating;
                if (c.modules.today !== undefined) {
                    if (typeof c.modules.today === "object" && c.modules.today !== null && c.modules.today.enabled !== undefined) {
                        todayEnabled = !!c.modules.today.enabled;
                    } else if (typeof c.modules.today === "boolean") {
                        todayEnabled = c.modules.today;
                    }
                }
                if (c.modules.notifications !== undefined) {
                    if (typeof c.modules.notifications === "object" && c.modules.notifications !== null && c.modules.notifications.enabled !== undefined) {
                        notificationsEnabled = !!c.modules.notifications.enabled;
                    } else if (typeof c.modules.notifications === "boolean") {
                        notificationsEnabled = c.modules.notifications;
                    }
                }
                if (c.modules.widgets && typeof c.modules.widgets === "object") {
                    if (c.modules.widgets.enabled !== undefined) {
                        widgetsEnabled = !!c.modules.widgets.enabled;
                    }
                    if (Array.isArray(c.modules.widgets.pages) && c.modules.widgets.pages.length > 0) {
                        widgetPages = c.modules.widgets.pages;
                    }
                    if (c.modules.widgets.wrap !== undefined) {
                        widgetsWrap = !!c.modules.widgets.wrap;
                    }
                }
                if (c.modules.screenCorners && typeof c.modules.screenCorners === "object" && c.modules.screenCorners.enabled !== undefined) {
                    screenCornersEnabled = !!c.modules.screenCorners.enabled;
                }
            }
            if (c.widgets && typeof c.widgets === "object") {
                if (c.widgets.wrap !== undefined) widgetsWrap = !!c.widgets.wrap;
                if (c.widgets.desktop && typeof c.widgets.desktop === "object" && c.widgets.desktop.enabled !== undefined) {
                    widgetsDesktopEnabled = !!c.widgets.desktop.enabled;
                }
                if (c.widgets.desktopItems && typeof c.widgets.desktopItems === "object" && c.widgets.desktopItems.enabled !== undefined) {
                    desktopIconsEnabled = !!c.widgets.desktopItems.enabled;
                }
                if (c.widgets.tab && typeof c.widgets.tab === "object" && c.widgets.tab.enabled !== undefined) {
                    widgetsTabEnabled = !!c.widgets.tab.enabled;
                }
                if (c.widgets.calendar && typeof c.widgets.calendar === "object" && Array.isArray(c.widgets.calendar.sources)) {
                    widgetCalendarSources = c.widgets.calendar.sources;
                }
            }
            if (c.hyprEffects && typeof c.hyprEffects === "object") {
                const he = c.hyprEffects;
                if (he.blurEnabled !== undefined) blurEnabled = !!he.blurEnabled;
                if (typeof he.blurVariant === "number" && Number.isFinite(he.blurVariant)) blurVariant = Math.max(0, Math.min(10, Math.round(he.blurVariant)));
                if (he.blurProportional !== undefined) blurProportional = !!he.blurProportional;
                if (he.blurXray !== undefined) blurXray = !!he.blurXray;
                if (he.blurPopups !== undefined) blurPopups = !!he.blurPopups;
                if (he.wobbleEnabled !== undefined) wobbleEnabled = !!he.wobbleEnabled;
                if (typeof he.wobbleIntensity === "number" && Number.isFinite(he.wobbleIntensity)) wobbleIntensity = Math.max(0.05, Math.min(1.0, he.wobbleIntensity));
                if (he.glowEnabled !== undefined) glowEnabled = !!he.glowEnabled;
                if (he.lockscreenBlur !== undefined) lockscreenBlur = !!he.lockscreenBlur;
                if (he.warpOnMonitorChange !== undefined) warpOnMonitorChange = !!he.warpOnMonitorChange;
            }
            hyprEffectsTimer.restart();
            if (c.nightLight && typeof c.nightLight === "object") {
                if (typeof c.nightLight.temperature === "number" && Number.isFinite(c.nightLight.temperature)) {
                    nightLightTemp = Math.max(1500, Math.min(6500, Math.round(c.nightLight.temperature / 50) * 50));
                }
                if (typeof c.nightLight.gamma === "number" && Number.isFinite(c.nightLight.gamma)) {
                    nightLightGamma = Math.max(40, Math.min(100, Math.round(c.nightLight.gamma / 5) * 5));
                }
            }
            NightLightService.setTemperature(nightLightTemp);
            NightLightService.setGamma(nightLightGamma);
            if (c.hypridle && typeof c.hypridle === "object") {
                const hi = c.hypridle;
                if (hi.enabled !== undefined) hypridleEnabled = !!hi.enabled;
                if (hi.lockBeforeSleep !== undefined) hypridleLockBeforeSleep = !!hi.lockBeforeSleep;
                if (typeof hi.dimTimeout === "number" && Number.isFinite(hi.dimTimeout)) hypridleDimTimeout = Math.max(0, Math.round(hi.dimTimeout));
                if (typeof hi.lockTimeout === "number" && Number.isFinite(hi.lockTimeout)) hypridleLockTimeout = Math.max(0, Math.round(hi.lockTimeout));
                if (typeof hi.dpmsTimeout === "number" && Number.isFinite(hi.dpmsTimeout)) hypridleDpmsTimeout = Math.max(0, Math.round(hi.dpmsTimeout));
                if (typeof hi.suspendTimeout === "number" && Number.isFinite(hi.suspendTimeout)) hypridleSuspendTimeout = Math.max(0, Math.round(hi.suspendTimeout));
            }
            if (!hypridleEnabled) {
                Quickshell.execDetached(["pkill", "-x", "hypridle"]);
            }
            console.log("QS_DEBUG [Config]", "loaded dock=" + dockEnabled, "pinned=" + pinnedApps.length);
        } catch (e) {
            console.warn("[ConfigService] Failed to parse config.json:", e);
        }
    }

    function _saveConfig() {
        const data = {
            uiScale: root.uiScale,
            weatherLocation: root.weatherLocation,
            barMonitors: root.barMonitors,
            seekbar: root.seekbar,
            tray: { pinned: root.trayPinned, hidden: root.trayHidden },
            appearance: { monochromeTray: root.monochromeTray, accentPointer: root.accentPointer, parallax: root.parallax, drawerThemed: root.drawerThemed, glass: root.shellGlass, lockScreen: root.lockLook },
            nightLight: { temperature: root.nightLightTemp, gamma: root.nightLightGamma },
            hypridle: {
                enabled: root.hypridleEnabled,
                lockBeforeSleep: root.hypridleLockBeforeSleep,
                dimTimeout: root.hypridleDimTimeout,
                lockTimeout: root.hypridleLockTimeout,
                dpmsTimeout: root.hypridleDpmsTimeout,
                suspendTimeout: root.hypridleSuspendTimeout
            },
            hyprEffects: {
                blurEnabled: root.blurEnabled,
                blurVariant: root.blurVariant,
                blurProportional: root.blurProportional,
                blurXray: root.blurXray,
                blurPopups: root.blurPopups,
                wobbleEnabled: root.wobbleEnabled,
                wobbleIntensity: root.wobbleIntensity,
                glowEnabled: root.glowEnabled,
                lockscreenBlur: root.lockscreenBlur,
                warpOnMonitorChange: root.warpOnMonitorChange
            },
            dock: {
                enabled: root.dockEnabled,
                iconShape: root.dockIconShape,
                themedIcons: root.dockThemedIcons,
                pinned: root.pinnedApps
            },
            widgets: {
                desktop: { enabled: root.widgetsDesktopEnabled },
                desktopItems: { enabled: root.desktopIconsEnabled },
                tab: { enabled: root.widgetsTabEnabled },
                calendar: { sources: root.widgetCalendarSources }
            },
            modules: {
                desktopWidget: root.showDesktopWidget,
                searchPill: root.showSearchPill,
                assistantPill: root.showAssistantPill,
                mediaPill: root.showMediaPill,
                systemTray: root.showSystemTray,
                today: { enabled: root.todayEnabled },
                notifications: { enabled: root.notificationsEnabled },
                screenCorners: { enabled: root.screenCornersEnabled },
                floatingWindows: root.floatingWindowsEnabled,
                defaultFloating: root.defaultFloating,
                widgets: {
                    enabled: root.widgetsEnabled,
                    pages: root.widgetPages,
                    wrap: root.widgetsWrap
                }
            }
        };
        _pendingWrite = JSON.stringify(data, null, 2) + "\n";
        mkdirProc.running = false;
        mkdirProc.running = true;
    }

    function setUiScale(scale) {
        const clamped = Math.max(0.75, Math.min(1.5, Math.round(scale * 100) / 100));
        if (clamped === uiScale) return;
        uiScale = clamped;
        _saveConfig();
    }

    function setWeatherLocation(loc) {
        const clean = (loc || "").trim();
        weatherLocation = clean;
        _saveConfig();
    }

    function setDockEnabled(enabled) {
        dockEnabled = !!enabled;
        _saveConfig();
    }

    function setDockIconShape(shape) {
        if (shape !== "rounded" && shape !== "circle" && shape !== "squircle") return;
        dockIconShape = shape;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "dockIconShape=" + shape);
    }

    function setShellGlass(value) {
        if (!Number.isFinite(value)) return;
        shellGlass = Math.max(0, Math.min(1, Math.round(value * 100) / 100));
        _saveConfig();
        if (floatingWindowsEnabled) titlebarGlassTimer.restart();
    }

    function setDockThemedIcons(enabled) {
        dockThemedIcons = !!enabled;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "dockThemedIcons=" + dockThemedIcons);
    }

    function setWidgetPages(pages) {
        if (!Array.isArray(pages)) return;
        const clean = [];
        for (let i = 0; i < pages.length; i++) {
            const id = ("" + pages[i]).trim();
            if (id && clean.indexOf(id) === -1) clean.push(id);
        }
        widgetPages = clean;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "widgetPages=" + JSON.stringify(widgetPages));
    }

    function addWidgetPage(id) {
        const cleanId = ("" + (id || "")).trim();
        if (!cleanId) return;
        const next = (widgetPages || []).slice();
        if (next.indexOf(cleanId) !== -1) return;
        next.push(cleanId);
        setWidgetPages(next);
    }

    function removeWidgetPage(id) {
        const cleanId = ("" + (id || "")).trim();
        const next = (widgetPages || []).slice();
        const idx = next.indexOf(cleanId);
        if (idx < 0) return;
        next.splice(idx, 1);
        setWidgetPages(next);
    }

    function moveWidgetPage(fromIdx, toIdx) {
        const next = (widgetPages || []).slice();
        if (fromIdx < 0 || fromIdx >= next.length || toIdx < 0 || toIdx >= next.length || fromIdx === toIdx) return;
        const item = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, item);
        setWidgetPages(next);
    }

    function setModuleFlag(key, enabled) {
        const v = !!enabled;
        if (key === "desktopWidget") showDesktopWidget = v;
        else if (key === "searchPill") showSearchPill = v;
        else if (key === "assistantPill") showAssistantPill = v;
        else if (key === "mediaPill") showMediaPill = v;
        else if (key === "systemTray") showSystemTray = v;
        else if (key === "today") todayEnabled = v;
        else if (key === "notifications") {
            notificationsEnabled = v;
            if (!v) ShellState.closeNotificationsPanel();
        }
        else if (key === "widgets") widgetsEnabled = v;
        else if (key === "widgetsDesktop") widgetsDesktopEnabled = v;
        else if (key === "desktopIcons") desktopIconsEnabled = v;
        else if (key === "widgetsTab") widgetsTabEnabled = v;
        else if (key === "floatingWindows") {
            floatingWindowsEnabled = v;
            Quickshell.execDetached(["python3", root.homeDir + "/.config/quickshell/pixel/scripts/set-floating-windows.py", v ? "on" : "off"]);
        } else if (key === "defaultFloating") {
            defaultFloating = v;
            Quickshell.execDetached(["python3", root.homeDir + "/.config/quickshell/pixel/scripts/set-default-floating.py", v ? "on" : "off"]);
        }
        _saveConfig();
        console.log("QS_DEBUG [Config]", "module=" + key, "enabled=" + v);
    }

    function toggleBarMonitor(name) {
        if (!name) return;
        const next = (barMonitors || []).slice();
        const idx = next.indexOf(name);
        if (idx >= 0) next.splice(idx, 1);
        else next.push(name);
        barMonitors = next;
        _saveConfig();
    }

    function clearBarMonitors() {
        barMonitors = [];
        _saveConfig();
    }

    function resetDefaults() {
        uiScale = 1.0;
        weatherLocation = "";
        barMonitors = [];
        dockEnabled = true;
        dockIconShape = "circle";
        dockThemedIcons = true;
        accentPointer = true;
        seekbar = seekDefaults;
        parallax = true;
        drawerThemed = false;
        lockLook = lockDefaults;
        shellGlass = 0;
        pinnedApps = ["kitty", "firefox", "org.kde.dolphin", "code-oss", "discord"];
        showDesktopWidget = true;
        showSearchPill = true;
        showAssistantPill = true;
        showMediaPill = true;
        monochromeTray = true;
        trayPinned = [];
        trayHidden = [];
        showSystemTray = true;
        todayEnabled = true;
        notificationsEnabled = true;
        blurEnabled = true;
        blurVariant = 0;
        blurProportional = false;
        blurXray = false;
        blurPopups = false;
        wobbleEnabled = false;
        wobbleIntensity = 0.2;
        glowEnabled = false;
        lockscreenBlur = false;
        warpOnMonitorChange = false;
        nightLightTemp = 3000;
        nightLightGamma = 100;
        NightLightService.setTemperature(nightLightTemp);
        NightLightService.setGamma(nightLightGamma);
        hypridleEnabled = true;
        hypridleLockBeforeSleep = true;
        hypridleDimTimeout = 150;
        hypridleLockTimeout = 300;
        hypridleDpmsTimeout = 330;
        hypridleSuspendTimeout = 1800;
        hyprEffectsTimer.restart();
        hypridleTimer.restart();
        _saveConfig();
        console.log("QS_DEBUG [Config]", "resetDefaults");
    }

    function _writeDefault() {
        _saveConfig();
    }

    function _canonicalAppId(appOrId) {
        if (!appOrId) return "";
        const raw = typeof appOrId === "string" ? appOrId : (appOrId.id || appOrId.name || "");
        return ("" + raw).trim().replace(/\.desktop$/i, "");
    }

    function pinnedIndex(appOrId) {
        const key = _canonicalAppId(appOrId).toLowerCase();
        if (!key) return -1;
        const list = pinnedApps || [];
        for (let i = 0; i < list.length; i++) {
            const cur = _canonicalAppId(list[i]).toLowerCase();
            if (cur === key) return i;
        }
        return -1;
    }

    function isPinned(appOrId) {
        return pinnedIndex(appOrId) !== -1;
    }

    function pinApp(appOrId) {
        const id = _canonicalAppId(appOrId);
        if (!id || isPinned(id)) return false;
        const next = (pinnedApps || []).slice();
        if (next.length >= Theme.dockMaxPinned) return false;
        next.push(id);
        pinnedApps = next;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "pinned=" + id, "count=" + pinnedApps.length);
        return true;
    }

    function unpinApp(appOrId) {
        const idx = pinnedIndex(appOrId);
        if (idx < 0) return false;
        const next = (pinnedApps || []).slice();
        const removed = next.splice(idx, 1);
        pinnedApps = next;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "unpinned=" + removed[0], "count=" + pinnedApps.length);
        return true;
    }

    function togglePin(appOrId) {
        if (isPinned(appOrId)) return unpinApp(appOrId);
        return pinApp(appOrId);
    }

    function movePinnedApp(fromIndex, toIndex) {
        const list = (pinnedApps || []).slice();
        if (fromIndex < 0 || fromIndex >= list.length || toIndex < 0 || toIndex >= list.length || fromIndex === toIndex) return false;
        const item = list.splice(fromIndex, 1)[0];
        list.splice(toIndex, 0, item);
        pinnedApps = list;
        _saveConfig();
        console.log("QS_DEBUG [Config]", "moved=" + item, "to=" + toIndex);
        return true;
    }

    property string _pendingWrite: ""

    function _rgbaHex(c, alpha) {
        const comp = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0");
        return "rgba(" + comp(c.r) + comp(c.g) + comp(c.b) + comp(alpha) + ")";
    }

    Timer {
        id: titlebarGlassTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (!root.floatingWindowsEnabled) return;
            const alpha = 1.0 - root.shellGlass * 0.34;
            Quickshell.execDetached([
                "hyprctl", "eval",
                "hl.config({ plugin = { hyprbars = { bar_blur = " + (root.shellGlass > 0 ? "true" : "false")
                + ", bar_color = '" + root._rgbaHex(Theme.surfaceContainer, alpha)
                + "', bar_color_inactive = '" + root._rgbaHex(Theme.surface, alpha)
                + "' } } })"
            ]);
        }
    }

    Timer {
        id: hyprEffectsTimer
        interval: 120
        repeat: false
        onTriggered: {
            const b = v => v ? "true" : "false";
            const lua = "hl.config({ decoration = { "
                + "blur = { enabled = " + b(root.blurEnabled)
                + ", variant = " + root.blurVariant
                + ", proportional = " + b(root.blurProportional)
                + ", xray = " + b(root.blurXray)
                + ", popups = " + b(root.blurPopups) + " }, "
                + "wobble = { enabled = " + b(root.wobbleEnabled)
                + ", intensity = " + root.wobbleIntensity.toFixed(2) + " }, "
                + "glow = { enabled = " + b(root.glowEnabled)
                + ", color = '" + root._rgbaHex(Theme.primary, 0.72) + "'"
                + ", color_inactive = '" + root._rgbaHex(Theme.outlineVariant, 0.25) + "' } "
                + "}, misc = { session_lock_blur = " + b(root.lockscreenBlur) + " }"
                + ", cursor = { warp_on_monitor_change = " + (root.warpOnMonitorChange ? "1" : "-1") + " } })";
            Quickshell.execDetached(["hyprctl", "eval", lua]);
        }
    }

    Connections {
        target: Theme
        function onPrimaryChanged() {
            if (root.glowEnabled) hyprEffectsTimer.restart();
        }
    }

    function _buildHypridleConf() {
        const lines = [
            "general {",
            "    lock_cmd = qs ipc -p \"$HOME/.config/quickshell/shell.qml\" call lock lock"
        ];
        if (root.hypridleLockBeforeSleep) {
            lines.push("    before_sleep_cmd = loginctl lock-session");
        }
        lines.push("    after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'");
        lines.push("}");

        if (root.hypridleDimTimeout > 0) {
            lines.push("");
            lines.push("listener {");
            lines.push("    timeout = " + root.hypridleDimTimeout);
            lines.push("    on-timeout = brightnessctl -s set 10");
            lines.push("    on-resume = brightnessctl -r");
            lines.push("}");
        }
        if (root.hypridleLockTimeout > 0) {
            lines.push("");
            lines.push("listener {");
            lines.push("    timeout = " + root.hypridleLockTimeout);
            lines.push("    on-timeout = loginctl lock-session");
            lines.push("}");
        }
        if (root.hypridleDpmsTimeout > 0) {
            lines.push("");
            lines.push("listener {");
            lines.push("    timeout = " + root.hypridleDpmsTimeout);
            lines.push("    on-timeout = hyprctl dispatch 'hl.dsp.dpms({action = \"off\"})'");
            lines.push("    on-resume = hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'");
            lines.push("}");
        }
        if (root.hypridleSuspendTimeout > 0) {
            lines.push("");
            lines.push("listener {");
            lines.push("    timeout = " + root.hypridleSuspendTimeout);
            lines.push("    on-timeout = systemctl suspend");
            lines.push("}");
        }
        return lines.join("\n") + "\n";
    }

    Timer {
        id: hypridleTimer
        interval: 220
        repeat: false
        onTriggered: {
            hypridleApplyProc.running = false;
            hypridleApplyProc.command = [
                "python3", "-c",
                "import pathlib, subprocess, sys, time\n"
                + "p = pathlib.Path(sys.argv[1])\n"
                + "p.parent.mkdir(parents=True, exist_ok=True)\n"
                + "p.write_text(sys.argv[2])\n"
                + "subprocess.run(['pkill', '-x', 'hypridle'], stderr=subprocess.DEVNULL)\n"
                + "if sys.argv[3] == '1':\n"
                + "    time.sleep(0.12)\n"
                + "    subprocess.run(['hyprctl', 'dispatch', 'hl.dsp.exec_cmd(\"hypridle\")'], stdout=subprocess.DEVNULL)\n",
                root.hypridleConfPath,
                root._buildHypridleConf(),
                root.hypridleEnabled ? "1" : "0"
            ];
            hypridleApplyProc.running = true;
        }
    }

    Process {
        id: hypridleApplyProc
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.configDir]
        onExited: (code, status) => {
            if (code === 0 && root._pendingWrite !== "") {
                configFile.setText(root._pendingWrite);
                root._pendingWrite = "";
            }
        }
    }

    FileView {
        id: configFile
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._applyJson(text())
        onLoadFailed: err => {
            root._writeDefault();
        }
    }
}
