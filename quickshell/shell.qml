//@ pragma UseQApplication
//@ pragma Env QSG_RENDER_LOOP=threaded

import Quickshell
import Quickshell.Io
import "pixel/components"
import "pixel/services"
import "pixel/modules/notifications"
import "pixel/modules/widgets"

ShellRoot {
    DesktopWidget {}
    TopBar {}
    QuickSettingsPanel {}
    NotificationOsdToast {}
    ChargingPulse {}
    LauncherPill {}
    AppDrawer {}
    WallpaperPicker {}
    AssistantPanel { objectName: "connectedAssistant" }
    SystemMenuPanel {}
    SettingsPanel {}
    TodayCard {}
    NotificationPanel {}
    WidgetsTabPanel {}
    WidgetsDesktopLayer {}
    WidgetGallery {}
    WidgetContextMenu {}
    MediaPlayerPanel {}
    ClipboardPanel {}
    EmojiPickerPanel {}
    ScreenshotPanel {}
    PolkitPanel {}
    LockScreenPanel {}
    ScreenCorners {}
    OverviewPanel {}

    IpcHandler {
        target: "nightlight"
        function toggle(): void { NightLightService.toggle(); }
    }

    IpcHandler {
        target: "powerprofile"
        function cycle(): void { PowerProfileService.cycle(); }
        function set(p: string): void { PowerProfileService.setProfile(p); }
    }
}


