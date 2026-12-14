pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import ".."
import "../../../theme"
import "../../../primitives"

WidgetBase {
    id: root
    readonly property string path: (config.folder ?? "~/Pictures/Wallpapers").trim().replace(/^~(?=\/)/, Quickshell.env("HOME"))
    readonly property bool preview: instanceId.startsWith("preview_") || instanceId.startsWith("detail_")
    readonly property bool awake: activeVisible && !fullscreenCovered
    readonly property bool ready: firstPhoto.status === Image.Ready || nextPhoto.status === Image.Ready
    property int current: 0
    property int skipped: 0
    property bool second: false
    property bool failed: false
    property string folderUrl: ""

    function resetFolder() {
        current = 0;
        skipped = 0;
        failed = false;
        firstPhoto.source = "";
        nextPhoto.source = "";
        folderUrl = path.startsWith("/") ? "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/") : "";
    }

    function next() {
        if (photos.count < 2) return;
        current = (current + 1) % photos.count;
        change.restart();
    }

    onPathChanged: debounce.restart()
    Component.onCompleted: debounce.restart()
    onAwakeChanged: if (awake) change.restart()
    Timer {
        id: debounce
        interval: 350
        onTriggered: root.resetFolder()
    }
    FolderListModel {
        id: photos
        folder: root.folderUrl
        showDirs: false
        showHidden: false
        caseSensitive: false
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif"]
        onStatusChanged: if (status === FolderListModel.Ready) change.restart()
        onCountChanged: {
            root.failed = false;
            if (root.current >= count) root.current = 0;
            root.skipped = 0;
            change.restart();
        }
    }
    Timer {
        id: change
        interval: 50
        onTriggered: {
            if (!root.awake || debounce.running || !root.folderUrl || !photos.count || photos.status !== FolderListModel.Ready) return;
            const url = photos.get(root.current, "fileUrl");
            if (!url) return;
            const active = root.second ? nextPhoto : firstPhoto;
            if (active.status === Image.Ready && active.source.toString() === url.toString()) return;
            const target = root.second ? firstPhoto : nextPhoto;
            target.source = "";
            target.source = url;
        }
    }
    Timer {
        id: rotate
        running: root.awake && !root.preview && !root.editMode && !root.failed && photos.count > 1
        interval: root.config.interval === "30 sec" ? 30000 : root.config.interval === "1 hour" ? 3600000 : 300000
        repeat: true
        onTriggered: root.next()
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        padding: 0
        transparent: !root.showBackground
        tone: root.tone
        ClippingRectangle {
            id: frame
            anchors.fill: parent
            radius: Theme.dp(28)
            visible: GraphicsInfo.api !== GraphicsInfo.Software
            color: Theme.colorTransparent
        }
        Item {
            id: slides
            parent: frame.visible ? frame.contentItem : card
            anchors.fill: parent
            visible: root.folderUrl !== "" && photos.count > 0 && !root.failed
            Photo { id: firstPhoto }
            Photo {
                id: nextPhoto
                opacity: root.second ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter } }
            }
        }
        Column {
            visible: !slides.visible || !root.ready
            anchors.centerIn: parent
            width: parent.width - Theme.spaceLg * 2
            spacing: Theme.spaceSm
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "photo_library"; size: Theme.iconLg; iconColor: card.accentBg }
            Text {
                width: parent.width
                text: root.failed ? "No readable photos"
                    : debounce.running || slides.visible || photos.status === FolderListModel.Loading ? "Loading photos…"
                    : "Choose a photo folder in widget settings"
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: card.fgColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: photos.count > 1 && !root.editMode && !root.preview
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.next();
                if (rotate.running) rotate.restart();
            }
        }
    }

    component Photo: Image {
        anchors.fill: parent
        sourceSize: Qt.size(800, 800)
        asynchronous: true
        autoTransform: true
        fillMode: Image.PreserveAspectCrop
        clip: true
        onStatusChanged: {
            if (status === Image.Ready) {
                root.second = this === nextPhoto;
                root.skipped = 0;
                root.failed = false;
            } else if (status === Image.Error) {
                root.skipped++;
                if (root.skipped >= photos.count) root.failed = true;
                else root.next();
            }
        }
    }
}
