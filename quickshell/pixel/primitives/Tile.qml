import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root

    property bool active: false
    property bool enabled: true
    property bool showChevron: true
    property string icon: ""
    property string label: ""
    property string sublabel: ""

    signal toggled()
    signal detailRequested()

    implicitWidth: Theme.galleryColumnWidth
    implicitHeight: Theme.tileHeight
    radius: active ? Theme.radiusTileActive : (height / 2)
    color: active ? Theme.primary : Theme.surfaceContainerHigh
    border.width: Theme.borderNone
    border.color: Theme.glassBorder
    opacity: enabled ? 1.0 : Theme.alphaDisabled
    activeFocusOnTab: enabled || activeFocus
    scale: tileMouse.pressed ? 0.98 : 1.0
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
        root.toggled();
    }
    Keys.onSpacePressed: event => {
        if (!root.enabled) return;
        event.accepted = true;
        root.toggled();
    }
    Keys.onRightPressed: event => {
        if (!root.enabled || !root.showChevron) return;
        event.accepted = true;
        root.detailRequested();
    }

    StateLayer {
        radius: root.radius
        hovered: tileMouse.containsMouse
        pressed: tileMouse.pressed
        focused: root.activeFocus
        enabled: root.enabled
        layerColor: root.active ? Theme.onPrimary : Theme.onSurface
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.spaceMd
        anchors.rightMargin: root.showChevron ? Theme.borderNone : Theme.spaceMd
        spacing: Theme.spaceSm

        Rectangle {
            visible: root.icon !== ""
            Layout.preferredWidth: Theme.dp(32)
            Layout.preferredHeight: Theme.dp(32)
            radius: root.active ? Theme.dp(12) : Theme.dp(16)
            color: root.active ? Theme.onPrimary : Theme.surfaceContainerHighest
            Behavior on color { ColorAnimation { duration: Theme.durationState } }
            Behavior on radius { NumberAnimation { duration: Theme.durationState } }
            Icon {
                anchors.centerIn: parent
                name: root.icon
                filled: root.active
                size: Theme.iconMd
                iconColor: root.active ? Theme.primary : Theme.onSurfaceVariant
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: root.label
                color: root.active ? Theme.onPrimary : Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }

            Text {
                visible: root.sublabel !== ""
                Layout.fillWidth: true
                text: root.sublabel
                color: root.active ? Theme.primaryContainer : Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                font.weight: Theme.weightRegular
                elide: Text.ElideRight
            }
        }

        // Subtle vertical divider + chevron target
        Rectangle {
            visible: root.showChevron
            width: Theme.borderOutline
            height: Theme.tileDividerHeight
            color: root.active ? Theme.onPrimary : Theme.outlineVariant
            opacity: Theme.alphaDivider
        }

        Item {
            id: chevronBox
            visible: root.showChevron
            Layout.preferredWidth: Theme.tileChevronAreaWidth
            Layout.fillHeight: true

            StateLayer {
                radius: height / 2
                hovered: chevronMouse.containsMouse
                pressed: chevronMouse.pressed
                focused: false
                enabled: root.enabled
                layerColor: root.active ? Theme.onPrimary : Theme.onSurface
            }

            Icon {
                anchors.centerIn: parent
                name: "chevron_right"
                size: Theme.iconMd
                iconColor: root.active ? Theme.onPrimary : Theme.onSurfaceVariant
            }

            MouseArea {
                id: chevronMouse
                anchors.fill: parent
                enabled: root.enabled
                hoverEnabled: root.enabled
                cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.detailRequested()
            }
        }
    }

    MouseArea {
        id: tileMouse
        anchors.fill: parent
        anchors.rightMargin: root.showChevron ? Theme.tileChevronAreaWidth : Theme.borderNone
        enabled: root.enabled
        hoverEnabled: root.enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && root.showChevron) {
                root.detailRequested();
            } else {
                root.toggled();
            }
        }
    }
}
