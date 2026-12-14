import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../primitives"

PanelWindow {
    id: root
    property string imagePath: ""
    property bool shown: false
    property bool compact: false
    property real fold: 0
    property real reveal: 0
    property string feedback: "Screenshot saved"
    function show(path) {
        shrink.stop();
        fadeOut.stop();
        shown = false;
        compact = false;
        fold = 0;
        reveal = 1;
        imagePath = path;
        feedback = "Screenshot saved";
        shown = true;
        settle.restart();
    }
    function dismiss() { settle.stop(); fadeOut.restart(); }
    visible: shown
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "pixel-screenshot-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: card }
    Timer { id: settle; interval: 80; onTriggered: { root.compact = true; shrink.restart(); } }
    NumberAnimation { id: shrink; target: root; property: "fold"; from: 0; to: 1; duration: 520; easing.type: Easing.InOutCubic }
    SequentialAnimation {
        id: fadeOut
        NumberAnimation { target: root; property: "reveal"; to: 0; duration: 160; easing.type: Easing.OutCubic }
        ScriptAction { script: root.shown = false }
    }
    Process {
        id: copyProc
        onExited: (code, status) => root.feedback = code === 0 ? "Copied to clipboard" : "Copy failed"
    }
    Process {
        id: deleteProc
        property string deletingPath: ""
        onExited: (code, status) => {
            if (root.imagePath !== deletingPath) return;
            if (code === 0) root.dismiss();
            else root.feedback = "Could not delete screenshot";
        }
    }
    Rectangle {
        id: card
        readonly property real compactWidth: Math.min(Theme.dp(320), root.width - Theme.spaceXl * 2)
        readonly property real startWidth: root.width - Theme.spaceXl * 4
        readonly property real startHeight: root.height - Theme.spaceXl * 4
        x: Theme.spaceXl * (2 - root.fold)
        y: Theme.spaceXl * 2 + (root.height - Theme.dp(238) - Theme.dp(94) - Theme.spaceXl * 2) * root.fold
        width: startWidth + (compactWidth - startWidth) * root.fold
        height: startHeight + (Theme.dp(238) - startHeight) * root.fold
        radius: Theme.dp(12) + Theme.dp(10) * root.fold
        opacity: root.reveal
        color: Theme.surfaceContainer
        border.width: Theme.dp(1)
        border.color: Theme.primary
        clip: true
        Image {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spaceSm
            height: parent.height - (Theme.spaceLg + (Theme.dp(88) - Theme.spaceLg) * root.fold)
            source: root.imagePath ? "file://" + root.imagePath : ""
            fillMode: Image.PreserveAspectFit
            sourceSize.width: root.width
        }
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.dp(12)
            spacing: Theme.spaceSm
            visible: opacity > 0
            enabled: root.fold > 0.98
            opacity: Math.max(0, (root.fold - 0.80) / 0.20)
            Text { text: root.feedback; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.dp(12) }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXs
                Pill {
                    icon: "content_copy"; label: "Copy"
                    onClicked: {
                        copyProc.command = ["sh", "-c", "wl-copy --type image/png < \"$1\"", "_", root.imagePath];
                        copyProc.running = true;
                    }
                }
                Pill {
                    icon: "draw"; label: "Edit"
                    onClicked: { Quickshell.execDetached(["swappy", "-f", root.imagePath]); root.dismiss(); }
                }
                Pill {
                    icon: "delete"; contentColor: Theme.onErrorContainer; fillColor: Theme.errorContainer
                    onClicked: {
                        deleteProc.deletingPath = root.imagePath;
                        deleteProc.command = ["rm", "--", root.imagePath];
                        deleteProc.running = true;
                    }
                }
                Pill { icon: "close"; onClicked: root.dismiss() }
            }
        }
    }
}
