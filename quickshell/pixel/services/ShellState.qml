pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Active exclusive panel: "", "quickSettings", "launcher"
    property string activePanel: ""
    // Quick Settings subview: "main", "wifi", "bluetooth", "audio", "notifications"
    property string quickSettingsPage: "main"
    property string targetScreenName: ""
    property bool todayPanelShown: false
    property bool notificationsOpen: false
    property bool desktopWidgetEditMode: false
    property string desktopEditScreen: ""
    property string desktopSelectedWidgetId: ""
    property string widgetMenuId: ""
    property real widgetMenuX: 0
    property real widgetMenuY: 0
    property string widgetMenuScreen: ""
    property string widgetSettingsId: ""

    onActivePanelChanged: {
        if (activePanel !== "" && activePanel !== "quickSettings") {
            notificationsOpen = false;
        }
        if (activePanel !== "") {
            widgetMenuId = "";
            widgetSettingsId = "";
            desktopWidgetEditMode = false;
        }
        console.log("QS_DEBUG [ShellState]", "activePanel=" + (activePanel || "none"), "qsPage=" + quickSettingsPage);
    }
    onNotificationsOpenChanged: console.log("QS_DEBUG [ShellState]", "notificationsOpen=" + notificationsOpen)
    onQuickSettingsPageChanged: console.log("QS_DEBUG [ShellState]", "qsPage=" + quickSettingsPage)

    function toggleQuickSettings(page, screenName) {
        const targetPage = page || "main";
        if (screenName) targetScreenName = screenName;
        if (activePanel === "quickSettings" && quickSettingsPage === targetPage) {
            activePanel = "";
            quickSettingsPage = "main";
        } else {
            if (notificationsOpen && !canCoexistCenterAndRight(targetScreenName)) {
                notificationsOpen = false;
            }
            quickSettingsPage = targetPage;
            activePanel = "quickSettings";
        }
    }

    function openQuickSettingsPage(page) {
        quickSettingsPage = page || "main";
        if (activePanel !== "quickSettings") {
            activePanel = "quickSettings";
        }
    }

    function openNotifications(screenName) {
        toggleNotificationsPanel(screenName);
    }

    function _screenWidthFor(screenName) {
        const screens = Quickshell.screens || [];
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && (!screenName || screens[i].name === screenName)) {
                return screens[i].width || 1920;
            }
        }
        return 1920;
    }

    function canCoexistCenterAndRight(screenName) {
        const sw = _screenWidthFor(screenName);
        const centerRightEdge = sw / 2 + Theme.notificationPanelWidth / 2;
        const rightLeftEdge = sw - Theme.barOuterMargin - Theme.qsPanelWidth;
        return (centerRightEdge + Theme.spaceMd) <= rightLeftEdge;
    }

    function toggleNotificationsPanel(screenName) {
        if (!ConfigService.notificationsEnabled) return;
        if (screenName) targetScreenName = screenName;
        if (notificationsOpen) {
            notificationsOpen = false;
        } else {
            if (activePanel !== "quickSettings" || !canCoexistCenterAndRight(targetScreenName)) {
                activePanel = "";
            }
            notificationsOpen = true;
        }
    }

    function openNotificationsPanel(screenName) {
        if (!ConfigService.notificationsEnabled) return;
        if (screenName) targetScreenName = screenName;
        if (activePanel !== "quickSettings" || !canCoexistCenterAndRight(targetScreenName)) {
            activePanel = "";
        }
        notificationsOpen = true;
    }

    function closeNotificationsPanel() {
        notificationsOpen = false;
    }

    function toggleLauncher(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "launcher") ? "" : "launcher";
    }

    function toggleAppDrawer(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "appDrawer") ? "" : "appDrawer";
    }

    function openAppDrawer(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "appDrawer";
    }

    function toggleLauncherInline(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "launcherInline") ? "" : "launcherInline";
    }

    function toggleWallpaper(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "wallpaper") ? "" : "wallpaper";
    }

    function toggleAssistant(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "assistant") ? "" : "assistant";
    }

    function openAssistant(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "assistant";
    }

    function toggleSystemMenu(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "systemMenu") ? "" : "systemMenu";
    }

    function openSystemMenu(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "systemMenu";
    }

    function toggleSettings(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "settings") ? "" : "settings";
    }

    signal settingsTabRequested(string tab)
    function openSettingsTab(tab) {
        settingsTabRequested(tab);
        openSettings();
    }

    function openSettings(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "settings";
    }

    function toggleToday(screenName) {
        if (!ConfigService.todayEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "today") ? "" : "today";
    }

    function openToday(screenName) {
        if (!ConfigService.todayEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = "today";
    }

    function toggleLiveWidgets(screenName) {
        if (!ConfigService.widgetsEnabled || !ConfigService.widgetsTabEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "liveWidgets") ? "" : "liveWidgets";
    }

    function openLiveWidgets(screenName) {
        if (!ConfigService.widgetsEnabled || !ConfigService.widgetsTabEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = "liveWidgets";
    }

    function toggleWidgetGallery(screenName) {
        if (!ConfigService.widgetsEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "widgetGallery") ? "" : "widgetGallery";
    }

    function openWidgetGallery(screenName) {
        if (!ConfigService.widgetsEnabled) return;
        if (screenName) targetScreenName = screenName;
        activePanel = "widgetGallery";
    }

    function toggleDesktopEdit(screenName, widgetId) {
        if (!ConfigService.widgetsEnabled || !ConfigService.widgetsDesktopEnabled) return;
        if (desktopWidgetEditMode && !widgetId) {
            desktopWidgetEditMode = false;
            desktopSelectedWidgetId = "";
            return;
        }
        activePanel = "";
        notificationsOpen = false;
        widgetMenuId = "";
        desktopEditScreen = screenName || targetScreenName || "";
        desktopSelectedWidgetId = widgetId || "";
        desktopWidgetEditMode = true;
    }

    function setDesktopEdit(active, screenName, widgetId) {
        if (!ConfigService.widgetsEnabled || !ConfigService.widgetsDesktopEnabled) {
            desktopWidgetEditMode = false;
            desktopSelectedWidgetId = "";
            return;
        }
        if (active) {
            activePanel = "";
            notificationsOpen = false;
            widgetMenuId = "";
            desktopEditScreen = screenName || targetScreenName || "";
            desktopSelectedWidgetId = widgetId || "";
            desktopWidgetEditMode = true;
        } else {
            desktopWidgetEditMode = false;
            desktopSelectedWidgetId = "";
        }
    }

    function openWidgetMenu(id, screenName, x, y) {
        widgetMenuId = id || "";
        widgetMenuScreen = screenName || "";
        widgetMenuX = x || 0;
        widgetMenuY = y || 0;
    }

    function closeWidgetMenu() {
        widgetMenuId = "";
    }

    function openWidgetSettings(id) {
        widgetMenuId = "";
        widgetSettingsId = id || "";
    }

    function closeWidgetSettings() {
        widgetSettingsId = "";
    }

    function toggleClipboard(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "clipboard") ? "" : "clipboard";
    }

    function openClipboard(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "clipboard";
    }

    function toggleEmojis(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "emojis") ? "" : "emojis";
    }

    function openEmojis(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "emojis";
    }

    function toggleScreenshot(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "screenshot") ? "" : "screenshot";
    }

    function openScreenshot(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "screenshot";
    }

    function toggleMediaPlayer(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "mediaPlayer") ? "" : "mediaPlayer";
    }

    function openMediaPlayer(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "mediaPlayer";
    }

    function toggleOverview(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = (activePanel === "overview") ? "" : "overview";
    }

    function openOverview(screenName) {
        if (screenName) targetScreenName = screenName;
        activePanel = "overview";
    }

    function closePanel() {
        activePanel = "";
        quickSettingsPage = "main";
        notificationsOpen = false;
        widgetMenuId = "";
        widgetSettingsId = "";
        desktopWidgetEditMode = false;
        desktopSelectedWidgetId = "";
    }

    signal widgetNextRequested()
    signal widgetPrevRequested()

    function widgetNext() {
        widgetNextRequested();
    }

    function widgetPrev() {
        widgetPrevRequested();
    }
}
