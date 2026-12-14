import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Wayland
import "../theme"
import "../primitives"

PanelWindow {
    id: root
    property string imagePath: ""
    property bool shown: false
    readonly property bool compact: fold >= 0.999 && shown && !fadeOut.running
    property real fold: 0
    property real reveal: 0
    property string feedback: "Screenshot saved"
    function show(path) {
        shrink.stop();
        fadeOut.stop();
        expiry.stop();
        fold = 0;
        reveal = 1;
        imagePath = path;
        feedback = "Screenshot saved";
        shown = true;
        settle.restart();
        expiry.restart();
    }
    function dismiss() {
        if (!shown || fadeOut.running) return;
        expiry.stop();
        settle.stop();
        shrink.stop();
        fadeOut.restart();
    }

    function updateExpiry() {
        if (!shown || fadeOut.running) return;
        if (cardHover.hovered || deleteProc.running) expiry.stop();
        else expiry.restart();
    }

    Timer { id: expiry; interval: 3000; onTriggered: root.dismiss() }
    visible: shown
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "pixel-screenshot-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: card }
    Timer { id: settle; interval: 48; onTriggered: shrink.restart() }
    NumberAnimation { id: shrink; target: root; property: "fold"; from: 0; to: 1; duration: 420; easing.type: Easing.InOutCubic }
    SequentialAnimation {
        id: fadeOut
        NumberAnimation { target: root; property: "reveal"; to: 0; duration: 160; easing.type: Easing.OutCubic }
        ScriptAction { script: { root.shown = false; root.imagePath = ""; } }
    }
    Process {
        id: copyProc
        property string copyingPath: ""
        onExited: (code, status) => {
            if (root.imagePath !== copyingPath) return;
            root.feedback = code === 0 ? "Copied to clipboard" : "Copy failed";
            root.updateExpiry();
        }
    }
    Process {
        id: deleteProc
        onRunningChanged: root.updateExpiry()
        property string deletingPath: ""
        onExited: (code, status) => {
            if (root.imagePath !== deletingPath) return;
            if (code === 0) root.dismiss();
            else root.feedback = "Could not delete screenshot";
        }
    }
    Rectangle {
        id: card
        readonly property real compactWidth: Math.min(Theme.dp(304), root.width - Theme.spaceMd * 2)
        readonly property real compactHeight: Math.min(Theme.dp(238), root.height - Theme.assistantBottomMargin - Theme.spaceMd)
        readonly property real startWidth: root.width - Theme.spaceXl * 4
        readonly property real startHeight: root.height - Theme.spaceXl * 4
        x: Theme.spaceXl * 2 * (1 - root.fold) + Theme.spaceMd * root.fold
        y: Theme.spaceXl * 2 * (1 - root.fold) + (root.height - compactHeight - Theme.assistantBottomMargin) * root.fold
           + Theme.dp(14) * (1 - root.reveal)
        width: startWidth + (compactWidth - startWidth) * root.fold
        height: startHeight + (compactHeight - startHeight) * root.fold
        radius: Theme.dp(12) + Theme.dp(16) * root.fold
        opacity: root.reveal
        color: Theme.islandCardFill
        border.width: Theme.borderOutline
        border.color: Theme.islandEdge

        HoverHandler {
            id: cardHover
            enabled: root.compact
            onHoveredChanged: root.updateExpiry()
        }
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Theme.spaceLg
            anchors.rightMargin: Theme.spaceSm
            anchors.topMargin: Theme.spaceSm
            spacing: Theme.spaceSm
            opacity: actions.opacity
            enabled: root.compact
            Icon {
                name: root.feedback.includes("failed") || root.feedback.startsWith("Could") ? "error" : "check_circle"
                size: Theme.iconMd
                filled: true
                iconColor: name === "error" ? Theme.error : Theme.primary
            }
            Text {
                Layout.fillWidth: true
                text: root.feedback
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }
            Rectangle {
                implicitWidth: Theme.dp(32)
                implicitHeight: implicitWidth
                radius: width / 2
                color: closeMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.colorTransparent
                Accessible.name: "Dismiss screenshot"
                Accessible.role: Accessible.Button
                Icon { anchors.centerIn: parent; name: "close"; size: Theme.iconSm; iconColor: Theme.onSurfaceVariant }
                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dismiss()
                }
            }
        }
        ClippingRectangle {
            id: frame
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            anchors.topMargin: Theme.spaceMd + Theme.dp(34) * root.fold
            height: parent.height - Theme.spaceMd * 2 - Theme.dp(80) * root.fold
            radius: Theme.radiusArt
            color: Theme.surfaceContainer
            Image {
                anchors.fill: parent
                source: root.imagePath ? "file://" + root.imagePath.split("/").map(part => encodeURIComponent(part)).join("/") : ""
                fillMode: Image.PreserveAspectFit
                sourceSize: Qt.size(root.width, root.height)
                cache: false
                mipmap: true
            }
        }
        RowLayout {
            id: actions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spaceMd
            spacing: Theme.spaceSm
            enabled: root.compact
            opacity: Math.max(0, (root.fold - 0.80) / 0.20)
            Pill {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "content_copy"
                label: "Copy"
                enabled: !copyProc.running && !deleteProc.running
                fillColor: Theme.primary
                contentColor: Theme.onPrimary
                onClicked: {
                    copyProc.copyingPath = root.imagePath;
                    copyProc.command = ["sh", "-c", "wl-copy --type image/png < \"$1\"", "_", root.imagePath];
                    copyProc.running = true;
                }
            }
            Pill {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "draw"
                label: "Edit"
                enabled: !deleteProc.running
                onClicked: { Quickshell.execDetached(["swappy", "-f", root.imagePath]); root.dismiss(); }
            }
            Pill {
                Layout.preferredWidth: Theme.pillMinHeight
                icon: "delete"
                Accessible.name: "Delete screenshot"
                contentColor: Theme.error
                fillColor: Theme.surfaceContainerHighest
                enabled: !deleteProc.running
                onClicked: {
                    deleteProc.deletingPath = root.imagePath;
                    deleteProc.command = ["rm", "--", root.imagePath];
                    deleteProc.running = true;
                }
            }
        }
    }
}
