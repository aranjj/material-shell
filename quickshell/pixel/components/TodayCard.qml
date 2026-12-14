import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "today"
    property bool panelShown: false
    property bool animOpen: false
    property bool bodyVisible: false

    readonly property date todayDate: ClockService.currentDate
    readonly property int currentYear: todayDate.getFullYear()
    readonly property int currentMonth: todayDate.getMonth()
    readonly property int currentDay: todayDate.getDate()
    property int viewYear: currentYear
    property int viewMonth: currentMonth
    readonly property bool isCurrentMonth: viewYear === currentYear && viewMonth === currentMonth

    readonly property var calendarCells: {
        const firstDay = new Date(viewYear, viewMonth, 1);
        const startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0 .. Sunday = 6
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const prevMonthDays = new Date(viewYear, viewMonth, 0).getDate();
        const cells = [];
        for (let i = 0; i < 42; i++) {
            const idx = i - startOffset + 1;
            if (idx <= 0) {
                cells.push({ day: prevMonthDays + idx, inMonth: false, isToday: false });
            } else if (idx > daysInMonth) {
                cells.push({ day: idx - daysInMonth, inMonth: false, isToday: false });
            } else {
                const isTod = isCurrentMonth && idx === currentDay;
                cells.push({ day: idx, inMonth: true, isToday: isTod });
            }
        }
        return cells;
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    function resetToToday() {
        viewYear = currentYear;
        viewMonth = currentMonth;
    }

    onPanelShownChanged: ShellState.todayPanelShown = panelShown

    IpcHandler {
        target: "today"
        function toggle(): void { ShellState.toggleToday(); }
        function open(): void { ShellState.openToday(); }
        function close(): void {
            if (root.isOpen) ShellState.closePanel();
        }
    }

    Timer {
        id: hideTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
        }
    }

    Timer {
        id: fadeDelayTimer
        interval: Theme.todayBodyFadeDelay
        repeat: false
        onTriggered: {
            if (root.isOpen) root.bodyVisible = true;
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hideTimer.stop();
            resetToToday();
            bodyVisible = false;
            panelShown = true;
            animOpen = true;
            fadeDelayTimer.restart();
            Qt.callLater(() => contentScope.forceActiveFocus());
        } else {
            fadeDelayTimer.stop();
            bodyVisible = false;
            animOpen = false;
            hideTimer.restart();
        }
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const targetName = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        if (targetName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === targetName) return screens[i];
            }
        }
        return screens[0];
    }

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "today"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Outside-click dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // Outer width morph container (1 NumberAnimation: width 224 -> 320)
    Item {
        id: widthBox
        anchors.top: parent.top
        anchors.topMargin: Theme.barOuterMargin
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.animOpen ? Theme.todayExpandedWidth : Theme.todayCollapsedWidth
        height: heightBox.height

        Behavior on width {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Middle height morph container (1 NumberAnimation: height 28 -> content height)
        Item {
            id: heightBox
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            readonly property real expandedContentHeight: headerRow.implicitHeight + Theme.spaceLg * 2 + (bodyCol.implicitHeight > 0 ? (bodyCol.implicitHeight + Theme.spaceMd) : 0)
            height: root.animOpen ? expandedContentHeight : Theme.todayCollapsedHeight

            Behavior on height {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            // Inner card (1 NumberAnimation: radius 14 -> 28)
            Rectangle {
                id: cardBox
                anchors.fill: parent
                radius: root.animOpen ? Theme.radiusWindow : Theme.todayCollapsedRadius
                color: Theme.glassSurfaceContainer
                border.width: Theme.borderOutline
                border.color: Theme.glassBorder
                clip: true

                Behavior on radius {
                    NumberAnimation {
                        duration: Theme.durationPanel
                        easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                    }
                }

                // Absorb clicks inside card
                MouseArea {
                    anchors.fill: parent
                }

                FocusScope {
                    id: contentScope
                    anchors.fill: parent
                    focus: root.isOpen

                    Keys.onEscapePressed: event => {
                        event.accepted = true;
                        ShellState.closePanel();
                    }

                    // Header row (anchored top so position never shifts during height morph)
                    Item {
                        id: headerRow
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: Theme.spaceXs
                        anchors.leftMargin: Theme.spaceLg
                        anchors.rightMargin: Theme.spaceLg
                        implicitHeight: Theme.todayCollapsedHeight

                        Row {
                            anchors.centerIn: parent
                            spacing: Theme.spaceSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: ClockService.dateText
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                font.weight: Theme.weightMedium
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.dockDotSize
                                height: Theme.dockDotSize
                                radius: height / 2
                                color: Theme.onSurfaceVariant
                                opacity: Theme.alphaMuted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: ClockService.timeText
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                font.weight: Theme.weightMedium
                                font.features: ({ "tnum": 1 })
                            }

                            Row {
                                visible: WeatherService.available && WeatherService.tempC !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spaceXs

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.dockDotSize
                                    height: Theme.dockDotSize
                                    radius: height / 2
                                    color: Theme.onSurfaceVariant
                                    opacity: Theme.alphaMuted
                                }

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: WeatherService.iconName
                                    size: Theme.iconSm
                                    iconColor: Theme.onSurfaceVariant
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ("" + WeatherService.tempC).endsWith("°") ? WeatherService.tempC : (WeatherService.tempC + "°")
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontLabel
                                    font.weight: Theme.weightMedium
                                    font.features: ({ "tnum": 1 })
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.closePanel()
                        }
                    }

                    // Body wrapper (1 NumberAnimation: opacity, delayed 100ms on open)
                    Item {
                        id: bodyWrapper
                        anchors.top: headerRow.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: Theme.spaceMd
                        anchors.leftMargin: Theme.spaceLg
                        anchors.rightMargin: Theme.spaceLg
                        height: bodyCol.implicitHeight
                        opacity: root.bodyVisible ? 1.0 : 0.0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: root.bodyVisible ? Theme.easingEnter : Theme.easingExit
                            }
                        }

                        ColumnLayout {
                            id: bodyCol
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: Theme.spaceMd

                            // Weather Card (hidden cleanly with no error text if fetch fails)
                            Card {
                                visible: WeatherService.available
                                Layout.fillWidth: true
                                surfaceColor: Theme.surfaceContainerHigh
                                padding: Theme.spaceMd

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: Theme.spaceMd

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Theme.spaceMd

                                        Rectangle {
                                            width: Theme.todayWeatherCircleSize
                                            height: Theme.todayWeatherCircleSize
                                            radius: height / 2
                                            color: Theme.primaryContainer

                                            Icon {
                                                anchors.centerIn: parent
                                                name: WeatherService.iconName
                                                filled: true
                                                size: Theme.iconLg
                                                iconColor: Theme.onPrimaryContainer
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Text {
                                                    text: WeatherService.tempC
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontWeatherDisplay
                                                    font.weight: Theme.weightRegular
                                                    font.features: ({ "tnum": 1 })
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 0

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: WeatherService.condition || ""
                                                        color: Theme.onSurface
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        font.weight: Theme.weightMedium
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        visible: WeatherService.highTempC !== "" && WeatherService.lowTempC !== ""
                                                        Layout.fillWidth: true
                                                        text: "H: " + WeatherService.highTempC + "  L: " + WeatherService.lowTempC
                                                        color: Theme.onSurfaceVariant
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontCaption
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // 6-hour forecast strip
                                    RowLayout {
                                        visible: WeatherService.hourly6 && WeatherService.hourly6.length > 0
                                        Layout.fillWidth: true
                                        spacing: Theme.spaceXs

                                        Repeater {
                                            model: WeatherService.hourly6
                                            delegate: ColumnLayout {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: modelData.time
                                                    color: Theme.onSurfaceVariant
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontCaption
                                                    font.features: ({ "tnum": 1 })
                                                }

                                                Icon {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    name: modelData.iconName
                                                    size: Theme.iconSm
                                                    iconColor: Theme.primary
                                                }

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: modelData.tempC
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontCaption
                                                    font.weight: Theme.weightMedium
                                                    font.features: ({ "tnum": 1 })
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Calendar Card (7x6 fixed grid so height never changes)
                            Card {
                                Layout.fillWidth: true
                                surfaceColor: Theme.surfaceContainerHigh
                                padding: Theme.spaceMd

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: Theme.spaceSm

                                    // Month Title + "Today" chip + Prev/Next buttons
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Theme.spaceXs

                                        Text {
                                            Layout.fillWidth: true
                                            text: Qt.formatDateTime(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
                                            color: Theme.onSurface
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontBody
                                            font.weight: Theme.weightMedium
                                            elide: Text.ElideRight
                                        }

                                        Chip {
                                            visible: !root.isCurrentMonth
                                            label: "Today"
                                            selected: true
                                            onClicked: root.resetToToday()
                                        }

                                        Rectangle {
                                            id: prevMonthBtn
                                            width: Theme.smallBtnSize
                                            height: Theme.smallBtnSize
                                            radius: height / 2
                                            color: Theme.colorTransparent
                                            activeFocusOnTab: true

                                            Keys.onReturnPressed: event => { event.accepted = true; root.prevMonth(); }
                                            Keys.onSpacePressed: event => { event.accepted = true; root.prevMonth(); }

                                            StateLayer {
                                                radius: prevMonthBtn.radius
                                                hovered: pmMouse.containsMouse
                                                pressed: pmMouse.pressed
                                                focused: prevMonthBtn.activeFocus
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: "chevron_left"
                                                size: Theme.iconMd
                                                iconColor: Theme.onSurfaceVariant
                                            }

                                            MouseArea {
                                                id: pmMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.prevMonth()
                                            }
                                        }

                                        Rectangle {
                                            id: nextMonthBtn
                                            width: Theme.smallBtnSize
                                            height: Theme.smallBtnSize
                                            radius: height / 2
                                            color: Theme.colorTransparent
                                            activeFocusOnTab: true

                                            Keys.onReturnPressed: event => { event.accepted = true; root.nextMonth(); }
                                            Keys.onSpacePressed: event => { event.accepted = true; root.nextMonth(); }

                                            StateLayer {
                                                radius: nextMonthBtn.radius
                                                hovered: nmMouse.containsMouse
                                                pressed: nmMouse.pressed
                                                focused: nextMonthBtn.activeFocus
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: "chevron_right"
                                                size: Theme.iconMd
                                                iconColor: Theme.onSurfaceVariant
                                            }

                                            MouseArea {
                                                id: nmMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.nextMonth()
                                            }
                                        }
                                    }

                                    // Weekday headers (Monday - Sunday)
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 7
                                        columnSpacing: 0
                                        rowSpacing: 0

                                        Repeater {
                                            model: ["M", "T", "W", "T", "F", "S", "S"]
                                            delegate: Text {
                                                required property string modelData
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                                font.weight: Theme.weightMedium
                                            }
                                        }
                                    }

                                    // Fixed 7x6 calendar grid (42 cells)
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 7
                                        columnSpacing: 0
                                        rowSpacing: Theme.spaceXs

                                        Repeater {
                                            model: root.calendarCells
                                            delegate: Item {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Theme.todayCalendarCellSize

                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: Theme.todayCalendarCellSize
                                                    height: Theme.todayCalendarCellSize
                                                    radius: height / 2
                                                    color: modelData.isToday ? Theme.primary : Theme.colorTransparent

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "" + modelData.day
                                                        color: modelData.isToday
                                                               ? Theme.onPrimary
                                                               : (modelData.inMonth ? Theme.onSurface : Theme.onSurfaceVariant)
                                                        opacity: (!modelData.isToday && !modelData.inMonth) ? Theme.alphaDisabled : 1.0
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        font.weight: modelData.isToday ? Theme.weightMedium : Theme.weightRegular
                                                        font.features: ({ "tnum": 1 })
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
