import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"
import "../services"

RowLayout {
    id: root

    property string title: ""
    property bool backEnabled: true
    default property alias trailing: trailingSlot.data

    signal backClicked()

    function focusBack() { backBtn.forceActiveFocus(); }

    Layout.fillWidth: true
    spacing: Theme.spaceSm

    // Top-left circular Back button
    Rectangle {
        id: backBtn
        width: Theme.smallBtnSize
        height: Theme.smallBtnSize
        radius: height / 2
        color: Theme.surfaceContainerHighest
        activeFocusOnTab: root.backEnabled || activeFocus

        Keys.onReturnPressed: event => {
            if (!root.backEnabled) return;
            event.accepted = true;
            root.backClicked();
        }
        Keys.onSpacePressed: event => {
            if (!root.backEnabled) return;
            event.accepted = true;
            root.backClicked();
        }

        StateLayer {
            radius: backBtn.radius
            hovered: backMouse.containsMouse
            pressed: backMouse.pressed
            focused: backBtn.activeFocus
            enabled: root.backEnabled
        }

        Icon {
            anchors.centerIn: parent
            name: "arrow_back"
            size: Theme.iconMd
            iconColor: Theme.onSurface
        }

        MouseArea {
            id: backMouse
            anchors.fill: parent
            enabled: root.backEnabled
            hoverEnabled: enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.backClicked()
        }
    }

    Text {
        Layout.fillWidth: true
        text: root.title
        color: Theme.onSurface
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontTitle
        font.weight: Theme.weightMedium
        elide: Text.ElideRight
    }

    RowLayout {
        id: trailingSlot
        spacing: Theme.spaceXs
    }
}
