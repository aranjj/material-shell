pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root

    readonly property bool wantsPoll: root.activeVisible && !root.fullscreenCovered && !root.isPreview
    readonly property bool isPreview: root.instanceId.indexOf("preview_") === 0 || root.instanceId.indexOf("detail_") === 0
    readonly property bool wallpaperAdaptive: !root.showBackground && !root.isPreview
    readonly property bool wallpaperIsDarkHere: Theme.hasGlanceLuminance ? Theme.glanceIsDark : Theme.wallpaperIsDark
    readonly property color adaptiveInk: (wallpaperIsDarkHere === Theme.isDark) ? Theme.onSurface : Theme.surface
    property bool _acquired: false

    function _syncLease() {
        if (wantsPoll && !_acquired) {
            WeatherService.acquire();
            _acquired = true;
        } else if (!wantsPoll && _acquired) {
            WeatherService.release();
            _acquired = false;
        }
    }

    onWantsPollChanged: _syncLease()
    Component.onCompleted: _syncLease()
    Component.onDestruction: {
        if (_acquired) {
            WeatherService.release();
            _acquired = false;
        }
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone

        ColumnLayout {
            visible: !root.isCompact
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceXs

            Text {
                Layout.fillWidth: true
                text: root.columnSpan <= 2 ? Qt.formatDate(ClockService.currentDate, "ddd, MMM d") : ClockService.fullDateText
                color: root.wallpaperAdaptive ? root.adaptiveInk : card.fgColor
                font.family: Theme.fontUi
                font.pixelSize: root.heroSize
                minimumPixelSize: Theme.dp(20)
                fontSizeMode: Text.HorizontalFit
                font.weight: Theme.weightRegular
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                visible: WeatherService.available
                spacing: Theme.spaceSm

                Icon {
                    name: WeatherService.iconName
                    size: Theme.iconSm
                    iconColor: root.wallpaperAdaptive ? root.adaptiveInk : card.fgMutedColor
                }

                Text {
                    Layout.fillWidth: true
                    text: WeatherService.tempC + (WeatherService.condition ? (" · " + WeatherService.condition) : "")
                    color: root.wallpaperAdaptive ? root.adaptiveInk : card.fgMutedColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightRegular
                    elide: Text.ElideRight
                }
            }

            Text {
                Layout.fillWidth: true
                visible: WeatherService.available && WeatherService.highTempC && WeatherService.lowTempC
                text: "High " + WeatherService.highTempC + "  ·  Low " + WeatherService.lowTempC
                color: root.wallpaperAdaptive ? root.adaptiveInk : card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            visible: root.isCompact
            anchors.fill: parent
            spacing: Theme.dp(2)

            Icon {
                name: "today"
                size: Theme.iconSm
                iconColor: root.wallpaperAdaptive ? root.adaptiveInk : card.accentBg
            }
            Item { Layout.fillHeight: true }
            Text {
                Layout.fillWidth: true
                text: Qt.formatDate(ClockService.currentDate, "ddd d")
                color: root.wallpaperAdaptive ? root.adaptiveInk : card.fgColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(22)
                font.weight: Theme.weightMedium
                minimumPixelSize: Theme.fontCaption
                fontSizeMode: Text.HorizontalFit
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: WeatherService.available ? WeatherService.tempC + " · " + WeatherService.condition : "At a glance"
                color: root.wallpaperAdaptive ? root.adaptiveInk : card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }
        }
    }
}
