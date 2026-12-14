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
    property bool _acquired: false

    property int displayYear: ClockService.currentDate.getFullYear()
    property int displayMonth: ClockService.currentDate.getMonth()

    readonly property int dayCellSize: root.isWide ? Theme.calendarTabCellSize : Theme.calendarDesktopCellSize

    function _syncLease() {
        if (wantsPoll && !_acquired) {
            CalendarService.acquire();
            _acquired = true;
        } else if (!wantsPoll && _acquired) {
            CalendarService.release();
            _acquired = false;
        }
    }

    onWantsPollChanged: _syncLease()
    Component.onCompleted: _syncLease()
    Component.onDestruction: {
        if (_acquired) {
            CalendarService.release();
            _acquired = false;
        }
    }

    readonly property bool isCurrentMonth: displayYear === ClockService.currentDate.getFullYear() && displayMonth === ClockService.currentDate.getMonth()
    readonly property string monthTitle: Qt.formatDate(new Date(displayYear, displayMonth, 1), "MMMM yyyy")

    readonly property var monthCells: {
        const first = new Date(displayYear, displayMonth, 1);
        const startOffset = first.getDay();
        const gridStart = new Date(displayYear, displayMonth, 1 - startOffset);
        const today = ClockService.currentDate;
        const tY = today.getFullYear();
        const tM = today.getMonth();
        const tD = today.getDate();
        const evs = CalendarService.events || [];
        const hasMap = {};
        for (let e = 0; e < evs.length; e++) {
            if (evs[e] && evs[e].dateKey) hasMap[evs[e].dateKey] = true;
        }
        const cells = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i);
            const y = d.getFullYear();
            const m = d.getMonth();
            const dayNum = d.getDate();
            const key = y + "-" + ((m + 1) < 10 ? "0" : "") + (m + 1) + "-" + (dayNum < 10 ? "0" : "") + dayNum;
            cells.push({
                day: dayNum,
                inMonth: (m === displayMonth && y === displayYear),
                isToday: (y === tY && m === tM && dayNum === tD),
                hasEvents: Boolean(hasMap[key])
            });
        }
        return cells;
    }

    function prevMonth() {
        if (displayMonth === 0) {
            displayMonth = 11;
            displayYear -= 1;
        } else {
            displayMonth -= 1;
        }
    }

    function nextMonth() {
        if (displayMonth === 11) {
            displayMonth = 0;
            displayYear += 1;
        } else {
            displayMonth += 1;
        }
    }

    function jumpToday() {
        displayYear = ClockService.currentDate.getFullYear();
        displayMonth = ClockService.currentDate.getMonth();
    }

    WidgetCard {
        id: card
        visible: !root.isShort
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone
        padding: Theme.dp(root.rowSpan >= 4 ? 20 : 14)

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceXs

            // Header: Month title + optional Today chip + prev/next circular buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: root.columnSpan <= 2 ? Qt.formatDate(new Date(root.displayYear, root.displayMonth, 1), "MMM yyyy") : root.monthTitle
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(root.isWide ? 18 : 14)
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.editMode && !root.isPreview
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.jumpToday()
                    }
                }

                Chip {
                    visible: !root.isCurrentMonth && root.isWide
                    label: "Today"
                    onClicked: root.jumpToday()
                }

                NavBtn {
                    icon: "chevron_left"
                    fg: card.fgColor
                    bg: card.subFillColor
                    onClicked: root.prevMonth()
                }

                NavBtn {
                    icon: "chevron_right"
                    fg: card.fgColor
                    bg: card.subFillColor
                    onClicked: root.nextMonth()
                }
            }

            // Weekday initials
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 0
                columnSpacing: 0

                Repeater {
                    model: ["S", "M", "T", "W", "T", "F", "S"]

                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: card.fgMutedColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        font.weight: Theme.weightMedium
                    }
                }
            }

            // Fixed 7x6 day cells (32px desktop / 36px tab)
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                rowSpacing: 0
                columnSpacing: 0

                Repeater {
                    model: root.monthCells

                    delegate: Item {
                        id: dayCell
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(root.dayCellSize, parent.width, parent.height)
                            height: width
                            radius: width / 2
                            color: dayCell.modelData.isToday ? card.accentBg : Theme.colorTransparent

                            Text {
                                anchors.centerIn: parent
                                text: dayCell.modelData.day + ""
                                color: dayCell.modelData.isToday ? card.accentFg : (dayCell.modelData.inMonth ? card.fgColor : card.fgMutedColor)
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.dp(root.isWide ? 13 : 11)
                                font.weight: dayCell.modelData.isToday ? Theme.weightMedium : Theme.weightRegular
                                font.features: ({ "tnum": 1 })
                            }

                            Rectangle {
                                visible: dayCell.modelData.hasEvents
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Theme.borderOutline
                                width: Theme.widgetCalendarDotSize
                                height: Theme.widgetCalendarDotSize
                                radius: width / 2
                                color: dayCell.modelData.isToday ? card.accentFg : card.accentBg
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.rowSpan >= 4
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.dp(76)
                radius: Theme.dp(20)
                color: card.subFillColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spaceMd
                    spacing: Theme.dp(2)

                    Text {
                        Layout.fillWidth: true
                        text: "Up next"
                        color: card.fgMutedColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        font.weight: Theme.weightMedium
                    }
                    Repeater {
                        model: CalendarService.upcomingEvents(2)
                        delegate: Text {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.timeLabel + "  " + modelData.summary
                            color: card.fgColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        visible: CalendarService.upcomingEvents(1).length === 0
                        Layout.fillWidth: true
                        text: CalendarService.hasSources ? "No upcoming events" : "Connect a calendar to see events"
                        color: card.fgColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    WidgetGlanceCard {
        anchors.fill: parent
        visible: root.isShort
        typeId: "calendar"
        tile: root.isCompact
        tone: root.tone
        transparent: !root.showBackground
        editing: root.editMode
    }

    component NavBtn: Item {
        id: nb
        property string icon: ""
        property color fg: Theme.onSurface
        property color bg: Theme.surfaceContainerHighest
        signal clicked()

        Layout.preferredWidth: Theme.dp(root.isWide ? 28 : 22)
        Layout.preferredHeight: Theme.dp(root.isWide ? 28 : 22)

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: nb.bg

            StateLayer {
                radius: parent.radius
                layerColor: nb.fg
                hovered: nbMouse.containsMouse && !root.editMode
                pressed: nbMouse.pressed && !root.editMode
            }

            Icon {
                anchors.centerIn: parent
                name: nb.icon
                size: Theme.iconSm
                iconColor: nb.fg
            }

            MouseArea {
                id: nbMouse
                anchors.fill: parent
                enabled: !root.editMode && !root.isPreview
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: nb.clicked()
            }
        }
    }
}
