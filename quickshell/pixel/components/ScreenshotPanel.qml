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

    readonly property bool isOpen: ShellState.activePanel === "screenshot"
    property bool panelShown: false
    property bool animOpen: false
    property int delayIndex: 0
    readonly property var delayOptions: [0, 3, 5, 10]
    readonly property int currentDelay: delayOptions[delayIndex]
    readonly property string scriptPath: (Quickshell.env("HOME") || "/home/aran") + "/.config/quickshell/scripts/screenshot.sh"

    property string captureMode: "region"
    property bool includeCursor: false
    property bool busy: false
    property string lastPath: ""
    property string message: "Choose an area, window, display, or the entire desktop."

    ScreenshotPreview { id: capturePreview; screen: root.screen }

    IpcHandler {
        target: "screenshot"
        function toolbar(): void { ShellState.toggleScreenshot(); }
        function toggle(): void { ShellState.toggleScreenshot(); }
        function open(): void { ShellState.openScreenshot(); }
        function close(): void { ShellState.closePanel(); capturePreview.dismiss(); }
        function snipRegion(): void { root.capture("region"); }
        function snipWindow(): void { root.capture("window"); }
        function cancelled(): void {
            root.busy = false;
            root.message = "Capture cancelled.";
        }
        function failed(reason: string): void {
            root.busy = false;
            root.message = "Capture failed · " + reason;
            Quickshell.execDetached(["notify-send", "-a", "Screenshot", "Capture failed", reason]);
        }
        function preview(path: string): void {
            root.busy = false;
            root.lastPath = path;
            root.message = "Saved to Pictures/Screenshots";
            capturePreview.show(path);
        }
    }
    IpcHandler {
        target: "tools"
        function ocr(): void { ToolsService.runOcr(); }
        function colorpicker(): void { ToolsService.runColorPicker(); }
        function qr(): void { ToolsService.runQrScan(); }
        function record(): void { ToolsService.toggleRecord(true); }
    }
    Process {
        id: captureProcess
        onExited: (code, status) => {
            if (root.busy) {
                root.busy = false;
                root.message = code === 0 ? "Capture finished." : "Capture failed. Check grim and slurp are available.";
                ShellState.openScreenshot();
            }
        }
    }
    Process {
        id: copyProcess
        command: ["sh", "-c", "wl-copy --type image/png < \"$1\"", "_", root.lastPath]
        onExited: (code, status) => root.message = code === 0 ? "Image copied to clipboard" : "Could not copy image"
    }
    function capture(mode) {
        if (busy) return;
        busy = true;
        capturePreview.dismiss();
        ShellState.closePanel();
        captureProcess.command = [root.scriptPath, mode, String(currentDelay), String(includeCursor), root.screen ? root.screen.name : ""];
        captureProcess.running = true;
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            panelShown = true;
            animOpen = true;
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
    WlrLayershell.namespace: "pixel-screenshot"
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

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.assistantBottomMargin
        width: toolbar.implicitWidth + Theme.spaceLg * 2
        height: toolbar.implicitHeight + Theme.spaceMd * 2
        radius: height / 2
        color: Theme.surfaceContainer
        border.width: Theme.borderOutline
        border.color: Theme.glassBorder
        scale: root.animOpen ? 1 : Theme.panelEnterScale
        opacity: root.animOpen ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter } }
        Behavior on opacity { NumberAnimation { duration: Theme.durationPanel } }
        MouseArea { anchors.fill: parent }
        RowLayout {
            id: toolbar
            anchors.centerIn: parent
            spacing: Theme.spaceSm
            Pill { icon: "crop_free"; label: "Snip"; fillColor: Theme.primary; contentColor: Theme.onPrimary; onClicked: root.capture("region") }
            Pill { icon: "web_asset"; label: "Window"; onClicked: root.capture("window") }
            Pill { icon: "fullscreen"; label: "Fullscreen"; onClicked: root.capture("fullscreen") }
            Rectangle { width: 1; height: Theme.dp(24); color: Theme.glassDivider }
            Pill { icon: "close"; onClicked: ShellState.closePanel() }
        }
        FocusScope {
            focus: root.isOpen
            Keys.onEscapePressed: ShellState.closePanel()
        }
    }
}
