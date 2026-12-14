pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root

    readonly property bool compact: sizeClass === "tile"
    readonly property bool expanded: rowSpan >= 2
    readonly property var deviceRows: {
        const rows = [{
            name: "Laptop",
            icon: BatteryService.charging ? "battery_charging_full" : "laptop",
            percentage: BatteryService.present ? BatteryService.percentage : -1,
            status: BatteryService.present ? BatteryService.stateText : "AC power",
            charging: BatteryService.charging,
            low: BatteryService.low
        }];
        const devices = BluetoothService.devices || [];
        for (let i = 0; i < devices.length; i++) {
            const dev = devices[i];
            if (!dev || !dev.connected) continue;
            rows.push({
                name: dev.name || dev.deviceName || dev.address || "Accessory",
                icon: iconForDevice(dev),
                percentage: dev.batteryAvailable ? Math.round(dev.battery * 100) : -1,
                status: dev.batteryAvailable ? "" : "Connected",
                charging: false,
                low: dev.batteryAvailable && dev.battery < 0.15
            });
        }
        return rows;
    }

    function iconForDevice(dev) {
        const name = ((dev.icon || "") + " " + (dev.name || dev.deviceName || "")).toLowerCase();
        if (name.includes("headphone") || name.includes("headset") || name.includes("buds") || name.includes("airpod")) return "headphones";
        if (name.includes("speaker")) return "speaker";
        if (name.includes("keyboard")) return "keyboard";
        if (name.includes("mouse")) return "mouse";
        if (name.includes("phone")) return "smartphone";
        if (name.includes("gamepad") || name.includes("controller")) return "sports_esports";
        return "bluetooth";
    }

    WidgetCard {
        id: card
        visible: !root.compact
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone
        padding: Theme.dp(root.expanded ? 16 : 10)

        RowLayout {
            visible: root.deviceRows.length === 1
            anchors.fill: parent
            spacing: Theme.spaceMd

            Rectangle {
                Layout.preferredWidth: root.expanded ? Math.min(parent.width * 0.42, parent.height * 0.8) : Theme.dp(48)
                Layout.preferredHeight: width
                radius: width * 0.38
                color: card.subFillColor
                Icon {
                    anchors.centerIn: parent
                    name: root.deviceRows[0].icon
                    filled: true
                    size: parent.width * 0.48
                    iconColor: card.fgColor
                }
                Rectangle {
                    visible: BatteryService.charging
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: Theme.dp(22)
                    height: width
                    radius: width / 2
                    color: card.accentBg
                    Icon {
                        anchors.centerIn: parent
                        name: "bolt"
                        size: Theme.dp(16)
                        iconColor: card.accentFg
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.dp(3)
                Text {
                    Layout.fillWidth: true
                    text: root.deviceRows[0].percentage >= 0 ? root.deviceRows[0].percentage + "%" : "AC"
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(root.expanded ? 40 : 28)
                    minimumPixelSize: Theme.dp(22)
                    fontSizeMode: Text.HorizontalFit
                    font.weight: Font.Medium
                    font.letterSpacing: -Theme.dp(1)
                }
                Text {
                    Layout.fillWidth: true
                    text: "Laptop"
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                }
                Text {
                    visible: root.expanded
                    Layout.fillWidth: true
                    text: root.deviceRows[0].status
                    color: card.fgMutedColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    visible: root.expanded && root.deviceRows[0].percentage >= 0
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.spaceSm
                    Layout.preferredHeight: Theme.dp(8)
                    radius: height / 2
                    color: card.subFillColor
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(100, root.deviceRows[0].percentage)) / 100
                        height: parent.height
                        radius: height / 2
                        color: card.accentBg
                    }
                }
            }
        }

        Flickable {
            visible: root.deviceRows.length > 1
            id: deviceList
            anchors.fill: parent
            contentWidth: width
            contentHeight: deviceColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            Column {
                id: deviceColumn
                width: deviceList.width
                spacing: Theme.spaceSm

                Repeater {
                    model: root.deviceRows

                    delegate: ClippingRectangle {
                        id: deviceRow
                        required property var modelData
                        readonly property color trackColor: card.blend(card.fillColor, Theme.surfaceContainerHighest, Theme.isDark ? 0.55 : 0.8)
                        readonly property color filledColor: card.blend(card.fillColor,
                            modelData.low ? Theme.errorContainer : Theme.primaryContainer,
                            Theme.isDark ? 0.68 : 0.9)
                        width: deviceColumn.width
                        height: Math.max(Theme.dp(root.compact ? 44 : 40), (deviceList.height - deviceColumn.spacing * (Math.min(root.deviceRows.length, 2) - 1)) / Math.min(root.deviceRows.length, 2))
                        radius: Math.min(Theme.dp(28), height / 2)
                        color: trackColor
                        clip: true

                        Rectangle {
                            width: deviceRow.modelData.percentage < 0 ? 0
                                : deviceRow.width * Math.max(0, Math.min(100, deviceRow.modelData.percentage)) / 100
                            height: parent.height
                            radius: deviceRow.radius
                            color: deviceRow.filledColor
                            Behavior on width {
                                NumberAnimation { duration: Theme.durationPanel; easing.type: Theme.easingEnter }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.dp(root.compact ? 8 : 12)
                            anchors.rightMargin: Theme.dp(root.compact ? 8 : 12)
                            spacing: Theme.spaceSm

                            Icon {
                                name: deviceRow.modelData.icon
                                filled: true
                                size: Theme.iconSm
                                visible: !root.compact
                                iconColor: card.fgColor
                            }

                            Text {
                                Layout.fillWidth: true
                                text: deviceRow.modelData.name
                                color: card.fgColor
                                font.family: Theme.fontUi
                                font.pixelSize: root.compact ? Theme.fontCaption : Theme.fontLabel
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }

                            Text {
                                text: deviceRow.modelData.percentage >= 0
                                    ? (deviceRow.modelData.percentage + "%") : deviceRow.modelData.status
                                color: card.fgColor
                                font.family: Theme.fontUi
                                font.pixelSize: root.compact ? Theme.fontCaption : Theme.fontLabel
                                font.weight: Theme.weightMedium
                                font.features: ({ "tnum": 1 })
                            }

                            Rectangle {
                                visible: deviceRow.modelData.charging && !root.compact
                                Layout.preferredWidth: Theme.dp(24)
                                Layout.preferredHeight: width
                                radius: width / 2
                                color: Theme.primary

                                Icon {
                                    anchors.centerIn: parent
                                    name: "bolt"
                                    filled: true
                                    size: Theme.iconSm
                                    iconColor: Theme.onPrimary
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    WidgetGlanceCard {
        anchors.fill: parent
        visible: root.compact
        typeId: "batterypower"
        tile: true
        tone: root.tone
        transparent: !root.showBackground
        editing: root.editMode
    }
}
