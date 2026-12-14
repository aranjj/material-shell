pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root
    readonly property string zones: config.zones ?? "Asia/Kolkata, Europe/London, America/New_York, Asia/Tokyo"
    readonly property bool awake: activeVisible && !fullscreenCovered
    readonly property bool preview: instanceId.startsWith("preview_") || instanceId.startsWith("detail_")
    readonly property int capacity: !isWide ? 2 : rowSpan > 2 ? 8 : 4
    readonly property int pages: Math.max(1, Math.ceil(cities.length / capacity))
    readonly property int utcMinute: Math.floor(ClockService.currentDate.getTime() / 60000)
    property var cities: []
    property int page: 0
    readonly property var displayed: cities.slice(page * capacity, (page + 1) * capacity)

    onCapacityChanged: page = 0
    onZonesChanged: { page = 0; refresh.restart(); }
    onAwakeChanged: if (awake) refresh.restart()
    // Recheck zone offsets at quarter-hour boundaries for daylight saving.
    readonly property int quarter: Math.floor(utcMinute / 15)
    onQuarterChanged: if (awake) refresh.restart()
    Component.onCompleted: refresh.restart()

    Timer {
        id: refresh
        interval: 250
        onTriggered: {
            if (!root.awake) return;
            if (lookup.running) { restart(); return; }
            lookup.command = ["python3", "-c", clockCode, root.zones];
            lookup.running = true;
        }
        readonly property string clockCode: `import datetime as dt, json, sys, zoneinfo
now = dt.datetime.now(dt.timezone.utc)
out = []
for zone in [s.strip() for s in sys.argv[1].split(',') if s.strip()][:8]:
    name = zone.split('/')[-1].replace('_',' ')
    try:
        local = now.astimezone(zoneinfo.ZoneInfo(zone))
        offset = int(local.utcoffset().total_seconds() // 60)
    except (KeyError, ValueError, OSError):
        offset = None
    out.append(dict(name=name, offset=offset))
print(json.dumps(out))`
    }

    Process {
        id: lookup
        stdout: StdioCollector {
            onStreamFinished: {
                if (lookup.command[3] !== root.zones) return;
                root.cities = JSON.parse(text || "[]");
                if (root.page >= root.pages) root.page = 0;
            }
        }
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        tone: root.tone
        transparent: !root.showBackground
        padding: Theme.dp(root.pages > 1 ? 9 : 12)
        Text {
            anchors.centerIn: parent
            visible: !root.cities.length
            text: root.zones.trim() ? "World Clock" : "Add time zones in Settings"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: card.fgMutedColor
            font.family: Theme.fontUi
        }
        GridLayout {
            anchors.fill: parent
            anchors.bottomMargin: root.pages > 1 ? Theme.dp(13) : 0
            columns: root.isWide && root.displayed.length > 1 ? 2 : 1
            rowSpacing: Theme.spaceXs
            columnSpacing: Theme.spaceXs
            Repeater {
                model: root.displayed
                delegate: Rectangle {
                    id: city
                    required property var modelData
                    required property int index
                    readonly property bool valid: modelData.offset !== null
                    readonly property int minutes: root.utcMinute + (modelData.offset || 0)
                    readonly property date local: new Date(minutes * 60000)
                    readonly property int hour: local.getUTCHours()
                    readonly property bool spacious: height >= Theme.dp(110)
                    Layout.columnSpan: root.isWide && root.displayed.length > 1 && index === root.displayed.length - 1 && index % 2 === 0 ? 2 : 1
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    radius: Theme.dp(20)
                    color: card.subFillColor
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Theme.dp(22)
                        spacing: Theme.dp(city.spacious ? 7 : 2)
                        RowLayout {
                            width: parent.width
                            spacing: Theme.spaceXs
                            Icon {
                                name: !city.valid ? "help" : city.hour >= 6 && city.hour < 18 ? "sunny" : "bedtime"
                                size: Theme.iconSm
                                iconColor: card.accentBg
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: city.modelData.name
                                textFormat: Text.PlainText
                                font.family: Theme.fontUi
                                color: card.fgMutedColor
                                elide: Text.ElideRight
                                font.pixelSize: Theme.fontLabel
                            }
                            Text {
                                text: city.valid ? Qt.locale().dayName(city.local.getUTCDay(), Locale.ShortFormat) : ""
                                color: card.fgMutedColor
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                        Text {
                            width: parent.width
                            text: city.valid ? ((city.hour % 12 || 12) + ":" + String(city.local.getUTCMinutes()).padStart(2, "0") + (city.hour < 12 ? " AM" : " PM")) : "Invalid zone"
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.dp(city.spacious ? 30 : 22)
                            font.weight: Font.Medium
                            color: card.fgColor
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Theme.dp(12)
                        }
                        Text {
                            visible: city.spacious && city.valid
                            text: {
                                const offset = Math.abs(city.modelData.offset);
                                return "UTC" + (city.modelData.offset < 0 ? "−" : "+") + Math.floor(offset / 60) + ":" + String(offset % 60).padStart(2, "0");
                            }
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            color: card.fgMutedColor
                        }
                    }
                }
            }
        }
        Row {
            visible: root.pages > 1
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            spacing: Theme.spaceXs
            Repeater {
                model: root.pages
                delegate: Rectangle {
                    required property int index
                    width: Theme.dp(index === root.page ? 16 : 5)
                    height: Theme.dp(5)
                    radius: height / 2
                    color: index === root.page ? card.accentBg : card.fgMutedColor
                    Behavior on width { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.pages > 1 && !root.editMode && !root.preview
            cursorShape: Qt.PointingHandCursor
            onClicked: root.page = (root.page + 1) % root.pages
        }
    }
}
