import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"
import "../modules/widgets"

Rectangle {
    id: root

    property string screenName: ""
    property int currentIndex: 0
    property bool showingA: true
    property string pageAId: "weather"
    property string pageBId: "weather"
    property real dragOffsetX: 0

    readonly property bool panelOpen: ShellState.activePanel === "liveWidgets"
    readonly property var pages: {
        const entries = WidgetsService.pillEntries || [];
        if (entries.length > 0) return entries.map(e => e.id);
        // Show a useful summary while saved pill pages are loading, or if none are pinned.
        return ["weather"];
    }
    readonly property string activePageId: {
        if (pages.length === 0) return "weather";
        const idx = Math.max(0, Math.min(pages.length - 1, currentIndex));
        return "" + pages[idx];
    }
    readonly property var activeInstance: WidgetsService.findInstance(activePageId)

    onPagesChanged: {
        if (currentIndex >= pages.length) currentIndex = Math.max(0, pages.length - 1);
        if (showingA) pageAId = activePageId;
        else pageBId = activePageId;
    }

    Component.onCompleted: {
        pageAId = activePageId;
        pageBId = activePageId;
    }

    function pageData(id) {
        const inst = WidgetsService.findInstance(id);
        if (inst) {
            const sum = WidgetRegistry.pillSummaryFor(inst);
            if (sum) {
                let bg = Theme.secondaryContainer;
                let fg = Theme.onSecondaryContainer;
                if (inst.tone === "primary" || inst.type === "weather") {
                    bg = Theme.primaryContainer;
                    fg = Theme.onPrimaryContainer;
                } else if (inst.tone === "tertiary" || inst.type === "media") {
                    bg = Theme.tertiaryContainer;
                    fg = Theme.onTertiaryContainer;
                }
                return {
                    id: id,
                    kind: inst.type,
                    icon: sum.icon || "widgets",
                    artUrl: (inst.type === "media" && MediaService.hasPlayer) ? (MediaService.artUrl || "") : "",
                    bgColor: bg,
                    fgColor: fg,
                    line1: sum.line1 || "",
                    line2: sum.line2 || ""
                };
            }
        }
        if (id === "weather") {
            return {
                id: "weather",
                kind: "weather",
                icon: WeatherService.iconName,
                artUrl: "",
                bgColor: Theme.primaryContainer,
                fgColor: Theme.onPrimaryContainer,
                line1: WeatherService.available
                       ? ((WeatherService.tempC ? (WeatherService.tempC + " · ") : "") + (WeatherService.condition || "Weather"))
                       : "Weather",
                line2: WeatherService.available
                       ? ((WeatherService.highTempC && WeatherService.lowTempC)
                          ? ("H:" + WeatherService.highTempC + " L:" + WeatherService.lowTempC + (WeatherService.areaName ? (" · " + WeatherService.areaName) : ""))
                          : (WeatherService.areaName || "Tap for forecast"))
                       : "Tap to open At a Glance"
            };
        }
        if (id === "upnext") {
            if (MediaService.hasPlayer) {
                return {
                    id: "upnext",
                    icon: "music_note",
                    artUrl: MediaService.artUrl || "",
                    bgColor: Theme.tertiaryContainer,
                    fgColor: Theme.onTertiaryContainer,
                    line1: MediaService.title || MediaService.identity || "Up Next",
                    line2: MediaService.artist || MediaService.identity || (MediaService.playing ? "Playing now" : "Paused")
                };
            }
            if (BatteryService.present && (BatteryService.charging || BatteryService.low)) {
                const secs = BatteryService.charging ? BatteryService.timeToFull : BatteryService.timeToEmpty;
                let rem = "";
                if (secs > 60) {
                    const h = Math.floor(secs / 3600);
                    const m = Math.floor((secs % 3600) / 60);
                    rem = h > 0 ? (h + "h " + m + "m") : (m + "m");
                }
                return {
                    id: "upnext",
                    icon: BatteryService.charging ? "battery_charging_full" : "battery_alert",
                    artUrl: "",
                    bgColor: BatteryService.low ? Theme.errorContainer : Theme.primaryContainer,
                    fgColor: BatteryService.low ? Theme.onErrorContainer : Theme.onPrimaryContainer,
                    line1: BatteryService.percentage + "% · " + (BatteryService.charging ? "Charging" : "Low battery"),
                    line2: rem ? (rem + " remaining") : (PowerProfileService.available ? PowerProfileService.profile : "Power status")
                };
            }
            const nextHr = (WeatherService.hourly6 && WeatherService.hourly6.length > 0) ? WeatherService.hourly6[0] : null;
            return {
                id: "upnext",
                icon: "event",
                artUrl: "",
                bgColor: Theme.secondaryContainer,
                fgColor: Theme.onSecondaryContainer,
                line1: ClockService.dateText,
                line2: nextHr ? ("Up next " + (nextHr.time || "") + " · " + (nextHr.tempC || "")) : (ClockService.timeText + " · At a Glance")
            };
        }
        if (id === "system") {
            const tPart = SystemInfoService.tempC > 0 ? (SystemInfoService.tempC + "°C · ") : "";
            return {
                id: "system",
                kind: "system",
                icon: "memory",
                artUrl: "",
                bgColor: Theme.secondaryContainer,
                fgColor: Theme.onSecondaryContainer,
                line1: "CPU " + SystemInfoService.cpuPercent + "% · RAM " + SystemInfoService.ramPercent + "%",
                line2: tPart + (PowerProfileService.available ? PowerProfileService.profile : "Telemetry")
            };
        }
        if (id === "media") {
            return {
                id: "media",
                icon: "music_note",
                artUrl: MediaService.hasPlayer ? (MediaService.artUrl || "") : "",
                bgColor: Theme.tertiaryContainer,
                fgColor: Theme.onTertiaryContainer,
                line1: MediaService.hasPlayer ? (MediaService.title || MediaService.identity || "Now Playing") : "No media playing",
                line2: MediaService.hasPlayer ? (MediaService.artist || MediaService.identity || "Tap for controls") : "Start playback to control"
            };
        }
        if (id === "power") {
            const secs = BatteryService.charging ? BatteryService.timeToFull : BatteryService.timeToEmpty;
            let rem = "";
            if (secs > 60) {
                const h = Math.floor(secs / 3600);
                const m = Math.floor((secs % 3600) / 60);
                rem = h > 0 ? (h + "h " + m + "m") : (m + "m");
            }
            return {
                id: "power",
                icon: BatteryService.charging ? "battery_charging_full" : "battery_std",
                artUrl: "",
                bgColor: BatteryService.low ? Theme.errorContainer : Theme.primaryContainer,
                fgColor: BatteryService.low ? Theme.onErrorContainer : Theme.onPrimaryContainer,
                line1: BatteryService.present ? (BatteryService.percentage + "% · " + (BatteryService.charging ? "Charging" : "Battery")) : "Power",
                line2: rem ? (rem + (PowerProfileService.available ? (" · " + PowerProfileService.profile) : "")) : (PowerProfileService.available ? PowerProfileService.profile : "Power status")
            };
        }
        if (id === "network") {
            return {
                id: "network",
                icon: NetworkService.connected ? "network_wifi" : "wifi_off",
                artUrl: "",
                bgColor: Theme.secondaryContainer,
                fgColor: Theme.onSecondaryContainer,
                line1: NetworkService.connected ? NetworkService.ssid : (NetworkService.ethernetConnected ? "Ethernet" : "Disconnected"),
                line2: NetworkService.connected ? ("Signal " + NetworkService.signal + "%") : (NetworkService.wifiEnabled ? "Wi-Fi on" : "Wi-Fi off")
            };
        }
        return {
            id: id,
            icon: "widgets",
            artUrl: "",
            bgColor: Theme.primaryContainer,
            fgColor: Theme.onPrimaryContainer,
            line1: id,
            line2: "Tap to expand"
        };
    }

    function switchToIndex(nextIdx, dirHint) {
        if (pages.length <= 1) return;
        let target = nextIdx;
        if (ConfigService.widgetsWrap) {
            target = ((target % pages.length) + pages.length) % pages.length;
        } else {
            target = Math.max(0, Math.min(pages.length - 1, target));
        }
        if (target === currentIndex) return;

        const dir = dirHint !== undefined ? dirHint : (target > currentIndex ? 1 : -1);
        const shift = Theme.widgetSlideOffset;
        const incomingSlot = showingA ? slotB : slotA;
        const outgoingSlot = showingA ? slotA : slotB;
        const incomingFade = showingA ? slotBFade : slotAFade;
        const outgoingFade = showingA ? slotAFade : slotBFade;

        currentIndex = target;
        if (showingA) pageBId = activePageId;
        else pageAId = activePageId;

        // Position incoming on opposite side without animating, then slide/fade in
        incomingSlot.animEnabled = false;
        incomingFade.animEnabled = false;
        incomingSlot.x = dir * shift;
        incomingFade.opacity = 0.0;
        incomingSlot.animEnabled = true;
        incomingFade.animEnabled = true;

        showingA = !showingA;

        outgoingSlot.x = -dir * shift;
        outgoingFade.opacity = 0.0;
        incomingSlot.x = 0;
        incomingFade.opacity = 1.0;
    }

    function next() {
        switchToIndex(currentIndex + 1, 1);
    }

    function prev() {
        switchToIndex(currentIndex - 1, -1);
    }

    function expand() {
        ShellState.toggleLiveWidgets(root.screenName);
    }

    Binding {
        target: SystemInfoService
        property: "pillWantsTelemetry"
        value: root.visible && ConfigService.widgetsEnabled && (root.activePageId === "system" || Boolean(root.activeInstance && root.activeInstance.type === "system"))
    }

    Connections {
        target: ShellState
        function onWidgetNextRequested() {
            if (root.visible && !root.panelOpen) root.next();
        }
        function onWidgetPrevRequested() {
            if (root.visible && !root.panelOpen) root.prev();
        }
    }

    width: Theme.launcherPillWidth
    height: Theme.launcherPillHeight
    radius: height / 2
    color: root.panelOpen
        ? Qt.rgba(Theme.primaryContainer.r, Theme.primaryContainer.g, Theme.primaryContainer.b, Theme.glassPanelAlpha)
        : Theme.islandFill
    Behavior on color { ColorAnimation { duration: Theme.durationState } }
    scale: bodyTap.pressed ? 0.985 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
    border.width: Theme.borderOutline
    border.color: Theme.islandEdge
    activeFocusOnTab: true

    Keys.onLeftPressed: event => { event.accepted = true; root.prev(); }
    Keys.onRightPressed: event => { event.accepted = true; root.next(); }
    Keys.onReturnPressed: event => { event.accepted = true; root.expand(); }
    Keys.onSpacePressed: event => { event.accepted = true; root.expand(); }
    Keys.onEscapePressed: event => { event.accepted = true; root.focus = false; }

    HoverHandler {
        id: pillHover
    }

    StateLayer {
        radius: root.radius
        hovered: pillHover.hovered
        pressed: bodyTap.pressed
        focused: root.activeFocus
    }

    // Main interaction region (dots have their own hit region on the right)
    Item {
        id: bodyInteract
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: pagerRow.visible ? pagerRow.left : parent.right

        property real _lastDragX: 0
        property double _lastDragMs: 0
        property real _velocityX: 0
        property real _wheelAccumX: 0

        Timer {
            id: wheelCooldown
            interval: Theme.durationWidgetWheelCooldown
            repeat: false
        }

        TapHandler {
            id: bodyTap
            acceptedButtons: Qt.LeftButton
            onTapped: root.expand()
        }

        DragHandler {
            id: bodyDrag
            target: null
            xAxis.enabled: true
            yAxis.enabled: false
            dragThreshold: Theme.spaceXs

            onActiveChanged: {
                if (active) {
                    bodyInteract._lastDragX = 0;
                    bodyInteract._lastDragMs = Date.now();
                    bodyInteract._velocityX = 0;
                } else {
                    const dx = root.dragOffsetX;
                    const vel = bodyInteract._velocityX;
                    const commit = Math.abs(dx) > Theme.widgetDragThreshold
                                || (Math.abs(vel) > Theme.widgetDragVelocityThreshold && Math.abs(dx) > Theme.spaceSm);
                    root.dragOffsetX = 0;
                    if (commit) {
                        if (dx < 0) root.next();
                        else if (dx > 0) root.prev();
                    }
                }
            }

            onTranslationChanged: {
                if (!active) return;
                const now = Date.now();
                const dt = Math.max(1, now - bodyInteract._lastDragMs);
                const curX = translation.x;
                bodyInteract._velocityX = ((curX - bodyInteract._lastDragX) * 1000) / dt;
                bodyInteract._lastDragX = curX;
                bodyInteract._lastDragMs = now;
                root.dragOffsetX = curX;
            }
        }

        WheelHandler {
            id: bodyWheel
            orientation: Qt.Horizontal | Qt.Vertical
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const ax = event.angleDelta.x;
                const ay = event.angleDelta.y;
                if (Math.abs(ay) > Math.abs(ax) || ax === 0) {
                    event.accepted = false;
                    return;
                }
                event.accepted = true;
                if (wheelCooldown.running) return;
                bodyInteract._wheelAccumX += ax;
                if (Math.abs(bodyInteract._wheelAccumX) > Theme.widgetWheelThreshold) {
                    const dir = bodyInteract._wheelAccumX < 0 ? 1 : -1;
                    bodyInteract._wheelAccumX = 0;
                    wheelCooldown.restart();
                    if (dir > 0) root.next();
                    else root.prev();
                }
            }
        }
    }

    // Clipped Page Viewport (200ms OutCubic 24px slide + opacity fade)
    Item {
        id: pageViewport
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: pagerRow.visible ? pagerRow.left : parent.right
        anchors.leftMargin: Theme.spaceSm
        anchors.rightMargin: pagerRow.visible ? Theme.spaceSm : Theme.spaceMd
        clip: true

        Item {
            id: dragFollow
            anchors.fill: parent
            x: root.dragOffsetX * 0.35

            Behavior on x {
                enabled: !bodyDrag.active
                NumberAnimation {
                    duration: Theme.durationState
                    easing.type: Theme.easingEnter
                }
            }

            // Slot A
            Item {
                id: slotA
                property bool animEnabled: true
                width: parent.width
                height: parent.height
                x: 0

                Behavior on x {
                    enabled: slotA.animEnabled
                    NumberAnimation {
                        duration: Theme.durationWidgetSlide
                        easing.type: Theme.easingEnter
                    }
                }

                Item {
                    id: slotAFade
                    property bool animEnabled: true
                    readonly property var pageModel: root.pageData(root.pageAId)
                    anchors.fill: parent
                    opacity: 1.0

                    Behavior on opacity {
                        enabled: slotAFade.animEnabled
                        NumberAnimation {
                            duration: Theme.durationWidgetSlide
                            easing.type: Theme.easingEnter
                        }
                    }

                    PageContent {
                        anchors.fill: parent
                        pageInfo: slotAFade.pageModel
                    }
                }
            }

            // Slot B
            Item {
                id: slotB
                property bool animEnabled: true
                width: parent.width
                height: parent.height
                x: Theme.widgetSlideOffset

                Behavior on x {
                    enabled: slotB.animEnabled
                    NumberAnimation {
                        duration: Theme.durationWidgetSlide
                        easing.type: Theme.easingEnter
                    }
                }

                Item {
                    id: slotBFade
                    property bool animEnabled: true
                    readonly property var pageModel: root.pageData(root.pageBId)
                    anchors.fill: parent
                    opacity: 0.0

                    Behavior on opacity {
                        enabled: slotBFade.animEnabled
                        NumberAnimation {
                            duration: Theme.durationWidgetSlide
                            easing.type: Theme.easingEnter
                        }
                    }

                    PageContent {
                        anchors.fill: parent
                        pageInfo: slotBFade.pageModel
                    }
                }
            }
        }
    }

    // Horizontal Pager Dots (right end, hidden when expanded)
    Row {
        id: pagerRow
        visible: !root.panelOpen && root.pages.length > 1
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceMd
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Repeater {
            model: root.pages
            delegate: Item {
                id: dotHit
                required property int index
                readonly property bool isActive: index === root.currentIndex

                width: dotPill.width + Theme.spaceSm
                height: Theme.widgetDotSize + Theme.spaceSm * 2

                Rectangle {
                    id: dotPill
                    anchors.centerIn: parent
                    width: dotHit.isActive ? Theme.widgetDotActiveWidth : Theme.widgetDotSize
                    height: Theme.widgetDotSize
                    opacity: dotHit.isActive ? 1 : 0.55
                    radius: height / 2
                    color: dotHit.isActive ? Theme.primary : Theme.onSurfaceVariant

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }
                }

                TapHandler {
                    onTapped: {
                        const dir = dotHit.index >= root.currentIndex ? 1 : -1;
                        root.switchToIndex(dotHit.index, dir);
                    }
                }
            }
        }
    }

    component PageContent: RowLayout {
        id: pc
        property var pageInfo: ({ icon: "widgets", artUrl: "", bgColor: Theme.primaryContainer, fgColor: Theme.onPrimaryContainer, line1: "", line2: "" })
        readonly property bool weatherPage: pageInfo.kind === "weather" && WeatherService.available
        readonly property bool systemPage: pageInfo.kind === "system"

        spacing: Theme.spaceMd

        ClippingRectangle {
            visible: !pc.systemPage
            Layout.preferredWidth: Theme.liveWidgetBadgeSize
            Layout.preferredHeight: Theme.liveWidgetBadgeSize
            radius: Theme.dp(14)
            color: pc.pageInfo.bgColor

            Image {
                id: artImg
                anchors.fill: parent
                visible: (pc.pageInfo.artUrl || "") !== "" && status === Image.Ready
                source: pc.pageInfo.artUrl || ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: !artImg.visible
                name: pc.pageInfo.icon || "widgets"
                filled: true
                size: Theme.iconMd
                iconColor: pc.pageInfo.fgColor
            }
        }

        ColumnLayout {
            visible: !pc.weatherPage && !pc.systemPage
            Layout.fillWidth: true
            spacing: Theme.dp(2)

            Text {
                Layout.fillWidth: true
                text: pc.pageInfo.line1 || ""
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightMedium
                font.features: ({ "tnum": 1 })
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: pc.pageInfo.line2 || ""
                color: Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                font.weight: Theme.weightRegular
                font.features: ({ "tnum": 1 })
                elide: Text.ElideRight
            }
        }

        RowLayout {
            visible: pc.weatherPage
            Layout.fillWidth: true
            spacing: Theme.dp(12)

            Text {
                text: WeatherService.tempC
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(28)
                font.weight: Theme.weightMedium
                font.features: ({ "tnum": 1 })
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Theme.dp(3)
                Text {
                    Layout.fillWidth: true
                    text: WeatherService.condition
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: [WeatherService.areaName,
                           WeatherService.feelsLikeC ? "Feels " + WeatherService.feelsLikeC : ""].filter(Boolean).join(" · ")
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
            Rectangle {
                Layout.preferredWidth: Theme.dp(1)
                Layout.preferredHeight: Theme.dp(26)
                color: Theme.outlineVariant
            }
            ColumnLayout {
                spacing: Theme.dp(3)
                Text {
                    text: "↑ " + (WeatherService.highTempC || "—")
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Theme.weightMedium
                    font.features: ({ "tnum": 1 })
                }
                Text {
                    text: "↓ " + (WeatherService.lowTempC || "—")
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.features: ({ "tnum": 1 })
                }
            }
        }

        RowLayout {
            visible: pc.systemPage
            Layout.fillWidth: true
            spacing: Theme.dp(14)
            PillMetric {
                label: "CPU"
                value: SystemInfoService.cpuPercent + "%"
                progress: SystemInfoService.cpuPercent / 100
            }
            PillMetric {
                label: "Memory"
                icon: "storage"
                accent: Theme.onTertiaryContainer
                value: SystemInfoService.ramPercent + "%"
                progress: SystemInfoService.ramPercent / 100
            }
            Rectangle {
                Layout.preferredWidth: Theme.dp(1)
                Layout.preferredHeight: Theme.dp(26)
                color: Theme.outlineVariant
            }
            ColumnLayout {
                Layout.preferredWidth: Theme.dp(88)
                Layout.minimumWidth: Theme.dp(72)
                spacing: Theme.dp(4)
                RowLayout {
                    spacing: Theme.dp(5)
                    Icon { name: "thermostat"; size: Theme.dp(14); iconColor: Theme.onSurfaceVariant }
                    Text {
                        text: SystemInfoService.tempC > 0 ? SystemInfoService.tempC + "°C" : "—"
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.dp(12)
                        font.weight: Theme.weightMedium
                        font.features: ({ "tnum": 1 })
                    }
                }
                RowLayout {
                    spacing: Theme.dp(5)
                    Icon { name: "developer_board"; size: Theme.dp(14); iconColor: Theme.onSurfaceVariant }
                    Text {
                        text: SystemInfoService.gpuFreqMhz > 0 ? SystemInfoService.gpuFreqMhz + " MHz" : "GPU —"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.dp(11)
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
        }
    }

}
