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

    readonly property bool isOpen: ShellState.activePanel === "quickSettings"
    readonly property bool onMainPage: ShellState.quickSettingsPage === "main"
    property bool panelShown: false
    property bool animOpen: false
    property bool powerMenuOpen: false

    IpcHandler {
        target: "quicksettings"
        function toggle(): void { ShellState.toggleQuickSettings("main"); }
        function open(): void { ShellState.openQuickSettingsPage("main"); }
        function close(): void { ShellState.closePanel(); }
        function notifications(): void { ShellState.openNotifications(); }
        function openPage(p: string): void { ShellState.openQuickSettingsPage(p); }
        function toggleDefaultFloating(): void {
            ConfigService.setModuleFlag("defaultFloating", !ConfigService.defaultFloating);
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => contentScope.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            root.panelShown = false;
            root.powerMenuOpen = false;
            ShellState.quickSettingsPage = "main";
        }
    }

    // Bind media position updates strictly while panel & media card are open
    Binding {
        target: MediaService
        property: "positionPollingActive"
        value: root.isOpen && root.onMainPage
    }

    // Suppress OSD toast while dragging sliders directly inside Quick Settings
    Binding {
        target: OsdService
        property: "suppress"
        value: root.isOpen && (brightSlider.dragging || volSlider.dragging)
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
    WlrLayershell.namespace: "pixel-quick-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Backdrop click closes panel
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: panelScaleContainer
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.qsTopMargin
        anchors.rightMargin: Theme.barOuterMargin
        width: Theme.qsPanelWidth
        height: panelCard.height
        transformOrigin: Item.TopRight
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
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: pageViewport.height + Theme.spaceLg * 2
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            // Absorb clicks inside panel so backdrop doesn't dismiss
            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                id: contentScope
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spaceLg
                height: pageViewport.height
                focus: root.isOpen

                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    if (ShellState.quickSettingsPage === "wifi" && wifiPage.inForm) {
                        wifiPage.resetForm();
                    } else if (!root.onMainPage) {
                        ShellState.openQuickSettingsPage("main");
                    } else {
                        ShellState.closePanel();
                    }
                }

                // Clipped viewport animating height + 250ms horizontal slide between pages
                Item {
                    id: pageViewport
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    clip: true

                    readonly property real activePageHeight: {
                        if (ShellState.quickSettingsPage === "wifi") return wifiPage.implicitHeight;
                        if (ShellState.quickSettingsPage === "bluetooth") return btPage.implicitHeight;
                        if (ShellState.quickSettingsPage === "audio") return audioPage.implicitHeight;
                        if (ShellState.quickSettingsPage === "notifications") return notifPage.implicitHeight;
                        return mainCol.implicitHeight;
                    }

                    height: activePageHeight
                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.durationPanel
                            easing.type: Theme.easingEnter
                        }
                    }

                    // ── Main Quick Settings + Notifications View ─────────────
                    ColumnLayout {
                        id: mainCol
                        width: pageViewport.width
                        x: root.onMainPage ? 0 : -pageViewport.width
                        visible: x > -pageViewport.width
                        enabled: root.onMainPage
                        spacing: Theme.spaceMd

                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.durationPanel
                                easing.type: Theme.easingEnter
                            }
                        }

                        // 0. Top Date · Time + Battery Readout + Expand Tiles Chevron
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm

                            Text {
                                Layout.fillWidth: true
                                text: ClockService.dateText + " · " + ClockService.timeText
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }

                            // Battery Health / Time Remaining Pill
                            Rectangle {
                                visible: BatteryService.present
                                implicitWidth: batPillRow.implicitWidth + Theme.spaceSm * 2
                                implicitHeight: Theme.toastBadgeHeight + Theme.spaceXs
                                radius: height / 2
                                color: BatteryService.low ? Theme.errorContainer : Theme.glassSurfaceContainerHighest

                                Row {
                                    id: batPillRow
                                    anchors.centerIn: parent
                                    spacing: Theme.spaceXs

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: BatteryService.plugged ? "battery_charging_full" : "battery_std"
                                        filled: true
                                        size: Theme.iconSm
                                        iconColor: BatteryService.low ? Theme.onErrorContainer : (BatteryService.plugged ? Theme.primary : Theme.onSurfaceVariant)
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: {
                                            const base = BatteryService.percentage + "%";
                                            const secs = BatteryService.charging ? BatteryService.timeToFull : BatteryService.timeToEmpty;
                                            if (secs > 60) {
                                                const h = Math.floor(secs / 3600);
                                                const m = Math.floor((secs % 3600) / 60);
                                                return base + " · " + (h > 0 ? (h + "h " + m + "m") : (m + "m"));
                                            }
                                            if (BatteryService.charging) return base + " · Charging";
                                            if (BatteryService.fullyCharged) return base + (BatteryService.plugged ? " · Plugged in" : " · Full");
                                            if (BatteryService.plugged) return base + " · Plugged in";
                                            return base;
                                        }
                                        color: BatteryService.low ? Theme.onErrorContainer : Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightMedium
                                        font.features: ({ "tnum": 1 })
                                    }
                                }
                            }
                        }

                        // 1. Primary Quick Settings Tiles (2x2 labeled tiles)
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Theme.spaceSm
                            rowSpacing: Theme.spaceSm

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                icon: {
                                    if (NetworkService.ethernetConnected) return "lan";
                                    if (!NetworkService.wifiEnabled) return "wifi_off";
                                    if (!NetworkService.connected) return "signal_wifi_0_bar";
                                    if (NetworkService.signal >= 75) return "network_wifi";
                                    if (NetworkService.signal >= 40) return "network_wifi_3_bar";
                                    return "network_wifi_1_bar";
                                }
                                label: "Wi-Fi"
                                sublabel: {
                                    if (NetworkService.connected) return NetworkService.ssid;
                                    if (NetworkService.ethernetConnected) return "Ethernet";
                                    return NetworkService.wifiEnabled ? "Disconnected" : "Off";
                                }
                                active: NetworkService.wifiEnabled
                                showChevron: true
                                onToggled: NetworkService.toggleWifi()
                                onDetailRequested: ShellState.openQuickSettingsPage("wifi")
                            }

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                icon: {
                                    if (!BluetoothService.enabled) return "bluetooth_disabled";
                                    if (BluetoothService.connectedName !== "") return "bluetooth_connected";
                                    return "bluetooth";
                                }
                                label: "Bluetooth"
                                sublabel: BluetoothService.enabled ? (BluetoothService.connectedName || "On") : "Off"
                                active: BluetoothService.enabled
                                enabled: BluetoothService.available
                                showChevron: true
                                onToggled: BluetoothService.toggle()
                                onDetailRequested: ShellState.openQuickSettingsPage("bluetooth")
                            }

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                icon: "coffee"
                                label: "Awake"
                                sublabel: CaffeineService.active ? "On" : "Off"
                                active: CaffeineService.active
                                showChevron: false
                                onToggled: CaffeineService.toggle()
                            }

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                icon: "nightlight"
                                label: "Night light"
                                sublabel: NightLightService.active ? "On" : "Off"
                                active: NightLightService.active
                                showChevron: false
                                onToggled: NightLightService.toggle()
                            }
                        }

                        // 1b. Secondary Controls Row (4 compact expressive controls always visible)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm

                            QsCompactTile {
                                icon: AudioService.micMuted ? "mic_off" : "mic"
                                label: AudioService.micMuted ? "Muted" : "Mic"
                                active: !AudioService.micMuted && AudioService.defaultSource !== null
                                tileEnabled: AudioService.defaultSource !== null
                                onClicked: AudioService.toggleMicMute()
                                onRightClicked: ShellState.openQuickSettingsPage("audio")
                            }

                            QsCompactTile {
                                icon: "colorize"
                                label: "Color"
                                active: false
                                onClicked: {
                                    ShellState.closePanel();
                                    ToolsService.runColorPicker();
                                }
                            }

                            QsCompactTile {
                                icon: "crop_free"
                                label: "Capture"
                                active: false
                                onClicked: ShellState.openScreenshot(root.screen ? root.screen.name : "")
                            }

                            QsCompactTile {
                                readonly property bool airplaneOn: !NetworkService.wifiEnabled && !BluetoothService.enabled
                                icon: airplaneOn ? "airplanemode_active" : "airplanemode_inactive"
                                label: "Airplane"
                                active: airplaneOn
                                onClicked: {
                                    const nextOff = !airplaneOn;
                                    NetworkService.setWifiEnabled(!nextOff);
                                    BluetoothService.setEnabled(!nextOff);
                                }
                            }

                            QsCompactTile {
                                icon: "pip"
                                label: "Float"
                                active: ConfigService.defaultFloating
                                onClicked: ConfigService.setModuleFlag("defaultFloating", !ConfigService.defaultFloating)
                            }
                        }

                        // 2. Brightness Slider + Dark Theme Button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm

                            Slider {
                                id: brightSlider
                                Layout.fillWidth: true
                                icon: "light_mode"
                                enabled: BrightnessService.available
                                value: BrightnessService.value
                                onDraggingChanged: BrightnessService.setDragging(dragging)
                                onMoved: v => BrightnessService.setBrightness(v)
                            }

                            Rectangle {
                                id: darkModeBtn
                                Layout.preferredWidth: Theme.qsAudioButtonSize
                                Layout.preferredHeight: Theme.qsAudioButtonSize
                                radius: height / 2
                                color: ThemeModeService.isDark ? Theme.primary : Theme.glassSurfaceContainerHighest
                                border.width: ThemeModeService.isDark ? Theme.borderNone : Theme.borderOutline
                                border.color: Theme.glassBorder
                                opacity: ThemeModeService.generating ? Theme.alphaDisabled : Theme.alphaFull
                                activeFocusOnTab: !ThemeModeService.generating || activeFocus

                                Keys.onReturnPressed: event => {
                                    if (ThemeModeService.generating) return;
                                    event.accepted = true;
                                    ThemeModeService.toggle();
                                }
                                Keys.onSpacePressed: event => {
                                    if (ThemeModeService.generating) return;
                                    event.accepted = true;
                                    ThemeModeService.toggle();
                                }

                                StateLayer {
                                    radius: darkModeBtn.radius
                                    layerColor: ThemeModeService.isDark ? Theme.onPrimary : Theme.onSurface
                                    hovered: darkBtnMouse.containsMouse && !ThemeModeService.generating
                                    pressed: darkBtnMouse.pressed && !ThemeModeService.generating
                                    focused: darkModeBtn.activeFocus
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "dark_mode"
                                    filled: ThemeModeService.isDark
                                    size: Theme.iconMd
                                    iconColor: ThemeModeService.isDark ? Theme.onPrimary : Theme.onSurface
                                }

                                MouseArea {
                                    id: darkBtnMouse
                                    anchors.fill: parent
                                    enabled: !ThemeModeService.generating
                                    hoverEnabled: true
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: ThemeModeService.toggle()
                                }
                            }
                        }

                        // 3. Volume Slider + Audio Outputs Button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm

                            Slider {
                                id: volSlider
                                Layout.fillWidth: true
                                icon: AudioService.muted ? "volume_off" : "volume_up"
                                value: AudioService.volume
                                onMoved: v => AudioService.setVolume(v)
                                onRightClicked: ShellState.openQuickSettingsPage("audio")
                            }

                            Rectangle {
                                id: audioDetailBtn
                                Layout.preferredWidth: Theme.qsAudioButtonSize
                                Layout.preferredHeight: Theme.qsAudioButtonSize
                                radius: height / 2
                                color: Theme.glassSurfaceContainerHighest
                                border.width: Theme.borderOutline
                                border.color: Theme.glassBorder
                                activeFocusOnTab: true

                                Keys.onReturnPressed: event => { event.accepted = true; ShellState.openQuickSettingsPage("audio"); }
                                Keys.onSpacePressed: event => { event.accepted = true; ShellState.openQuickSettingsPage("audio"); }

                                StateLayer {
                                    radius: audioDetailBtn.radius
                                    hovered: audioBtnMouse.containsMouse
                                    pressed: audioBtnMouse.pressed
                                    focused: audioDetailBtn.activeFocus
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "tune"
                                    size: Theme.iconMd
                                    iconColor: Theme.onSurface
                                }

                                MouseArea {
                                    id: audioBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ShellState.openQuickSettingsPage("audio")
                                }
                            }
                        }

                        // 3b. Power Profile Segmented Switcher (Power Saver / Balanced / Performance)
                        Rectangle {
                            visible: PowerProfileService.available
                            Layout.fillWidth: true
                            height: Theme.systemMenuRowHeight + Theme.spaceXs
                            radius: height / 2
                            color: Theme.glassSurfaceContainerHighest
                            border.width: Theme.borderOutline
                            border.color: Theme.glassBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spaceXs
                                spacing: Theme.spaceXs

                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Saver", icon: "eco" },
                                        { id: "balanced", label: "Balanced", icon: "balance" },
                                        { id: "performance", label: "Perf", icon: "bolt" }
                                    ]
                                    delegate: Rectangle {
                                        id: profSeg
                                        required property var modelData
                                        readonly property bool isActive: PowerProfileService.profile === modelData.id

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: isActive ? Theme.radiusArt : (height / 2)
                                        color: isActive ? Theme.primary : Theme.colorTransparent
                                        activeFocusOnTab: true

                                        Behavior on radius {
                                            NumberAnimation {
                                                duration: Theme.durationState
                                                easing.type: Theme.easingEnter
                                            }
                                        }

                                        Keys.onReturnPressed: event => { event.accepted = true; PowerProfileService.setProfile(profSeg.modelData.id); }
                                        Keys.onSpacePressed: event => { event.accepted = true; PowerProfileService.setProfile(profSeg.modelData.id); }

                                        StateLayer {
                                            radius: profSeg.radius
                                            hovered: profMouse.containsMouse
                                            pressed: profMouse.pressed
                                            focused: profSeg.activeFocus
                                            layerColor: profSeg.isActive ? Theme.onPrimary : Theme.onSurface
                                        }

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: Theme.spaceXs

                                            Icon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: profSeg.modelData.icon
                                                filled: profSeg.isActive
                                                size: Theme.iconSm
                                                iconColor: profSeg.isActive ? Theme.onPrimary : Theme.onSurfaceVariant
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: profSeg.modelData.label
                                                color: profSeg.isActive ? Theme.onPrimary : Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                            }
                                        }

                                        MouseArea {
                                            id: profMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: PowerProfileService.setProfile(profSeg.modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        // Shared media card also used on the lock screen.
                        MediaCard {
                            visible: MediaService.hasPlayer
                            Layout.fillWidth: true
                        }

                        // Inline Power Actions Strip (expanded when Power footer button clicked)
                            Flow {
                                visible: root.powerMenuOpen
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Pill {
                                    icon: "lock"
                                    label: "Lock"
                                    fillColor: Theme.glassSurfaceContainerHighest
                                    contentColor: Theme.onSurface
                                    onClicked: { ShellState.closePanel(); Quickshell.execDetached(["hyprlock"]); }
                                }
                                Pill {
                                    icon: "bedtime"
                                    label: "Suspend"
                                    fillColor: Theme.glassSurfaceContainerHighest
                                    contentColor: Theme.onSurface
                                    onClicked: { ShellState.closePanel(); Quickshell.execDetached(["systemctl", "suspend"]); }
                                }
                                Pill {
                                    icon: "restart_alt"
                                    label: "Reboot"
                                    fillColor: Theme.glassSurfaceContainerHighest
                                    contentColor: Theme.onSurface
                                    onClicked: { ShellState.closePanel(); Quickshell.execDetached(["systemctl", "reboot"]); }
                                }
                                Pill {
                                    icon: "power_settings_new"
                                    label: "Power off"
                                    fillColor: Theme.errorContainer
                                    contentColor: Theme.onErrorContainer
                                    stateLayerColor: Theme.onErrorContainer
                                    onClicked: { ShellState.closePanel(); Quickshell.execDetached(["systemctl", "poweroff"]); }
                                }
                            }

                            // 6. Pinned Footer Row: Do Not Disturb Pill (left) + Settings & Power (right)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Pill {
                                    icon: NotificationService.dnd ? "notifications_off" : "bedtime"
                                    iconFilled: NotificationService.dnd
                                    label: "Do not disturb"
                                    fillColor: NotificationService.dnd ? Theme.primary : Theme.glassSurfaceContainerHighest
                                    contentColor: NotificationService.dnd ? Theme.onPrimary : Theme.onSurface
                                    stateLayerColor: NotificationService.dnd ? Theme.onPrimary : Theme.onSurface
                                    onClicked: NotificationService.toggleDnd()
                                }

                                Item { Layout.fillWidth: true }

                                Repeater {
                                    model: [
                                        { icon: "settings", action: "settings" },
                                        { icon: "power_settings_new", action: "power" }
                                    ]

                                    delegate: Rectangle {
                                        id: footerBtn
                                        required property var modelData
                                        readonly property bool isPowerActive: modelData.action === "power" && root.powerMenuOpen

                                        Layout.preferredWidth: Theme.qsFooterButtonSize
                                        Layout.preferredHeight: Theme.qsFooterButtonSize
                                        radius: isPowerActive ? Theme.radiusArt : (height / 2)
                                        color: isPowerActive ? Theme.primaryContainer : Theme.glassSurfaceContainerHighest
                                        activeFocusOnTab: true

                                        Behavior on radius {
                                            NumberAnimation {
                                                duration: Theme.durationState
                                                easing.type: Theme.easingEnter
                                            }
                                        }

                                        function trigger() {
                                            if (modelData.action === "settings") {
                                                ShellState.openSettings(root.screen ? root.screen.name : "");
                                            } else {
                                                root.powerMenuOpen = !root.powerMenuOpen;
                                            }
                                        }

                                        Keys.onReturnPressed: event => { event.accepted = true; trigger(); }
                                        Keys.onSpacePressed: event => { event.accepted = true; trigger(); }

                                        StateLayer {
                                            radius: footerBtn.radius
                                            hovered: footerMouse.containsMouse
                                            pressed: footerMouse.pressed
                                            focused: footerBtn.activeFocus
                                            layerColor: footerBtn.isPowerActive ? Theme.onPrimaryContainer : Theme.onSurface
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            name: footerBtn.modelData.icon
                                            filled: footerBtn.isPowerActive
                                            size: Theme.iconMd
                                            iconColor: footerBtn.isPowerActive ? Theme.onPrimaryContainer : Theme.onSurface
                                        }

                                        MouseArea {
                                            id: footerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: footerBtn.trigger()
                                        }
                                    }
                                }
                            }
                    }

                    // ── Sliding Detail Pages Container ───────────────────────
                    Item {
                        id: subPageSlide
                        width: pageViewport.width
                        height: pageViewport.activePageHeight
                        x: root.onMainPage ? pageViewport.width : 0
                        visible: x < pageViewport.width
                        enabled: !root.onMainPage

                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.durationPanel
                                easing.type: Theme.easingEnter
                            }
                        }

                        QuickSettingsWifiPage {
                            id: wifiPage
                            width: subPageSlide.width
                            visible: ShellState.quickSettingsPage === "wifi"
                        }

                        QuickSettingsBluetoothPage {
                            id: btPage
                            width: subPageSlide.width
                            visible: ShellState.quickSettingsPage === "bluetooth"
                        }

                        QuickSettingsAudioPage {
                            id: audioPage
                            width: subPageSlide.width
                            visible: ShellState.quickSettingsPage === "audio"
                        }

                        QuickSettingsNotificationsPage {
                            id: notifPage
                            width: subPageSlide.width
                            visible: ShellState.quickSettingsPage === "notifications"
                        }
                    }
                }
            }
        }
    }

    component QsCompactTile: Rectangle {
        id: ct
        property string icon: ""
        property string label: ""
        property bool active: false
        property bool tileEnabled: true
        signal clicked()
        signal rightClicked()

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Theme.qsCompactTileHeight
        radius: ct.active ? Theme.radiusTileActive : (height / 2)
        color: ct.active ? Theme.primary : Theme.glassSurfaceContainerHighest
        border.width: ct.active ? Theme.borderNone : Theme.borderOutline
        border.color: Theme.glassBorder
        opacity: ct.tileEnabled ? 1.0 : Theme.alphaDisabled
        activeFocusOnTab: ct.tileEnabled || activeFocus

        Behavior on radius {
            NumberAnimation {
                duration: Theme.durationState
                easing.type: Theme.easingEnter
            }
        }

        Keys.onReturnPressed: event => {
            if (!ct.tileEnabled) return;
            event.accepted = true;
            ct.clicked();
        }
        Keys.onSpacePressed: event => {
            if (!ct.tileEnabled) return;
            event.accepted = true;
            ct.clicked();
        }

        StateLayer {
            radius: ct.radius
            hovered: ctMouse.containsMouse
            pressed: ctMouse.pressed
            focused: ct.activeFocus
            enabled: ct.tileEnabled
            layerColor: ct.active ? Theme.onPrimary : Theme.onSurface
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - Theme.spaceSm
            spacing: Theme.spaceXs

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: ct.icon
                filled: ct.active
                size: Theme.iconMd
                iconColor: ct.active ? Theme.onPrimary : Theme.onSurface
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: ct.label
                color: ct.active ? Theme.onPrimary : Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: ctMouse
            anchors.fill: parent
            enabled: ct.tileEnabled
            hoverEnabled: ct.tileEnabled
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: ct.tileEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) ct.rightClicked();
                else ct.clicked();
            }
        }
    }
}
