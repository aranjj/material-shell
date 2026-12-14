import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "liveWidgets"
    property bool panelShown: false
    property bool animOpen: false
    property bool editMode: false

    readonly property var widgetCatalog: [
        { id: "weather", title: "Weather & Forecast", desc: "4×2 · Current conditions & 6-hour strip", icon: "partly_cloudy_day", colSpan: 2, rowHeight: Theme.widgetHeight4x2 },
        { id: "upnext", title: "Up Next", desc: "4×1 · Next forecast, media, or charging ETA", icon: "event", colSpan: 2, rowHeight: Theme.widgetHeight4x1 },
        { id: "system", title: "System Telemetry", desc: "4×2 · Live CPU, memory, thermals & uptime", icon: "memory", colSpan: 2, rowHeight: Theme.widgetHeight4x2 },
        { id: "media", title: "Now Playing", desc: "4×2 · Album art & playback controls", icon: "music_note", colSpan: 2, rowHeight: Theme.widgetHeight4x2 },
        { id: "power", title: "Battery & Power", desc: "2×2 · Charge level & power profile", icon: "battery_charging_full", colSpan: 1, rowHeight: Theme.widgetHeight2x2 },
        { id: "network", title: "Wi-Fi & Network", desc: "2×2 · Active connection & signal", icon: "network_wifi", colSpan: 1, rowHeight: Theme.widgetHeight2x2 }
    ]

    function widgetMeta(id) {
        for (let i = 0; i < widgetCatalog.length; i++) {
            if (widgetCatalog[i].id === id) return widgetCatalog[i];
        }
        return { id: id, title: id, desc: "", icon: "widgets", colSpan: 2, rowHeight: Theme.widgetHeight4x1 };
    }

    readonly property var activeWidgetIds: {
        const list = ConfigService.widgetPages;
        return Array.isArray(list) ? list : ["weather", "upnext", "system"];
    }

    readonly property var addableWidgets: {
        const cur = activeWidgetIds;
        const out = [];
        for (let i = 0; i < widgetCatalog.length; i++) {
            if (cur.indexOf(widgetCatalog[i].id) === -1) {
                out.push(widgetCatalog[i]);
            }
        }
        return out;
    }

    IpcHandler {
        target: "livewidgets"
        function toggle(): void { ShellState.toggleLiveWidgets(); }
        function open(): void { ShellState.openLiveWidgets(); }
        function close(): void { ShellState.closePanel(); }
    }

    IpcHandler {
        target: "widgets"
        function next(): void { ShellState.widgetNext(); }
        function prev(): void { ShellState.widgetPrev(); }
    }

    Binding {
        target: SystemInfoService
        property: "panelWantsTelemetry"
        value: root.isOpen && root.activeWidgetIds.indexOf("system") !== -1
    }

    Binding {
        target: MediaService
        property: "positionPollingActive"
        value: root.isOpen && MediaService.hasPlayer
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            editMode = false;
            SystemInfoService.refreshUptime();
            panelShown = true;
            animOpen = true;
        } else {
            editMode = false;
            animOpen = false;
            exitTimer.restart();
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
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
    WlrLayershell.namespace: "pixel-live-widgets"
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

    // Outer scale container matching AssistantPanel height (top bar -> bottom shelf)
    Item {
        id: scaleBox
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.topMargin: Theme.qsTopMargin
        anchors.bottomMargin: Theme.assistantBottomMargin
        anchors.leftMargin: Theme.barOuterMargin
        width: Math.min(Theme.assistantPanelWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.barOuterMargin * 2))
        transformOrigin: Item.BottomLeft
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner panel card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            anchors.fill: parent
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
                anchors.fill: parent
                focus: root.isOpen
                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    if (root.editMode) root.editMode = false;
                    else ShellState.closePanel();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                // Header: At a Glance + Date + Edit / Done + btop
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: "At a Glance"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontTitle
                            font.weight: Theme.weightMedium
                        }

                        Text {
                            text: ClockService.dateText + " · " + ClockService.timeText
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            font.weight: Theme.weightRegular
                        }
                    }

                    Pill {
                        icon: root.editMode ? "check" : "tune"
                        iconFilled: root.editMode
                        label: root.editMode ? "Done" : "Edit"
                        fillColor: root.editMode ? Theme.primary : Theme.glassSurfaceContainerHighest
                        contentColor: root.editMode ? Theme.onPrimary : Theme.onSurface
                        stateLayerColor: root.editMode ? Theme.onPrimary : Theme.onSurface
                        onClicked: root.editMode = !root.editMode
                    }

                    Pill {
                        visible: !root.editMode
                        icon: "monitoring"
                        label: "btop"
                        fillColor: Theme.glassSurfaceContainerHighest
                        contentColor: Theme.onSurface
                        onClicked: {
                            ShellState.closePanel();
                            SystemInfoService.openSystemMonitor();
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: widgetsCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: widgetsCol
                        width: parent.width
                        spacing: Theme.spaceMd

                        // Empty state if user removed all widgets
                        Rectangle {
                            visible: root.activeWidgetIds.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.widgetHeight4x1
                            radius: Theme.widgetCardRadius
                            color: Theme.glassSurfaceContainerHigh
                            border.width: Theme.borderOutline
                            border.color: Theme.glassBorder

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spaceXs

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "No widgets added"
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontBody
                                    font.weight: Theme.weightMedium
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Tap Edit to add Weather, Telemetry, or Media widgets"
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }

                        // Android 4-column style Widget Grid (4x1, 2x2, 4x2 buckets, 28dp radius, 16dp inner padding)
                        GridLayout {
                            id: widgetGrid
                            visible: root.activeWidgetIds.length > 0
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Theme.spaceMd
                            rowSpacing: Theme.spaceMd

                            Repeater {
                                model: root.activeWidgetIds
                                delegate: Item {
                                    id: widgetSlot
                                    required property string modelData
                                    required property int index
                                    readonly property var meta: root.widgetMeta(modelData)

                                    Layout.fillWidth: true
                                    Layout.columnSpan: meta.colSpan
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: meta.rowHeight

                                    Loader {
                                        id: activeCardLoader
                                        anchors.fill: parent
                                        sourceComponent: {
                                            if (widgetSlot.modelData === "weather") return weatherComp;
                                            if (widgetSlot.modelData === "upnext") return upnextComp;
                                            if (widgetSlot.modelData === "system") return systemComp;
                                            if (widgetSlot.modelData === "media") return mediaComp;
                                            if (widgetSlot.modelData === "power") return powerComp;
                                            if (widgetSlot.modelData === "network") return networkComp;
                                            return upnextComp;
                                        }
                                    }

                                    // iPhone-style Edit Controls Overlay (Move Up/Down + Remove)
                                    Row {
                                        visible: root.editMode
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: Theme.spaceSm
                                        spacing: Theme.spaceXs
                                        z: 10

                                        SmallEditBtn {
                                            visible: widgetSlot.index > 0
                                            btnIcon: "arrow_upward"
                                            bgColor: Theme.glassSurfaceContainerHighest
                                            fgColor: Theme.onSurface
                                            onTriggered: ConfigService.moveWidgetPage(widgetSlot.index, widgetSlot.index - 1)
                                        }

                                        SmallEditBtn {
                                            visible: widgetSlot.index < (root.activeWidgetIds.length - 1)
                                            btnIcon: "arrow_downward"
                                            bgColor: Theme.glassSurfaceContainerHighest
                                            fgColor: Theme.onSurface
                                            onTriggered: ConfigService.moveWidgetPage(widgetSlot.index, widgetSlot.index + 1)
                                        }

                                        SmallEditBtn {
                                            btnIcon: "remove"
                                            bgColor: Theme.errorContainer
                                            fgColor: Theme.onErrorContainer
                                            onTriggered: ConfigService.removeWidgetPage(widgetSlot.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // iPhone-style Add Widgets Drawer Section (shown in Edit Mode)
                        ColumnLayout {
                            visible: root.editMode && root.addableWidgets.length > 0
                            Layout.fillWidth: true
                            Layout.topMargin: Theme.spaceSm
                            spacing: Theme.spaceSm

                            Text {
                                text: "ADD WIDGETS"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.weight: Theme.weightMedium
                            }

                            Repeater {
                                model: root.addableWidgets
                                delegate: Rectangle {
                                    id: addRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Theme.tileHeight + Theme.spaceSm
                                    radius: Theme.radiusCard
                                    color: Theme.glassSurfaceContainerHigh
                                    border.width: Theme.borderOutline
                                    border.color: Theme.glassBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: Theme.spaceMd
                                        spacing: Theme.spaceMd

                                        Rectangle {
                                            Layout.preferredWidth: Theme.liveWidgetBadgeSize
                                            Layout.preferredHeight: Theme.liveWidgetBadgeSize
                                            radius: Theme.widgetCardInnerRadius
                                            color: Theme.secondaryContainer

                                            Icon {
                                                anchors.centerIn: parent
                                                name: addRow.modelData.icon
                                                filled: true
                                                size: Theme.iconMd
                                                iconColor: Theme.onSecondaryContainer
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            Text {
                                                Layout.fillWidth: true
                                                text: addRow.modelData.title
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: addRow.modelData.desc
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                                elide: Text.ElideRight
                                            }
                                        }

                                        SmallEditBtn {
                                            btnIcon: "add"
                                            bgColor: Theme.primaryContainer
                                            fgColor: Theme.onPrimaryContainer
                                            onTriggered: ConfigService.addWidgetPage(addRow.modelData.id)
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

    // ── Modular Android-Sized Widget Cards (28dp radius, 16dp internal padding, 12dp concentric inner) ─
    Component {
        id: weatherComp

        Rectangle {
            radius: Theme.widgetCardRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceMd

                    Rectangle {
                        Layout.preferredWidth: Theme.todayWeatherCircleSize
                        Layout.preferredHeight: Theme.todayWeatherCircleSize
                        radius: Theme.widgetCardInnerRadius
                        color: Theme.primaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: WeatherService.iconName
                            filled: true
                            size: Theme.iconLg
                            iconColor: Theme.onPrimaryContainer
                        }
                    }

                    Text {
                        text: WeatherService.available ? (WeatherService.tempC || "--°") : "--°"
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontWidgetMetric
                        font.weight: Theme.weightRegular
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: WeatherService.available ? (WeatherService.condition || "Weather") : "Weather unavailable"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: {
                                if (!WeatherService.available) return "Waiting for location";
                                const hl = (WeatherService.highTempC && WeatherService.lowTempC)
                                    ? ("H:" + WeatherService.highTempC + " L:" + WeatherService.lowTempC)
                                    : "";
                                if (hl && WeatherService.areaName) return hl + " · " + WeatherService.areaName;
                                return hl || WeatherService.areaName || "";
                            }
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    visible: WeatherService.available && WeatherService.hourly6 && WeatherService.hourly6.length > 0
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Repeater {
                        model: WeatherService.hourly6 || []
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.tileHeight
                            radius: Theme.widgetCardInnerRadius
                            color: Theme.glassSurfaceContainer

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spaceXs

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.time || ""
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }

                                Icon {
                                    Layout.alignment: Qt.AlignHCenter
                                    name: modelData.iconName || "partly_cloudy_day"
                                    filled: true
                                    size: Theme.iconSm
                                    iconColor: Theme.primary
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.tempC || ""
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Theme.weightMedium
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: upnextComp

        Rectangle {
            radius: Theme.widgetCardRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            RowLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                Rectangle {
                    Layout.preferredWidth: Theme.dockButtonSize
                    Layout.preferredHeight: Theme.dockButtonSize
                    radius: Theme.widgetCardInnerRadius
                    color: Theme.secondaryContainer

                    Icon {
                        anchors.centerIn: parent
                        name: MediaService.hasPlayer ? "music_note" : "event"
                        filled: true
                        size: Theme.iconLg
                        iconColor: Theme.onSecondaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (MediaService.hasPlayer) return MediaService.title || MediaService.identity || "Up Next";
                            if (BatteryService.present && BatteryService.charging) return BatteryService.percentage + "% · Charging";
                            return ClockService.dateText;
                        }
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (MediaService.hasPlayer) return MediaService.artist || MediaService.identity || "Now Playing";
                            const nh = (WeatherService.hourly6 && WeatherService.hourly6.length > 0) ? WeatherService.hourly6[0] : null;
                            return nh ? ("Next " + (nh.time || "") + " · " + (nh.tempC || "")) : ClockService.timeText;
                        }
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Component {
        id: systemComp

        Rectangle {
            radius: Theme.widgetCardRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Rectangle {
                        Layout.preferredWidth: Theme.smallBtnSize
                        Layout.preferredHeight: Theme.smallBtnSize
                        radius: Theme.widgetCardInnerRadius
                        color: Theme.secondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: "memory"
                            filled: true
                            size: Theme.iconSm
                            iconColor: Theme.onSecondaryContainer
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "System Telemetry"
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightMedium
                    }

                    Rectangle {
                        visible: SystemInfoService.tempC > 0
                        implicitWidth: tempTxt.implicitWidth + Theme.spaceMd
                        implicitHeight: Theme.toastBadgeHeight
                        radius: height / 2
                        color: Theme.primaryContainer

                        Text {
                            id: tempTxt
                            anchors.centerIn: parent
                            text: SystemInfoService.tempC + "°C"
                            color: Theme.onPrimaryContainer
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            font.weight: Theme.weightMedium
                            font.features: ({ "tnum": 1 })
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "CPU Load"
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                        }
                        Text {
                            text: SystemInfoService.cpuPercent + "%"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            font.weight: Theme.weightMedium
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    TelemetryBar {
                        Layout.fillWidth: true
                        ratio: SystemInfoService.cpuPercent / 100.0
                        fillColor: Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Memory" + (SystemInfoService.memTotal ? (" (" + SystemInfoService.memTotal + ")") : "")
                            color: Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideRight
                        }
                        Text {
                            text: SystemInfoService.ramPercent + "%"
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            font.weight: Theme.weightMedium
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    TelemetryBar {
                        Layout.fillWidth: true
                        ratio: SystemInfoService.ramPercent / 100.0
                        fillColor: Theme.primary
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    visible: SystemInfoService.uptimeText !== "" || SystemInfoService.kernelVersion !== ""
                    Layout.fillWidth: true
                    text: {
                        const parts = [];
                        if (SystemInfoService.uptimeText) parts.push("Up " + SystemInfoService.uptimeText);
                        if (SystemInfoService.kernelVersion) parts.push("Kernel " + SystemInfoService.kernelVersion);
                        return parts.join(" · ");
                    }
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }

    Component {
        id: mediaComp

        ClippingRectangle {
            id: mediaCard
            readonly property bool hasArt: mediaBgArt.visible
            readonly property color fgColor: hasArt ? Theme.mediaOnArt : Theme.onTertiaryContainer
            readonly property color fgSubColor: hasArt ? Theme.mediaOnArtSub : Theme.onTertiaryContainer

            radius: Theme.widgetCardRadius
            color: Theme.tertiaryContainer

            Image {
                id: mediaBgArt
                anchors.fill: parent
                source: MediaService.hasPlayer ? MediaService.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: MediaService.hasPlayer && MediaService.artUrl !== "" && status === Image.Ready
            }

            Rectangle {
                anchors.fill: parent
                visible: mediaCard.hasArt
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.mediaScrimTop }
                    GradientStop { position: 1.0; color: Theme.mediaScrimBottom }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.widgetCardRadius
                color: Theme.colorTransparent
                border.width: Theme.borderOutline
                border.color: Theme.glassBorder
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceMd

                    Rectangle {
                        Layout.preferredWidth: Theme.dockButtonSize
                        Layout.preferredHeight: Theme.dockButtonSize
                        radius: Theme.widgetCardInnerRadius
                        color: mediaCard.hasArt ? Theme.mediaPlayFill : Theme.surfaceContainerHighest

                        Icon {
                            anchors.centerIn: parent
                            name: "music_note"
                            filled: true
                            size: Theme.iconMd
                            iconColor: mediaCard.hasArt ? Theme.mediaPlayIcon : Theme.onTertiaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: MediaService.hasPlayer ? (MediaService.title || MediaService.identity || "Playing Media") : "No active media player"
                            color: mediaCard.fgColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: MediaService.hasPlayer ? (MediaService.artist || MediaService.identity || "") : "Play audio or video to control it here"
                            visible: text !== ""
                            color: mediaCard.fgSubColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontMediaArtist
                            elide: Text.ElideRight
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    visible: MediaService.hasPlayer
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    SmallEditBtn {
                        btnIcon: "skip_previous"
                        bgColor: Theme.colorTransparent
                        fgColor: mediaCard.fgColor
                        enabled: MediaService.canGoPrevious
                        onTriggered: MediaService.previous()
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: Theme.mediaPlayButtonSize
                        height: Theme.mediaPlayButtonSize
                        radius: MediaService.playing ? Theme.widgetCardInnerRadius : (height / 2)
                        color: Theme.primary

                        Behavior on radius {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }

                        StateLayer {
                            radius: parent.radius
                            hovered: plMouse.containsMouse
                            pressed: plMouse.pressed
                            enabled: MediaService.canTogglePlaying
                            layerColor: Theme.onPrimary
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: MediaService.playing ? "pause" : "play_arrow"
                            filled: true
                            size: Theme.iconMd
                            iconColor: Theme.onPrimary
                        }

                        MouseArea {
                            id: plMouse
                            anchors.fill: parent
                            enabled: MediaService.canTogglePlaying
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: MediaService.togglePlaying()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SmallEditBtn {
                        btnIcon: "skip_next"
                        bgColor: Theme.colorTransparent
                        fgColor: mediaCard.fgColor
                        enabled: MediaService.canGoNext
                        onTriggered: MediaService.next()
                    }
                }
            }
        }
    }

    Component {
        id: powerComp

        Rectangle {
            radius: Theme.widgetCardRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceSm

                RowLayout {
                    Layout.fillWidth: true

                    Rectangle {
                        Layout.preferredWidth: Theme.liveWidgetBadgeSize
                        Layout.preferredHeight: Theme.liveWidgetBadgeSize
                        radius: Theme.widgetCardInnerRadius
                        color: BatteryService.low ? Theme.errorContainer : Theme.primaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: BatteryService.charging ? "battery_charging_full" : "battery_std"
                            filled: true
                            size: Theme.iconMd
                            iconColor: BatteryService.low ? Theme.onErrorContainer : Theme.onPrimaryContainer
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SmallEditBtn {
                        visible: PowerProfileService.available
                        btnIcon: PowerProfileService.profile === "performance" ? "bolt" : (PowerProfileService.profile === "power-saver" ? "eco" : "balance")
                        bgColor: Theme.glassSurfaceContainer
                        fgColor: Theme.primary
                        onTriggered: PowerProfileService.cycle()
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    text: BatteryService.present ? (BatteryService.percentage + "%") : "AC"
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontWidgetMetric
                    font.weight: Theme.weightRegular
                    font.features: ({ "tnum": 1 })
                }

                Text {
                    Layout.fillWidth: true
                    text: (BatteryService.charging ? "Charging · " : "") + (PowerProfileService.available ? PowerProfileService.profile : "Battery")
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }

    Component {
        id: networkComp

        Rectangle {
            radius: Theme.widgetCardRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceSm

                RowLayout {
                    Layout.fillWidth: true

                    Rectangle {
                        Layout.preferredWidth: Theme.liveWidgetBadgeSize
                        Layout.preferredHeight: Theme.liveWidgetBadgeSize
                        radius: Theme.widgetCardInnerRadius
                        color: Theme.secondaryContainer

                        Icon {
                            anchors.centerIn: parent
                            name: NetworkService.connected ? "network_wifi" : "wifi_off"
                            filled: true
                            size: Theme.iconMd
                            iconColor: Theme.onSecondaryContainer
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SmallEditBtn {
                        btnIcon: "open_in_new"
                        bgColor: Theme.glassSurfaceContainer
                        fgColor: Theme.onSurfaceVariant
                        onTriggered: ShellState.toggleQuickSettings("wifi", root.screen ? root.screen.name : "")
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    text: NetworkService.connected ? NetworkService.ssid : (NetworkService.ethernetConnected ? "Ethernet" : "Offline")
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: NetworkService.connected ? ("Signal " + NetworkService.signal + "%") : (NetworkService.wifiEnabled ? "Wi-Fi on" : "Wi-Fi off")
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }

    component SmallEditBtn: Rectangle {
        id: eb
        property string btnIcon: ""
        property color bgColor: Theme.glassSurfaceContainerHighest
        property color fgColor: Theme.onSurface
        signal triggered()

        width: Theme.widgetArrowSize
        height: Theme.widgetArrowSize
        radius: height / 2
        color: eb.bgColor
        opacity: enabled ? 1.0 : Theme.alphaDisabled

        StateLayer {
            radius: eb.radius
            hovered: ebMouse.containsMouse
            pressed: ebMouse.pressed
            enabled: eb.enabled
            layerColor: eb.fgColor
        }

        Icon {
            anchors.centerIn: parent
            name: eb.btnIcon
            size: Theme.iconSm
            iconColor: eb.fgColor
        }

        MouseArea {
            id: ebMouse
            anchors.fill: parent
            enabled: eb.enabled
            hoverEnabled: enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: eb.triggered()
        }
    }

    component TelemetryBar: Item {
        id: bar
        property real ratio: 0
        property color fillColor: Theme.primary
        readonly property real clamped: Math.max(0, Math.min(1, ratio))

        height: Theme.telemetryBarHeight

        Rectangle {
            id: fillSeg
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: bar.clamped > Theme.sliderActiveEpsilon
                   ? Math.min(bar.width, Math.max(bar.height, bar.width * bar.clamped))
                   : 0
            radius: height / 2
            color: bar.fillColor

            Behavior on width {
                NumberAnimation {
                    duration: Theme.durationState
                    easing.type: Theme.easingEnter
                }
            }
        }

        Rectangle {
            readonly property real gap: fillSeg.width > 0 ? Theme.spaceXs : 0
            readonly property real startX: fillSeg.width + gap
            visible: bar.width - startX > 1
            x: startX
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(0, bar.width - startX)
            radius: Math.min(height / 2, width / 2)
            color: Theme.glassSurfaceContainerHighest
        }
    }
}
