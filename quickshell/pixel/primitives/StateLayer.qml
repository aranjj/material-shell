import QtQuick
import "../theme"

Item {
    id: root

    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property bool enabled: true
    property real radius: Theme.borderNone
    property color layerColor: Theme.onSurface

    anchors.fill: parent

    Rectangle {
        id: overlay
        anchors.fill: parent
        radius: root.radius
        color: root.layerColor
        opacity: {
            if (!root.enabled) return 0;
            if (root.pressed) return Theme.alphaPressed;
            if (root.focused) return Theme.alphaFocus;
            if (root.hovered) return Theme.alphaHover;
            return 0;
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durationState
                easing.type: Theme.easingEnter
            }
        }
    }

    Rectangle {
        id: focusRing
        anchors.fill: parent
        radius: root.radius
        color: Theme.colorTransparent
        border.width: (root.enabled && root.focused) ? Theme.focusRingWidth : Theme.borderNone
        border.color: Theme.primary
    }
}
