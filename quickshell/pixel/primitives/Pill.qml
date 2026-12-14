import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root

    property string label: ""
    property string icon: ""
    property bool iconFilled: false
    property bool enabled: true
    property color fillColor: Theme.primaryContainer
    property color contentColor: Theme.onPrimaryContainer
    property color stateLayerColor: Theme.onSurface

    signal clicked()

    implicitWidth: contentRow.implicitWidth + Theme.spaceLg * 2
    implicitHeight: Theme.pillMinHeight
    radius: ma.pressed ? Theme.dp(14) : height / 2
    scale: ma.pressed ? 0.97 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
    Behavior on radius { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
    Behavior on color { ColorAnimation { duration: Theme.durationState } }
    color: fillColor
    opacity: enabled ? 1.0 : Theme.alphaDisabled
    activeFocusOnTab: enabled || activeFocus

    Behavior on opacity {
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
        hovered: ma.containsMouse
        pressed: ma.pressed
        focused: root.activeFocus
        enabled: root.enabled
        layerColor: root.stateLayerColor
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: Theme.spaceSm

        Icon {
            visible: root.icon !== ""
            name: root.icon
            filled: root.iconFilled
            size: Theme.iconSm
            iconColor: root.contentColor
        }

        Text {
            visible: root.label !== ""
            text: root.label
            color: root.contentColor
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
            font.weight: Theme.weightMedium
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
