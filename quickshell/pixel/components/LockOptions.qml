pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../primitives"
import "../theme"

Rectangle {
    id: options
    required property var look
    property bool temporary: false
    signal changed(string key, var value)
    signal done()
    implicitHeight: lockOptions.implicitHeight + Theme.spaceLg * 2
    radius: Theme.radiusCard
    color: Theme.glassSurfaceContainer
    border.width: Theme.borderOutline
    border.color: Theme.glassBorder
    ColumnLayout {
        id: lockOptions
        anchors.fill: parent
        anchors.margins: Theme.spaceLg
        spacing: Theme.spaceMd
        Text { text: "Lock screen"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontTitle }
        Repeater {
            model: [
                { key: "style", title: "Clock style", choices: ["Classic", "Stacked", "Light"] },
                { key: "position", title: "Placement", choices: ["Left", "Center"] },
                { key: "accent", title: "Clock color", choices: ["Primary", "Secondary", "Tertiary", "Neutral"] },
                { key: "notifications", title: "Unread notifications", choices: ["App + count", "Count only", "Hidden"] }
            ].filter(item => !options.temporary || item.key !== "notifications")
            delegate: ColumnLayout {
                id: optionGroup
                required property var modelData
                Layout.fillWidth: true
                Text { text: optionGroup.modelData.title; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel }
                Flow {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs
                    Repeater {
                        model: optionGroup.modelData.choices
                        delegate: Chip {
                            required property string modelData
                            label: modelData
                            selected: options.look[optionGroup.modelData.key] === modelData
                            onClicked: options.changed(optionGroup.modelData.key, modelData)
                        }
                    }
                }
            }
        }
        Chip {
            label: "Wallpaper depth"
            icon: "layers"
            selected: options.look.depth === true
            onClicked: options.changed("depth", !options.look.depth)
        }
        Text {
            visible: options.look.depth === true
            Layout.fillWidth: true
            text: "Layer high-contrast foreground details over the clock"
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            wrapMode: Text.WordWrap
        }
        Text { text: "Clock size"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel }
        Slider {
            Layout.fillWidth: true
            value: (options.look.size - 0.07) / 0.07
            step: 1 / 14
            onCommitted: v => options.changed("size", 0.07 + v * 0.07)
        }
        Text { text: "Wallpaper dimming · " + Math.round(options.look.dim * 100) + "%"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel }
        Slider {
            Layout.fillWidth: true
            value: options.look.dim
            maxValue: 0.6
            step: 0.05
            onCommitted: v => options.changed("dim", v)
        }
        Pill {
            visible: options.temporary
            Layout.fillWidth: true
            label: "Done · This lock session only"
            onClicked: options.done()
        }
    }
}
