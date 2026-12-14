pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root

    readonly property bool isPreview: instanceId.indexOf("preview_") === 0 || instanceId.indexOf("detail_") === 0
    readonly property bool wantsPoll: activeVisible && !fullscreenCovered && !isPreview
    readonly property bool tileLayout: columnSpan === 1
    readonly property bool barLayout: columnSpan === 2 && rowSpan === 1
    readonly property bool large: isWide && rowSpan >= 3
    readonly property bool square: sizeClass === "card"
    readonly property color accent: card.transparent ? Theme.primary : card.readable(Theme.primary, card.color)
    readonly property color ink: card.fgColor
    readonly property color quietInk: card.fgMutedColor
    readonly property color inset: card.subFillColor
    readonly property string rangeText: WeatherService.highTempC && WeatherService.lowTempC
        ? "H " + WeatherService.highTempC + "   L " + WeatherService.lowTempC : ""
    readonly property string feelsText: WeatherService.feelsLikeC ? "Feels " + WeatherService.feelsLikeC : ""
    readonly property var hours: WeatherService.hourly6.filter(slot => slot.upcoming).slice(0, isWide ? 5 : 3)
    readonly property var days: WeatherService.daily.filter(day => isFinite(parseFloat(day.lowC)) && isFinite(parseFloat(day.highC)))
    readonly property real cold: Math.min(...days.map(day => parseFloat(day.lowC)))
    readonly property real hot: Math.max(...days.map(day => parseFloat(day.highC)))
    property bool _acquired: false

    function syncLease() {
        if (wantsPoll && !_acquired) { WeatherService.acquire(); _acquired = true; }
        else if (!wantsPoll && _acquired) { WeatherService.release(); _acquired = false; }
    }
    onWantsPollChanged: syncLease()
    Component.onCompleted: syncLease()
    Component.onDestruction: if (_acquired) WeatherService.release()

    WidgetCard {
        id: card
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone
        padding: Theme.dp(root.tileLayout ? 8 : root.barLayout ? 12 : root.square ? 14 : 16)

        ColumnLayout {
            visible: WeatherService.available && root.tileLayout
            anchors.fill: parent
            spacing: Theme.dp(1)
            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: WeatherService.iconName || "partly_cloudy_day"
                filled: true
                size: Theme.dp(24)
                iconColor: root.ink
            }
            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: WeatherService.tempC || "—°"
                color: root.ink
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(23)
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                Layout.fillWidth: true
                text: WeatherService.condition || "Weather"
                color: root.quietInk
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(10)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }

        RowLayout {
            visible: WeatherService.available && root.barLayout
            anchors.fill: parent
            spacing: Theme.spaceSm
            Rectangle {
                Layout.preferredWidth: Theme.dp(34)
                Layout.preferredHeight: Theme.dp(34)
                radius: Theme.dp(12)
                color: root.inset
                Icon {
                    anchors.centerIn: parent
                    name: WeatherService.iconName || "partly_cloudy_day"
                    filled: true
                    size: Theme.iconSm
                    iconColor: root.ink
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Theme.dp(1)
                Text {
                    Layout.fillWidth: true
                    text: WeatherService.condition || "Weather"
                    color: root.ink
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.rangeText || root.feelsText || WeatherService.areaName
                    color: root.quietInk
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
            Text {
                text: WeatherService.tempC || "—°"
                color: root.ink
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(28)
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
        }

        ColumnLayout {
            visible: WeatherService.available && root.isTall && !root.tileLayout
            anchors.fill: parent
            spacing: Theme.dp(root.large ? 14 : 8)

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: !root.large
                spacing: Theme.dp(root.square ? 10 : 14)
                Rectangle {
                    Layout.preferredWidth: Theme.dp(root.square ? 56 : root.large ? 100 : 80)
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: width * 0.38
                    color: card.subFillColor
                    Icon {
                        anchors.centerIn: parent
                        name: WeatherService.iconName || "cloud"
                        size: Math.round(parent.width * 0.56)
                        filled: true
                        iconColor: root.accent
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: WeatherService.tempC
                            color: root.ink
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.dp(root.large ? 52 : 40)
                            font.weight: Font.Medium
                            font.letterSpacing: -Theme.dp(1)
                            minimumPixelSize: Theme.dp(23)
                            fontSizeMode: Text.HorizontalFit
                        }
                        Column {
                            visible: root.isWide
                            spacing: Theme.dp(3)
                            Text {
                                width: Theme.dp(116)
                                horizontalAlignment: Text.AlignRight
                                text: WeatherService.areaName
                                color: root.ink
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                elide: Text.ElideRight
                            }
                            Text {
                                anchors.right: parent.right
                                text: root.rangeText
                                color: root.quietInk
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.square ? root.rangeText : [WeatherService.condition, root.feelsText].filter(Boolean).join("  ·  ")
                        color: root.square ? root.quietInk : root.ink
                        font.family: Theme.fontUi
                        font.pixelSize: root.square ? Theme.fontCaption : Theme.dp(14)
                        elide: Text.ElideRight
                    }
                }
            }
            Text {
                visible: root.square
                Layout.fillWidth: true
                text: WeatherService.condition || WeatherService.areaName
                color: root.ink
                font.family: Theme.fontUi
                font.weight: Font.Medium
                font.pixelSize: Theme.dp(15)
                minimumPixelSize: Theme.dp(11)
                fontSizeMode: Text.HorizontalFit
                elide: Text.ElideRight
            }

            Rectangle {
                visible: root.isTall && root.hours.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.dp(root.large ? 84 : root.isWide ? 70 : 64)
                radius: Theme.dp(20)
                color: card.subFillColor
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.dp(4)
                    spacing: 0
                    Repeater {
                        model: root.hours
                        delegate: Column {
                            id: hour
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: Theme.dp(root.large ? 5 : 1)
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hour.modelData.time
                                color: card.fgMutedColor
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.dp(root.large ? 13 : 11)
                            }
                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: hour.modelData.iconName
                                size: Theme.dp(root.large ? 26 : 19)
                                iconColor: root.accent
                                filled: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hour.modelData.tempC
                                color: card.fgColor
                                font.family: Theme.fontUi
                                font.weight: Font.Medium
                                font.pixelSize: Theme.dp(root.large ? 15 : 13)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.large && root.days.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spaceXs
                Repeater {
                    model: root.days
                    delegate: RowLayout {
                        id: day
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.spaceSm
                        Text { Layout.preferredWidth: Theme.dp(52); text: day.modelData.day; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; elide: Text.ElideRight }
                        Icon { name: day.modelData.iconName; size: Theme.iconMd; iconColor: root.accent }
                        Text { Layout.preferredWidth: Theme.dp(38); horizontalAlignment: Text.AlignRight; text: day.modelData.lowC; color: card.fgMutedColor; font.family: Theme.fontUi }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Theme.dp(7)
                            radius: height / 2
                            color: card.subFillColor
                            Rectangle {
                                readonly property real unit: Math.max(0, parent.width - height) / Math.max(1, root.hot - root.cold)
                                x: (parseFloat(day.modelData.lowC) - root.cold) * unit
                                width: height + (parseFloat(day.modelData.highC) - parseFloat(day.modelData.lowC)) * unit
                                height: parent.height
                                radius: height / 2
                                color: root.accent
                            }
                        }
                        Text { Layout.preferredWidth: Theme.dp(38); text: day.modelData.highC; color: card.fgColor; font.family: Theme.fontUi }
                    }
                }
            }
        }

        Text {
            visible: !WeatherService.available
            anchors.fill: parent
            text: WeatherService.loading ? "Updating weather…" : "Weather unavailable"
            color: root.quietInk
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
        }
    }
}
