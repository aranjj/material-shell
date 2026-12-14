import QtQuick
import "../theme"

FocusScope {
    id: root

    property real value: 0.5
    property real maxValue: 1.0
    property real step: Theme.sliderDefaultStep
    property string icon: ""
    property bool enabled: true
    property bool dragging: false

    signal moved(real newValue)
    signal committed(real newValue)
    signal rightClicked()

    property real _dragValue: 0.5
    property bool _showPercent: false
    readonly property real safeMax: maxValue > 0 ? maxValue : 1.0
    readonly property real clampedValue: Math.max(0, Math.min(1, (dragging ? _dragValue : value) / safeMax))

    function updateFromX(mx) {
        if (width <= Theme.sliderHandleWidth) return;
        const usable = Math.max(1, width - Theme.sliderHandleWidth);
        const norm = Math.max(0, Math.min(1, (mx - Theme.sliderHandleWidth * 0.5) / usable));
        const v = norm * safeMax;
        _dragValue = v;
        moved(v);
    }

    function nudge(deltaNorm) {
        const norm = Math.max(0, Math.min(1, clampedValue + deltaNorm));
        const v = norm * safeMax;
        _dragValue = v;
        _showPercent = true;
        percentTimer.restart();
        moved(v);
        committed(v);
    }

    Timer {
        id: percentTimer
        interval: Theme.durationSliderLabel
        repeat: false
        onTriggered: root._showPercent = false
    }

    implicitWidth: Theme.galleryColumnWidth
    implicitHeight: Theme.sliderHeight
    opacity: enabled ? 1.0 : Theme.alphaDisabled
    activeFocusOnTab: enabled || activeFocus

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durationState
            easing.type: Theme.easingEnter
        }
    }

    Keys.onLeftPressed: event => {
        if (!root.enabled) return;
        event.accepted = true;
        root.nudge(-root.step);
    }
    Keys.onRightPressed: event => {
        if (!root.enabled) return;
        event.accepted = true;
        root.nudge(root.step);
    }

    // Standalone vertical bar handle (4x44 M3 Expressive thumb)
    Rectangle {
        id: handleRect
        readonly property real targetX: Math.max(0, root.width - width) * root.clampedValue

        width: Theme.sliderHandleWidth
        height: Theme.sliderHandleHeight
        anchors.verticalCenter: parent.verticalCenter
        radius: width / 2
        color: Theme.primary
        x: targetX

        Behavior on x {
            enabled: !root.dragging
            NumberAnimation {
                duration: Theme.durationState
                easing.type: Theme.easingEnter
            }
        }
    }

    // Left Active Track Segment (outer left 14px, inner right 6px next to handle)
    Item {
        id: leftTrack
        readonly property real segW: Math.max(0, handleRect.x - Theme.sliderGap)
        readonly property real halfW: Math.floor(segW / 2)

        visible: segW > 1
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: segW
        height: Theme.sliderTrackHeight

        Item {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: leftTrack.halfW
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(parent.width + Theme.radiusSliderOuter, Theme.radiusSliderOuter * 2)
                radius: Math.min(Theme.radiusSliderOuter, leftTrack.segW / 2)
                color: Theme.primary
            }
        }

        Item {
            anchors.left: parent.left
            anchors.leftMargin: leftTrack.halfW
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: leftTrack.segW - leftTrack.halfW
            clip: true

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(parent.width + Theme.radiusSliderOuter, Theme.radiusSliderInner * 2)
                radius: Math.min(Theme.radiusSliderInner, leftTrack.segW / 2)
                color: Theme.primary
            }
        }
    }

    // Right Inactive Track Segment (inner left 6px next to handle, outer right 14px)
    Item {
        id: rightTrack
        readonly property real startX: handleRect.x + handleRect.width + Theme.sliderGap
        readonly property real segW: Math.max(0, root.width - startX)
        readonly property real halfW: Math.floor(segW / 2)

        visible: segW > 1
        x: startX
        anchors.verticalCenter: parent.verticalCenter
        width: segW
        height: Theme.sliderTrackHeight

        Item {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: rightTrack.halfW
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(parent.width + Theme.radiusSliderOuter, Theme.radiusSliderInner * 2)
                radius: Math.min(Theme.radiusSliderInner, rightTrack.segW / 2)
                color: Theme.glassSurfaceContainerHighest
            }
        }

        Item {
            anchors.left: parent.left
            anchors.leftMargin: rightTrack.halfW
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: rightTrack.segW - rightTrack.halfW
            clip: true

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(parent.width + Theme.radiusSliderOuter, Theme.radiusSliderOuter * 2)
                radius: Math.min(Theme.radiusSliderOuter, rightTrack.segW / 2)
                color: Theme.glassSurfaceContainerHighest
            }
        }
    }

    // Hover/press/focus overlay aligned cleanly across the track band
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.sliderTrackHeight

        StateLayer {
            radius: Theme.radiusSliderOuter
            hovered: sliderMouse.containsMouse
            pressed: sliderMouse.pressed
            focused: root.activeFocus
            enabled: root.enabled
            layerColor: Theme.onSurface
        }
    }

    // Icon on right end of inactive track (falls back to left end inside active fill when near 100%)
    Icon {
        readonly property bool onLeftSide: rightTrack.segW < (Theme.iconMd + Theme.sliderTrackInset * 2)

        visible: root.icon !== ""
        x: onLeftSide ? Theme.sliderTrackInset : (root.width - Theme.iconMd - Theme.sliderTrackInset)
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        filled: true
        size: Theme.iconMd
        iconColor: onLeftSide ? Theme.onPrimary : Theme.onSurfaceVariant
    }

    // Percentage label shown during drag/scroll on opposite end from icon
    Text {
        readonly property bool iconOnLeft: rightTrack.segW < (Theme.iconMd + Theme.sliderTrackInset * 2)

        x: iconOnLeft ? (root.width - implicitWidth - Theme.sliderTrackInset) : Theme.sliderTrackInset
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(root.clampedValue * 100) + "%"
        color: iconOnLeft ? Theme.onPrimary : (leftTrack.segW > (implicitWidth + Theme.sliderTrackInset * 2) ? Theme.onPrimary : Theme.onSurface)
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        font.weight: Theme.weightMedium
        font.features: ({ "tnum": 1 })
        opacity: (root._showPercent || root.dragging) ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durationState
                easing.type: Theme.easingEnter
            }
        }
    }

    MouseArea {
        id: sliderMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: root.enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            root._dragValue = Math.max(0, Math.min(root.safeMax, root.value));
            root.dragging = true;
            root._showPercent = true;
            percentTimer.restart();
            root.updateFromX(mouse.x);
        }
        onPositionChanged: mouse => {
            if (root.dragging) {
                root._showPercent = true;
                percentTimer.restart();
                root.updateFromX(mouse.x);
            }
        }
        onReleased: mouse => {
            if (!root.dragging) return;
            root.updateFromX(mouse.x);
            root.dragging = false;
            root._showPercent = true;
            percentTimer.restart();
            root.committed(root._dragValue);
        }
        onCanceled: {
            root.dragging = false;
            percentTimer.restart();
        }
        onWheel: wheel => {
            if (!root.enabled) return;
            wheel.accepted = true;
            root.nudge(wheel.angleDelta.y > 0 ? root.step : -root.step);
        }
    }
}
