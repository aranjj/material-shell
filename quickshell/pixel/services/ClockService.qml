pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property int secondsRefCount: 0
    readonly property bool use12Hour: Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("a") !== -1

    readonly property string timeText: Qt.formatDateTime(clock.date, "HH:mm")
    readonly property string localeTimeText: use12Hour ? Qt.formatDateTime(clock.date, "h:mm") : Qt.formatDateTime(clock.date, "HH:mm")
    readonly property string amPmText: use12Hour ? Qt.formatDateTime(clock.date, "ap").toUpperCase() : ""
    readonly property string secondsText: Qt.formatDateTime(clock.date, "ss")
    readonly property int hoursValue: clock.date.getHours()
    readonly property int minutesValue: clock.date.getMinutes()
    readonly property int secondsValue: clock.date.getSeconds()
    readonly property real hourAngle: ((hoursValue % 12) + minutesValue / 60.0) * 30.0
    readonly property real minuteAngle: (minutesValue + secondsValue / 60.0) * 6.0
    readonly property real secondAngle: secondsValue * 6.0

    readonly property string dateText: Qt.formatDateTime(clock.date, "ddd, MMM d")
    readonly property string fullDateText: Qt.formatDateTime(clock.date, "dddd, MMMM d")
    readonly property date currentDate: clock.date

    function acquireSeconds() { secondsRefCount += 1; }
    function releaseSeconds() { if (secondsRefCount > 0) secondsRefCount -= 1; }

    SystemClock {
        id: clock
        precision: root.secondsRefCount > 0 ? SystemClock.Seconds : SystemClock.Minutes
    }
}
