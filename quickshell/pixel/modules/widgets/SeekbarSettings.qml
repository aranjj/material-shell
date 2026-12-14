pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../primitives"

ColumnLayout {
    id: root
    readonly property var options: ConfigService.seekbar
    spacing: Theme.spaceMd

    Text {
        Layout.fillWidth: true
        text: "Seekbar style · All players"
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontBody
        color: Theme.onSurfaceVariant
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Theme.spaceSm
        rowSpacing: Theme.spaceSm
        Repeater {
            model: [
                { key: "wave", label: "Soft wave" },
                { key: "ripple", label: "Fine ripple" },
                { key: "ticks", label: "Rounded ticks" },
                { key: "rail", label: "Solid rail" }
            ]
            Rectangle {
                id: tile
                required property var modelData
                readonly property bool selected: root.options.style === modelData.key
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: Theme.dp(82)
                radius: Theme.dp(20)
                color: selected ? Theme.primaryContainer : Theme.surfaceContainerHighest
                border.color: selected ? Theme.primary : "transparent"
                border.width: Theme.dp(2)
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.label
                Accessible.checked: selected
                function choose() { ConfigService.setSeekOption("style", modelData.key); }
                Keys.onSpacePressed: choose()
                Keys.onReturnPressed: choose()
                Accessible.onPressAction: choose()
                StateLayer {
                    radius: tile.radius
                    hovered: touch.containsMouse || tile.activeFocus
                    pressed: touch.pressed
                }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - Theme.dp(24)
                    spacing: Theme.spaceSm
                    MediaSeekBar {
                        width: parent.width
                        height: Theme.dp(24)
                        preview: true
                        style: tile.modelData.key
                        trackColor: Theme.onSurface
                        trackOpacity: 0.35
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.label
                        color: tile.selected ? Theme.onPrimaryContainer : Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                    }
                }
                MouseArea {
                    id: touch
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tile.choose()
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "Audio reactive · CAVA"
            color: Theme.onSurface
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontBody
        }
        Pill {
            label: root.options.reactive ? "On" : "Off"
            icon: root.options.reactive ? "graphic_eq" : "remove"
            fillColor: root.options.reactive ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: root.options.reactive ? Theme.onPrimary : Theme.onSurface
            onClicked: ConfigService.setSeekOption("reactive", !root.options.reactive)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "Sensitivity"
            color: Theme.onSurface
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontBody
        }
        Text {
            text: Math.round(root.options.sensitivity * 100) + "%"
            color: Theme.primary
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
        }
    }
    Slider {
        Layout.fillWidth: true
        icon: "equalizer"
        enabled: root.options.reactive
        value: root.options.sensitivity
        onCommitted: v => ConfigService.setSeekOption("sensitivity", Math.round(v * 100) / 100)
    }
    Text {
        text: "Motion speed"
        color: Theme.onSurface
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontBody
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceXs
        Repeater {
            model: ["Slow", "Normal", "Fast"]
            Pill {
                required property string modelData
                readonly property bool selected: root.options.speed === modelData
                Layout.fillWidth: true
                label: modelData
                fillColor: selected ? Theme.primaryContainer : Theme.surfaceContainerHighest
                contentColor: selected ? Theme.onPrimaryContainer : Theme.onSurface
                onClicked: ConfigService.setSeekOption("speed", modelData)
            }
        }
    }
}
