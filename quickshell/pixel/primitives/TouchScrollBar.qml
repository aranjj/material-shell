import QtQuick
import "../theme"

Item {
    id: root

    required property Flickable target
    property real minHandleHeight: Theme.dp(36)
    property real railWidth: Theme.dp(4)
    property real activeRailWidth: Theme.dp(6)

    implicitWidth: Theme.dp(18)
    z: 10
    visible: Boolean(target) && target.contentHeight > target.height + Theme.dp(2)

    readonly property real maxScroll: target ? Math.max(0, target.contentHeight - target.height) : 0
    readonly property bool active: scrollMouse.pressed || scrollMouse.containsMouse

    function scrollTo(handleY) {
        if (!target || maxScroll <= 0) return;
        const travel = Math.max(1, rail.height - scrollHandle.height);
        target.contentY = maxScroll * Math.max(0, Math.min(1, handleY / travel));
    }

    Rectangle {
        id: rail
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.active ? root.activeRailWidth : root.railWidth
        radius: width / 2
        color: Theme.outlineVariant
        opacity: root.active ? 0.52 : 0.32

        Behavior on width { NumberAnimation { duration: Theme.durationState } }
        Behavior on opacity { NumberAnimation { duration: Theme.durationState } }
    }

    Rectangle {
        id: scrollHandle
        x: rail.x
        y: root.target && root.maxScroll > 0
            ? (rail.height - height) * Math.max(0, Math.min(1, root.target.contentY / root.maxScroll))
            : 0
        width: rail.width
        height: root.target
            ? Math.min(rail.height, Math.max(root.minHandleHeight, rail.height * root.target.height / Math.max(1, root.target.contentHeight)))
            : root.minHandleHeight
        radius: width / 2
        color: scrollMouse.pressed ? Theme.primary : (scrollMouse.containsMouse ? Theme.onSurface : Theme.onSurfaceVariant)
        opacity: scrollMouse.pressed ? 0.95 : (scrollMouse.containsMouse ? 0.85 : (root.target && root.target.moving ? 0.72 : 0.52))

        Behavior on opacity { NumberAnimation { duration: Theme.durationState } }
        Behavior on color { ColorAnimation { duration: Theme.durationState } }
    }

    MouseArea {
        id: scrollMouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property real grabOffset: 0

        onPressed: mouse => {
            const onHandle = mouse.y >= scrollHandle.y && mouse.y <= scrollHandle.y + scrollHandle.height;
            grabOffset = onHandle ? mouse.y - scrollHandle.y : scrollHandle.height / 2;
            root.scrollTo(mouse.y - grabOffset);
        }

        onPositionChanged: mouse => {
            if (pressed) root.scrollTo(mouse.y - grabOffset);
        }
    }
}
