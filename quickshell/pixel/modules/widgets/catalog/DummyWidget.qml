import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../primitives"

WidgetBase {
    id: root

    WidgetCard {
        id: card
        anchors.fill: parent
        tone: root.tone

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceXs

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Rectangle {
                    Layout.preferredWidth: Theme.smallBtnSize
                    Layout.preferredHeight: Theme.smallBtnSize
                    radius: Theme.radiusArt
                    color: card.accentBg

                    Icon {
                        anchors.centerIn: parent
                        name: "widgets"
                        filled: true
                        size: Theme.iconSm
                        iconColor: card.accentFg
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: root.instanceId || "w_preview"
                        color: card.fgColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (root.size[0] + "x" + root.size[1]) + " · " + root.sizeClass + " · " + root.tone
                        color: card.fgMutedColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                visible: root.sizeClass !== "compact"
                Layout.fillHeight: true
            }

            Text {
                visible: root.sizeClass !== "compact"
                Layout.fillWidth: true
                text: (root.config && root.config.note) ? ("" + root.config.note) : "WidgetCard + WidgetBase ready"
                color: card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }
        }
    }
}
