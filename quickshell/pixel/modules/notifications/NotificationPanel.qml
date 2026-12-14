import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../primitives"
import "../../services"
import "../../components"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.notificationsOpen
    property bool panelShown: false
    property bool animOpen: false
    property bool calendarExpanded: false

    IpcHandler {
        target: "notifications"
        function toggle(): void { ShellState.toggleNotificationsPanel(); }
        function open(): void { ShellState.openNotificationsPanel(); }
        function close(): void { ShellState.closeNotificationsPanel(); }
    }

    readonly property date todayDate: ClockService.currentDate
    readonly property int currentYear: todayDate.getFullYear()
    readonly property int currentMonth: todayDate.getMonth()
    readonly property int currentDay: todayDate.getDate()
    property int viewYear: currentYear
    property int viewMonth: currentMonth
    readonly property bool isCurrentMonth: viewYear === currentYear && viewMonth === currentMonth

    readonly property var calendarCells: {
        const firstDay = new Date(viewYear, viewMonth, 1);
        const startOffset = (firstDay.getDay() + 6) % 7;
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
        if (viewMonth === 0) { viewMonth = 11; viewYear -= 1; }
        else viewMonth -= 1;
    }

    function nextMonth() {
        if (viewMonth === 11) { viewMonth = 0; viewYear += 1; }
        else viewMonth += 1;
    }

    function resetToToday() {
        viewYear = currentYear;
        viewMonth = currentMonth;
    }

    Timer {
        id: hideTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) {
                root.panelShown = false;
                root.calendarExpanded = false;
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hideTimer.stop();
            resetToToday();
            NotificationService.markRead();
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => contentScope.forceActiveFocus());
        } else {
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

    visible: ConfigService.notificationsEnabled && panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {
        item: (ShellState.activePanel === "quickSettings") ? panelCard : root.contentItem
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Outside-click dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeNotificationsPanel()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.top: parent.top
        anchors.topMargin: Theme.qsTopMargin
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(Theme.notificationPanelWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.barOuterMargin * 2))
        height: panelCard.height
        transformOrigin: Item.Top
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            readonly property real maxAllowedHeight: Math.round(root.height * Theme.notificationPanelMaxRatio) - Theme.qsTopMargin

            width: parent.width
            height: Math.min(maxAllowedHeight, bodyCol.implicitHeight + Theme.spaceLg * 2)
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            clip: true
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            // Absorb clicks inside panel
            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                id: contentScope
                anchors.fill: parent
                focus: root.isOpen

                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    ShellState.closeNotificationsPanel();
                }

                ColumnLayout {
                    id: bodyCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.spaceLg
                    spacing: Theme.spaceMd

                    // 1. Compact Glance Header (Date + Weather Icon + Temp + High/Low)
                    Rectangle {
                        id: glanceHeader
                        Layout.fillWidth: true
                        implicitHeight: glanceRow.implicitHeight + Theme.spaceMd * 2
                        radius: Theme.radiusCard
                        color: Theme.glassSurfaceContainerHigh
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder

                        RowLayout {
                            id: glanceRow
                            anchors.fill: parent
                            anchors.margins: Theme.spaceMd
                            spacing: Theme.spaceMd

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: ClockService.fullDateText
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontBody
                                    font.weight: Theme.weightMedium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: ClockService.timeText + (WeatherService.areaName ? (" · " + WeatherService.areaName) : "")
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    elide: Text.ElideRight
                                }
                            }

                            RowLayout {
                                visible: WeatherService.available
                                spacing: Theme.spaceSm

                                Icon {
                                    name: WeatherService.iconName
                                    filled: true
                                    size: Theme.iconLg
                                    iconColor: Theme.primary
                                }

                                ColumnLayout {
                                    spacing: 0

                                    Text {
                                        text: WeatherService.tempC
                                        color: Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightMedium
                                        font.features: ({ "tnum": 1 })
                                    }

                                    Text {
                                        visible: WeatherService.highTempC !== "" && WeatherService.lowTempC !== ""
                                        text: "H:" + WeatherService.highTempC + " L:" + WeatherService.lowTempC
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.features: ({ "tnum": 1 })
                                    }
                                }
                            }
                        }
                    }

                    // 2. "Notifications" Header + Clear All
                    RowLayout {
                        id: notifHeader
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        Text {
                            Layout.fillWidth: true
                            text: "Notifications" + (NotificationService.history.length ? " · " + NotificationService.history.length : "")
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }

                        Pill {
                            icon: NotificationService.dnd ? "notifications_off" : "notifications_active"
                            fillColor: NotificationService.dnd ? Theme.primaryContainer : Theme.surfaceContainerHigh
                            onClicked: NotificationService.toggleDnd()
                        }

                        Pill {
                            visible: NotificationService.history.length > 0
                            label: "Clear all"
                            fillColor: Theme.surfaceContainerHighest
                            contentColor: Theme.onSurface
                            stateLayerColor: Theme.onSurface
                            onClicked: NotificationService.clearAll()
                        }
                    }

                    // 3. Scrolling NotificationList + 24px bottom fade mask
                    Item {
                        id: listWrap
                        readonly property real fixedSectionsHeight: glanceHeader.implicitHeight + notifHeader.implicitHeight + calCard.implicitHeight + Theme.spaceMd * 3 + Theme.spaceLg * 2
                        readonly property real maxListHeight: Math.max(Theme.qsStubHeight, panelCard.maxAllowedHeight - fixedSectionsHeight)

                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(maxListHeight, notifList.implicitHeight)

                        Flickable {
                            id: listFlick
                            anchors.fill: parent
                            clip: true
                            contentWidth: width
                            contentHeight: notifList.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            NotificationList {
                                id: notifList
                                width: listFlick.width
                            }
                        }

                        // 24px bottom fade overlay (shader-free)
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Theme.spaceXl
                            visible: listFlick.contentHeight > listFlick.height && !listFlick.atYEnd
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Theme.colorTransparent }
                                GradientStop { position: 1.0; color: Theme.glassSurfaceContainer }
                            }
                        }
                    }

                    // 4. Collapsible Calendar Section (collapsed by default)
                    Rectangle {
                        id: calCard
                        Layout.fillWidth: true
                        implicitHeight: calCol.implicitHeight + Theme.spaceMd * 2
                        radius: Theme.radiusCard
                        color: Theme.glassSurfaceContainerHigh
                        border.width: Theme.borderOutline
                        border.color: Theme.glassBorder

                        ColumnLayout {
                            id: calCol
                            anchors.fill: parent
                            anchors.margins: Theme.spaceMd
                            spacing: Theme.spaceSm

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Icon {
                                    name: "calendar_today"
                                    size: Theme.iconSm
                                    iconColor: Theme.primary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.calendarExpanded
                                          ? Qt.formatDateTime(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
                                          : "Calendar"
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontLabel
                                    font.weight: Theme.weightMedium
                                    elide: Text.ElideRight
                                }

                                Chip {
                                    visible: root.calendarExpanded && !root.isCurrentMonth
                                    label: "Today"
                                    selected: true
                                    onClicked: root.resetToToday()
                                }

                                Rectangle {
                                    id: calPrevBtn
                                    visible: root.calendarExpanded
                                    width: Theme.smallBtnSize
                                    height: Theme.smallBtnSize
                                    radius: height / 2
                                    color: Theme.colorTransparent
                                    activeFocusOnTab: true

                                    Keys.onReturnPressed: event => { event.accepted = true; root.prevMonth(); }
                                    Keys.onSpacePressed: event => { event.accepted = true; root.prevMonth(); }

                                    StateLayer {
                                        radius: calPrevBtn.radius
                                        hovered: cpMouse.containsMouse
                                        pressed: cpMouse.pressed
                                        focused: calPrevBtn.activeFocus
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "chevron_left"
                                        size: Theme.iconSm
                                        iconColor: Theme.onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: cpMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.prevMonth()
                                    }
                                }

                                Rectangle {
                                    id: calNextBtn
                                    visible: root.calendarExpanded
                                    width: Theme.smallBtnSize
                                    height: Theme.smallBtnSize
                                    radius: height / 2
                                    color: Theme.colorTransparent
                                    activeFocusOnTab: true

                                    Keys.onReturnPressed: event => { event.accepted = true; root.nextMonth(); }
                                    Keys.onSpacePressed: event => { event.accepted = true; root.nextMonth(); }

                                    StateLayer {
                                        radius: calNextBtn.radius
                                        hovered: cnMouse.containsMouse
                                        pressed: cnMouse.pressed
                                        focused: calNextBtn.activeFocus
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "chevron_right"
                                        size: Theme.iconSm
                                        iconColor: Theme.onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: cnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.nextMonth()
                                    }
                                }

                                Rectangle {
                                    id: calToggleBtn
                                    width: Theme.smallBtnSize
                                    height: Theme.smallBtnSize
                                    radius: height / 2
                                    color: Theme.colorTransparent
                                    activeFocusOnTab: true

                                    Keys.onReturnPressed: event => { event.accepted = true; root.calendarExpanded = !root.calendarExpanded; }
                                    Keys.onSpacePressed: event => { event.accepted = true; root.calendarExpanded = !root.calendarExpanded; }

                                    StateLayer {
                                        radius: calToggleBtn.radius
                                        hovered: ctMouse.containsMouse
                                        pressed: ctMouse.pressed
                                        focused: calToggleBtn.activeFocus
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: root.calendarExpanded ? "keyboard_arrow_up" : "keyboard_arrow_down"
                                        size: Theme.iconMd
                                        iconColor: Theme.onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: ctMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.calendarExpanded = !root.calendarExpanded
                                    }
                                }
                            }

                            GridLayout {
                                visible: root.calendarExpanded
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

                            GridLayout {
                                visible: root.calendarExpanded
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
