pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../primitives"
import "../../services"

WidgetCard {
    id: root

    property string typeId: ""
    property bool tile: false
    property string noteText: ""
    property bool editing: false

    readonly property string glyph: {
        switch (typeId) {
        case "ataglance": return "today";
        case "clock": return "schedule";
        case "calendar": return "calendar_month";
        case "tasks": return "check_circle";
        case "notes": return "edit_note";
        case "system": return "memory";
        case "batterypower": return "battery_charging_full";
        case "timer": return "timer";
        case "media": return "music_note";
        default: return "widgets";
        }
    }
    readonly property string value: {
        switch (typeId) {
        case "ataglance": return Qt.formatDate(ClockService.currentDate, tile ? "ddd d" : "ddd, MMM d");
        case "clock": return ClockService.localeTimeText;
        case "calendar": return Qt.formatDate(ClockService.currentDate, tile ? "dd" : "ddd, MMM d");
        case "tasks": return TasksService.openCount + " open";
        case "notes": return "Notes";
        case "system": return SystemInfoService.cpuPercent + "%";
        case "batterypower": return BatteryService.present ? BatteryService.percentage + "%" : "AC";
        case "timer": return TimerService.formatClock(TimerService.timerRemainingSec);
        case "media": return MediaService.hasPlayer ? (MediaService.title || MediaService.identity || "Playing") : "No media";
        default: return "";
        }
    }
    readonly property string detail: {
        switch (typeId) {
        case "ataglance": return WeatherService.available ? WeatherService.tempC + " · " + WeatherService.condition : "At a glance";
        case "clock": return Qt.formatDate(ClockService.currentDate, "ddd, MMM d");
        case "calendar": return CalendarService.nextEvent ? CalendarService.nextEvent.summary : Qt.formatDate(ClockService.currentDate, "MMMM yyyy");
        case "tasks": return TasksService.tasks.length ? TasksService.tasks[0].text : "All caught up";
        case "notes": return noteText.trim() || "Tap a larger size to write";
        case "system": return "CPU · " + SystemInfoService.tempC + "°C";
        case "batterypower": return "Laptop";
        case "timer": return "Timer";
        case "media": return MediaService.hasPlayer ? (MediaService.artist || MediaService.identity || "Now playing") : "Play audio in any app";
        default: return "";
        }
    }

    ColumnLayout {
        visible: root.tile
        anchors.fill: parent
        spacing: Theme.dp(2)

        Icon {
            name: root.glyph
            size: Theme.iconSm
            iconColor: root.accentBg
        }
        Item { Layout.fillHeight: true }
        Text {
            Layout.fillWidth: true
            text: root.value
            color: root.fgColor
            font.family: Theme.fontUi
            font.pixelSize: Theme.dp(22)
            font.weight: Theme.weightMedium
            minimumPixelSize: Theme.fontCaption
            fontSizeMode: Text.HorizontalFit
            elide: Text.ElideRight
        }
        Text {
            Layout.fillWidth: true
            text: root.detail
            color: root.fgMutedColor
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
        }
    }

    RowLayout {
        visible: !root.tile
        anchors.fill: parent
        spacing: Theme.spaceSm

        Rectangle {
            Layout.preferredWidth: Theme.dp(34)
            Layout.preferredHeight: width
            radius: width / 2
            color: root.accentBg
            Icon {
                anchors.centerIn: parent
                name: root.glyph
                size: Theme.iconSm
                iconColor: root.accentFg
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.dp(2)
            Text {
                Layout.fillWidth: true
                text: root.value
                color: root.fgColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(22)
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: root.detail
                color: root.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.editing && root.typeId === "media" && MediaService.hasPlayer
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: ShellState.openMediaPlayer()
    }
}
