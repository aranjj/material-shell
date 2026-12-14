import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root

    property string label: ""
    property string icon: ""
    property bool selected: false
    property bool enabled: true

    signal clicked()

    implicitWidth: chipRow.implicitWidth + Theme.spaceMd * 2
    implicitHeight: Theme.chipHeight
    radius: selected ? Theme.radiusChipActive : (height / 2)
    color: selected ? Theme.secondaryContainer : Theme.surfaceContainerHigh
    border.width: Theme.borderNone
    border.color: Theme.outlineVariant
    opacity: enabled ? 1.0 : Theme.alphaDisabled
    activeFocusOnTab: enabled || activeFocus
    scale: chipMouse.pressed ? 0.96 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
    Behavior on color { ColorAnimation { duration: Theme.durationState } }

    Behavior on radius {
        NumberAnimation {
            duration: Theme.durationState
            easing.type: Theme.easingEnter
        }
    }

    Keys.onReturnPressed: event => {
        if (!root.enabled) return;
        event.accepted = true;
        root.clicked();
    }
    Keys.onSpacePressed: event => {
        if (!root.enabled) return;
        event.accepted = true;
        root.clicked();
    }

    StateLayer {
        radius: root.radius
        hovered: chipMouse.containsMouse
        pressed: chipMouse.pressed
        focused: root.activeFocus
        enabled: root.enabled
        layerColor: root.selected ? Theme.onSecondaryContainer : Theme.onSurface
    }

    RowLayout {
        id: chipRow
        anchors.centerIn: parent
        spacing: Theme.spaceXs

        Icon {
            visible: root.icon !== ""
            name: root.icon
            filled: root.selected
            size: Theme.iconSm
            iconColor: root.selected ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
        }

        Text {
            visible: root.label !== ""
            text: root.label
            color: root.selected ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
            font.weight: Theme.weightMedium
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: chipMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
