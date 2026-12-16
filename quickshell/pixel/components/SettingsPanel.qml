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
import "../modules/widgets"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "settings"
    property bool panelShown: false
    property bool animOpen: false
    property string activeTab: "appearance" // "appearance" | "nightlight" | "wallpaper" | "effects" | "lockscreen" | "modules" | "dock" | "idle" | "system"
    onActiveTabChanged: bodyFlick.contentY = 0
    property string appFilter: ""
    property bool confirmReset: false

    Connections {
        target: ShellState
        function onSettingsTabRequested(tab) { root.activeTab = tab; }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { ShellState.toggleSettings(); }
        function open(): void { ShellState.openSettings(); }
        function close(): void {
            if (root.isOpen) ShellState.closePanel();
        }
        function openTab(tab: string): void {
            const valid = ["appearance", "nightlight", "wallpaper", "effects", "lockscreen", "modules", "dock", "idle", "system"];
            if (valid.indexOf(tab) !== -1) root.activeTab = tab;
            ShellState.openSettings();
        }
    }

    Timer {
        id: hideTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: {
            if (!root.isOpen) {
                root.panelShown = false;
                root.confirmReset = false;
                root.appFilter = "";
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hideTimer.stop();
            confirmReset = false;
            weatherInput.text = ConfigService.weatherLocation;
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => closeBtn.forceActiveFocus());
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

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-settings"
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

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(Theme.settingsWidth, Math.max(Theme.launcherPillWidth, parent.width - Theme.spaceXl * 2))
        height: Math.min(Theme.settingsHeight, Math.max(Theme.qsDetailMaxHeight, parent.height - Theme.spaceXl * 2))
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            PanelMotion { opening: root.animOpen }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                PanelMotion { opening: root.animOpen }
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
                    ShellState.closePanel();
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spaceLg
                    spacing: Theme.spaceLg

                    // ── Left Navigation Rail ──────────────────────────────────
                    Rectangle {
                        Layout.preferredWidth: Theme.settingsNavWidth
                        Layout.fillHeight: true
                        radius: Theme.radiusCard
                        color: Theme.surfaceContainerHigh

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spaceMd
                            spacing: Theme.spaceSm

                            // Brand header
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.bottomMargin: Theme.spaceSm
                                spacing: Theme.spaceMd

                                Rectangle {
                                    width: Theme.assistantBadgeSize
                                    height: Theme.assistantBadgeSize
                                    radius: height / 2
                                    color: Theme.primaryContainer

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "settings"
                                        filled: true
                                        size: Theme.iconMd
                                        iconColor: Theme.onPrimaryContainer
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Shell Settings"
                                        color: Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightMedium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Pixel Modular"
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightRegular
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                contentWidth: width
                                contentHeight: navCol.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: navCol
                                    width: parent.width
                                    spacing: Theme.spaceXs

                                    Repeater {
                                        model: [
                                            { id: "appearance", label: "Appearance", icon: "palette" },
                                            { id: "nightlight", label: "Night Light", icon: "nightlight" },
                                            { id: "wallpaper", label: "Wallpaper", icon: "wallpaper" },
                                            { id: "effects", label: "Effects", icon: "auto_awesome" },
                                            { id: "lockscreen", label: "Lockscreen", icon: "lock" },
                                            { id: "modules", label: "Modules", icon: "widgets" },
                                            { id: "dock", label: "Dock & Bar", icon: "dock_to_bottom" },
                                            { id: "idle", label: "Idle & Sleep", icon: "bedtime" },
                                            { id: "system", label: "Weather & System", icon: "cloud" }
                                        ]
                                delegate: Rectangle {
                                    id: navBtn
                                    required property var modelData
                                    readonly property bool isActive: root.activeTab === modelData.id

                                    Layout.fillWidth: true
                                    height: Theme.focusBoxHeight
                                    radius: height / 2
                                    color: isActive ? Theme.secondaryContainer : Theme.colorTransparent
                                    activeFocusOnTab: true

                                    Keys.onReturnPressed: event => { event.accepted = true; root.activeTab = navBtn.modelData.id; }
                                    Keys.onSpacePressed: event => { event.accepted = true; root.activeTab = navBtn.modelData.id; }

                                    StateLayer {
                                        radius: navBtn.radius
                                        hovered: navMouse.containsMouse
                                        pressed: navMouse.pressed
                                        focused: navBtn.activeFocus
                                        layerColor: navBtn.isActive ? Theme.onSecondaryContainer : Theme.onSurface
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.spaceMd
                                        anchors.rightMargin: Theme.spaceMd
                                        spacing: Theme.spaceMd

                                        Icon {
                                            name: navBtn.modelData.icon
                                            filled: navBtn.isActive
                                            size: Theme.iconMd
                                            iconColor: navBtn.isActive ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: navBtn.modelData.label
                                            color: navBtn.isActive ? Theme.onSecondaryContainer : Theme.onSurface
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontLabel
                                            font.weight: Theme.weightMedium
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: navMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activeTab = navBtn.modelData.id
                                    }
                                }
                                    }
                                }
                            }

                            // Footer path hint
                            Text {
                                Layout.fillWidth: true
                                Layout.leftMargin: Theme.spaceSm
                                Layout.rightMargin: Theme.spaceSm
                                text: "~/.config/hyprquickshell/config.json"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.weight: Theme.weightRegular
                                elide: Text.ElideMiddle
                            }
                        }
                    }

                    // ── Right Content Area ────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.spaceMd

                        // Top Title + Close Row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceSm

                            Text {
                                Layout.fillWidth: true
                                text: ({
                                    appearance: "Appearance & Theme",
                                    nightlight: "Night Light (hyprsunset)",
                                    wallpaper: "Wallpaper & Layouts",
                                    effects: "Compositor & Effects",
                                    lockscreen: "Lockscreen",
                                    modules: "Shell Modules",
                                    dock: "Dock & Top Bar",
                                    idle: "Idle & Sleep (hypridle)",
                                    system: "Weather & System"
                                })[root.activeTab] || "Shell Settings"
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontTitle
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                id: closeBtn
                                width: Theme.smallBtnSize
                                height: Theme.smallBtnSize
                                radius: height / 2
                                color: Theme.surfaceContainerHighest
                                activeFocusOnTab: true

                                Keys.onReturnPressed: event => { event.accepted = true; ShellState.closePanel(); }
                                Keys.onSpacePressed: event => { event.accepted = true; ShellState.closePanel(); }

                                StateLayer {
                                    radius: closeBtn.radius
                                    hovered: closeMouse.containsMouse
                                    pressed: closeMouse.pressed
                                    focused: closeBtn.activeFocus
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Theme.iconMd
                                    iconColor: Theme.onSurfaceVariant
                                }

                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ShellState.closePanel()
                                }
                            }
                        }

                        // Scrollable Tab Body
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Flickable {
                                id: bodyFlick
                                anchors.fill: parent
                                anchors.rightMargin: bodyScrollBar.visible ? Theme.dp(18) : 0
                                clip: true
                                contentWidth: width
                                contentHeight: tabStack.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: tabStack
                                width: bodyFlick.width
                                spacing: Theme.spaceMd

                                // ── TAB 1: APPEARANCE ─────────────────────────
                                ColumnLayout {
                                    visible: root.activeTab === "appearance"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    SettingSwitchRow {
                                        title: "Dark Theme"
                                        subtitle: ThemeModeService.isDark ? "Material You Dark palette" : "Material You Light palette"
                                        icon: "dark_mode"
                                        checked: ThemeModeService.isDark
                                        onToggled: ThemeModeService.toggle()
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: glassCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: glassCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "Shell Glass"
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: ConfigService.shellGlass === 0 ? "Opaque" : Math.round(ConfigService.shellGlass * 100) + "% glass"
                                                    color: Theme.onSurfaceVariant
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                }
                                            }

                                            Text {
                                                text: "Transparency for panels, islands, and the app drawer"
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                            }

                                            Slider {
                                                Layout.fillWidth: true
                                                value: ConfigService.shellGlass
                                                step: 0.05
                                                onMoved: newValue => ConfigService.shellGlass = Math.max(0, Math.min(1, newValue))
                                                onCommitted: newValue => ConfigService.setShellGlass(newValue)
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text { text: "Opaque"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                                                Item { Layout.fillWidth: true }
                                                Text { text: "Frosted"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                                            }
                                        }
                                    }

                                    SettingSwitchRow {
                                        title: "Monochrome tray icons"
                                        subtitle: "Tint app icons in the tray and overflow with your theme"
                                        icon: "contrast"
                                        checked: ConfigService.monochromeTray
                                        onToggled: ConfigService.setMonochromeTray(!ConfigService.monochromeTray)
                                    }

                                    // UI Scale Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: scaleCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: scaleCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "UI Scale (" + Math.round(ConfigService.uiScale * 100) + "%)"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Repeater {
                                                    model: [0.85, 1.0, 1.15, 1.25]
                                                    delegate: Chip {
                                                        required property real modelData
                                                        label: Math.round(modelData * 100) + "%"
                                                        selected: Math.abs(ConfigService.uiScale - modelData) < 0.02
                                                        onClicked: ConfigService.setUiScale(modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── TAB 1A: NIGHT LIGHT (HYPRSUNSET) ──────────
                                ColumnLayout {
                                    visible: root.activeTab === "nightlight"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    SettingSwitchRow {
                                        title: "Night Light"
                                        subtitle: NightLightService.active
                                            ? ("Active · " + NightLightService.temperature + "K · " + NightLightService.gamma + "% gamma")
                                            : ("Off · Configured for " + NightLightService.temperature + "K · " + NightLightService.gamma + "%")
                                        icon: "nightlight"
                                        checked: NightLightService.active
                                        onToggled: NightLightService.toggle()
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: nlTempCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: nlTempCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "Color Temperature"
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: NightLightService.temperature + " K"
                                                    color: Theme.primary
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: Theme.weightMedium
                                                }
                                            }

                                            Slider {
                                                Layout.fillWidth: true
                                                value: Math.max(0, Math.min(1, (NightLightService.temperature - 1500) / 5000))
                                                step: 0.02
                                                onMoved: newValue => NightLightService.temperature = Math.max(1500, Math.min(6500, Math.round((1500 + newValue * 5000) / 50) * 50))
                                                onCommitted: newValue => ConfigService.setNightLightTemp(1500 + newValue * 5000)
                                            }

                                            Text {
                                                text: "Standard Presets"
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Repeater {
                                                    model: [
                                                        { temp: 2000, label: "2000K · Candle" },
                                                        { temp: 2700, label: "2700K · Warm" },
                                                        { temp: 3000, label: "3000K · Default" },
                                                        { temp: 3800, label: "3800K · Soft" },
                                                        { temp: 4500, label: "4500K · Neutral" },
                                                        { temp: 5500, label: "5500K · Daylight" },
                                                        { temp: 6000, label: "6000K · Standard" }
                                                    ]
                                                    delegate: Chip {
                                                        required property var modelData
                                                        label: modelData.label
                                                        selected: NightLightService.temperature === modelData.temp
                                                        onClicked: ConfigService.setNightLightTemp(modelData.temp)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: nlGammaCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: nlGammaCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "Display Gamma"
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: NightLightService.gamma + "%"
                                                    color: Theme.primary
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: Theme.weightMedium
                                                }
                                            }

                                            Slider {
                                                Layout.fillWidth: true
                                                value: Math.max(0, Math.min(1, (NightLightService.gamma - 40) / 60))
                                                step: 0.05
                                                onMoved: newValue => NightLightService.gamma = Math.max(40, Math.min(100, Math.round((40 + newValue * 60) / 5) * 5))
                                                onCommitted: newValue => ConfigService.setNightLightGamma(40 + newValue * 60)
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Repeater {
                                                    model: [
                                                        { g: 60, label: "60%" },
                                                        { g: 75, label: "75%" },
                                                        { g: 85, label: "85%" },
                                                        { g: 90, label: "90%" },
                                                        { g: 100, label: "100% · Default" }
                                                    ]
                                                    delegate: Chip {
                                                        required property var modelData
                                                        label: modelData.label
                                                        selected: NightLightService.gamma === modelData.g
                                                        onClicked: ConfigService.setNightLightGamma(modelData.g)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── TAB 1E: IDLE & SLEEP (HYPRIDLE) ───────────
                                ColumnLayout {
                                    visible: root.activeTab === "idle"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    SettingSwitchRow {
                                        title: "Idle Daemon (hypridle)"
                                        subtitle: ConfigService.hypridleEnabled ? "Automatic dim, lock, screen off & suspend" : "Automatic idle actions paused"
                                        icon: "bedtime"
                                        checked: ConfigService.hypridleEnabled
                                        onToggled: ConfigService.setHypridleSetting("enabled", !ConfigService.hypridleEnabled)
                                    }

                                    SettingSwitchRow {
                                        visible: ConfigService.hypridleEnabled
                                        title: "Lock Before Sleep / Wake"
                                        subtitle: "Lock session before suspending & on wake"
                                        icon: "lock_clock"
                                        checked: ConfigService.hypridleLockBeforeSleep
                                        onToggled: ConfigService.setHypridleSetting("lockBeforeSleep", !ConfigService.hypridleLockBeforeSleep)
                                    }

                                    Rectangle {
                                        visible: ConfigService.hypridleEnabled
                                        Layout.fillWidth: true
                                        implicitHeight: idlePresetCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: idlePresetCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "Standard Profiles"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Repeater {
                                                    model: [
                                                        { label: "Standard", dim: 150, lock: 300, dpms: 330, suspend: 1800 },
                                                        { label: "Battery Saver", dim: 60, lock: 120, dpms: 180, suspend: 600 },
                                                        { label: "Relaxed", dim: 300, lock: 600, dpms: 900, suspend: 3600 },
                                                        { label: "Never Suspend", dim: 300, lock: 600, dpms: 900, suspend: 0 }
                                                    ]
                                                    delegate: Chip {
                                                        required property var modelData
                                                        label: modelData.label
                                                        selected: ConfigService.hypridleDimTimeout === modelData.dim
                                                            && ConfigService.hypridleLockTimeout === modelData.lock
                                                            && ConfigService.hypridleDpmsTimeout === modelData.dpms
                                                            && ConfigService.hypridleSuspendTimeout === modelData.suspend
                                                        onClicked: ConfigService.applyHypridlePreset(modelData.dim, modelData.lock, modelData.dpms, modelData.suspend)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: ConfigService.hypridleEnabled
                                        Layout.fillWidth: true
                                        implicitHeight: idleTimeoutsCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: idleTimeoutsCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceMd

                                            Repeater {
                                                model: [
                                                    {
                                                        key: "dimTimeout",
                                                        label: "Dim Screen",
                                                        current: ConfigService.hypridleDimTimeout,
                                                        options: [
                                                            { val: 0, text: "Off" },
                                                            { val: 30, text: "30s" },
                                                            { val: 60, text: "1m" },
                                                            { val: 150, text: "2.5m" },
                                                            { val: 300, text: "5m" },
                                                            { val: 600, text: "10m" }
                                                        ]
                                                    },
                                                    {
                                                        key: "lockTimeout",
                                                        label: "Lock Screen",
                                                        current: ConfigService.hypridleLockTimeout,
                                                        options: [
                                                            { val: 0, text: "Off" },
                                                            { val: 60, text: "1m" },
                                                            { val: 120, text: "2m" },
                                                            { val: 300, text: "5m" },
                                                            { val: 600, text: "10m" },
                                                            { val: 900, text: "15m" },
                                                            { val: 1800, text: "30m" }
                                                        ]
                                                    },
                                                    {
                                                        key: "dpmsTimeout",
                                                        label: "Screen Off (DPMS)",
                                                        current: ConfigService.hypridleDpmsTimeout,
                                                        options: [
                                                            { val: 0, text: "Off" },
                                                            { val: 120, text: "2m" },
                                                            { val: 180, text: "3m" },
                                                            { val: 330, text: "5.5m" },
                                                            { val: 600, text: "10m" },
                                                            { val: 900, text: "15m" },
                                                            { val: 1800, text: "30m" }
                                                        ]
                                                    },
                                                    {
                                                        key: "suspendTimeout",
                                                        label: "Auto Suspend",
                                                        current: ConfigService.hypridleSuspendTimeout,
                                                        options: [
                                                            { val: 0, text: "Off" },
                                                            { val: 600, text: "10m" },
                                                            { val: 900, text: "15m" },
                                                            { val: 1800, text: "30m" },
                                                            { val: 2700, text: "45m" },
                                                            { val: 3600, text: "1h" },
                                                            { val: 7200, text: "2h" }
                                                        ]
                                                    }
                                                ]

                                                delegate: ColumnLayout {
                                                    id: idleGroup
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    spacing: Theme.spaceXs

                                                    Text {
                                                        text: idleGroup.modelData.label
                                                        color: Theme.onSurfaceVariant
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        font.weight: Theme.weightMedium
                                                    }

                                                    Flow {
                                                        Layout.fillWidth: true
                                                        spacing: Theme.spaceXs

                                                        Repeater {
                                                            model: idleGroup.modelData.options
                                                            delegate: Chip {
                                                                required property var modelData
                                                                label: modelData.text
                                                                selected: idleGroup.modelData.current === modelData.val
                                                                onClicked: ConfigService.setHypridleSetting(idleGroup.modelData.key, modelData.val)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── TAB 1B: WALLPAPER & LAYOUTS ───────────────
                                ColumnLayout {
                                    visible: root.activeTab === "wallpaper"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    // Wallpaper & Palette Swatches Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: wallCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: wallCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceMd

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceMd

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 0

                                                    Text {
                                                        text: "Wallpaper & Matugen Palette"
                                                        color: Theme.onSurface
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontBody
                                                        font.weight: Theme.weightMedium
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: WallpaperService.fileName(WallpaperService.currentWallpaper) || WallpaperService.wallpapersDir
                                                        color: Theme.onSurfaceVariant
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontCaption
                                                        font.weight: Theme.weightRegular
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Chip {
                                                    icon: "wallpaper"
                                                    label: "Choose"
                                                    selected: true
                                                    onClicked: ShellState.toggleWallpaper()
                                                }
                                            }

                                            Row {
                                                spacing: Theme.spaceSm

                                                Repeater {
                                                    model: [Theme.primary, Theme.primaryContainer, Theme.secondaryContainer, Theme.tertiaryContainer, Theme.surfaceContainerHighest]
                                                    delegate: Rectangle {
                                                        required property color modelData
                                                        width: Theme.gallerySwatchSize
                                                        height: Theme.gallerySwatchSize
                                                        radius: height / 2
                                                        color: modelData
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    SettingSwitchRow {
                                        title: "Wallpaper parallax"
                                        subtitle: "Shift the wallpaper slightly between workspaces"
                                        icon: "panorama"
                                        checked: ConfigService.parallax
                                        onToggled: ConfigService.setParallax(!ConfigService.parallax)
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: snapshots.implicitHeight + Theme.spaceLg * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh
                                        ColumnLayout {
                                            id: snapshots
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceLg
                                            spacing: Theme.spaceSm
                                            Text { text: "Desktop layouts"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontTitle }
                                            Text { text: "Save your wallpaper, widgets and shortcut positions"; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    implicitHeight: Theme.pillMinHeight
                                                    radius: height / 2
                                                    color: Theme.surfaceContainerHighest
                                                    TextInput {
                                                        cursorDelegate: AccentCaret {}
                                                        selectionColor: Theme.primary
                                                        selectedTextColor: Theme.onPrimary
                                                        id: layoutName
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Theme.spaceMd
                                                        anchors.rightMargin: Theme.spaceMd
                                                        verticalAlignment: TextInput.AlignVCenter
                                                        maximumLength: 40
                                                        clip: true
                                                        color: Theme.onSurface
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        Text { anchors.verticalCenter: parent.verticalCenter; visible: !layoutName.text; text: "Layout name"; color: Theme.onSurfaceVariant; font: layoutName.font }
                                                    }
                                                }
                                                Pill {
                                                    readonly property bool duplicate: WidgetsService.layouts.some(l => l.name === layoutName.text.trim())
                                                    label: duplicate ? "Name taken" : "Save"
                                                    enabled: WidgetsService.layoutsReady && WidgetsService.desktopItemsReady && layoutName.text.trim() !== "" && !duplicate
                                                    onClicked: { WidgetsService.saveLayout(layoutName.text); layoutName.clear(); }
                                                }
                                            }
                                            Repeater {
                                                model: WidgetsService.layouts
                                                delegate: RowLayout {
                                                    id: savedLayout
                                                    required property int index
                                                    required property var modelData
                                                    property bool confirming: false
                                                    Layout.fillWidth: true
                                                    Image {
                                                        source: savedLayout.modelData.wallpaper ? "file://" + savedLayout.modelData.wallpaper : ""
                                                        sourceSize.width: 120
                                                        Layout.preferredWidth: Theme.dp(58)
                                                        Layout.preferredHeight: Theme.dp(34)
                                                        asynchronous: true
                                                        fillMode: Image.PreserveAspectCrop
                                                        clip: true
                                                    }
                                                    Text { Layout.fillWidth: true; text: savedLayout.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.onSurface; font.family: Theme.fontUi }
                                                    Chip { label: "Apply"; enabled: !ThemeModeService.generating; onClicked: WidgetsService.applyLayout(savedLayout.modelData) }
                                                    Chip {
                                                        icon: "delete"
                                                        label: savedLayout.confirming ? "Confirm" : ""
                                                        onClicked: {
                                                            if (savedLayout.confirming) WidgetsService.removeLayout(savedLayout.index);
                                                            else savedLayout.confirming = true;
                                                        }
                                                    }
                                                    Timer { running: savedLayout.confirming; interval: 3000; onTriggered: savedLayout.confirming = false }
                                                }
                                            }
                                            Chip {
                                                visible: !!WidgetsService.undoLayout
                                                enabled: !ThemeModeService.generating
                                                label: "Undo layout switch"
                                                onClicked: { WidgetsService.applyLayout(WidgetsService.undoLayout); WidgetsService.undoLayout = null; }
                                            }
                                        }
                                    }
                                }

                                // ── TAB 1C: COMPOSITOR & EFFECTS ──────────────
                                ColumnLayout {
                                    visible: root.activeTab === "effects"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    // Hyprland 0.57 Blur & Shader Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: blurCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: blurCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "Blur Style & Toggles"
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: "Hyprland 0.57"
                                                    color: Theme.primary
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontCaption
                                                    font.weight: Theme.weightMedium
                                                }
                                            }

                                            SettingSwitchRow {
                                                title: "Window Blur"
                                                subtitle: ConfigService.blurEnabled ? "Translucent window & layer backdrop blur" : "Blur disabled"
                                                icon: "blur_on"
                                                checked: ConfigService.blurEnabled
                                                onToggled: ConfigService.setHyprEffect("blurEnabled", !ConfigService.blurEnabled)
                                            }

                                            Text {
                                                visible: ConfigService.blurEnabled
                                                text: "Blur Variant"
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                visible: ConfigService.blurEnabled
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Repeater {
                                                    model: [
                                                        { id: 0, label: "Kawase" },
                                                        { id: 1, label: "Frost" },
                                                        { id: 8, label: "Acrylic" },
                                                        { id: 10, label: "Haze" },
                                                        { id: 6, label: "Prism" },
                                                        { id: 2, label: "Ripple" },
                                                        { id: 3, label: "Drops" },
                                                        { id: 4, label: "Water" },
                                                        { id: 9, label: "Aurora" },
                                                        { id: 7, label: "Heat Shimmer" },
                                                        { id: 5, label: "Fluid Jar" }
                                                    ]
                                                    delegate: Chip {
                                                        required property var modelData
                                                        label: modelData.label
                                                        selected: ConfigService.blurVariant === modelData.id
                                                        onClicked: ConfigService.setHyprEffect("blurVariant", modelData.id)
                                                    }
                                                }
                                            }

                                            SettingSwitchRow {
                                                visible: ConfigService.blurEnabled
                                                title: "Proportional Blur"
                                                subtitle: "Scale blur strength by pixel opacity"
                                                icon: "opacity"
                                                checked: ConfigService.blurProportional
                                                onToggled: ConfigService.setHyprEffect("blurProportional", !ConfigService.blurProportional)
                                            }

                                            SettingSwitchRow {
                                                visible: ConfigService.blurEnabled
                                                title: "Blur X-Ray"
                                                subtitle: "Floating windows ignore tiled windows behind them"
                                                icon: "layers_clear"
                                                checked: ConfigService.blurXray
                                                onToggled: ConfigService.setHyprEffect("blurXray", !ConfigService.blurXray)
                                            }

                                            SettingSwitchRow {
                                                visible: ConfigService.blurEnabled
                                                title: "Blur Popups"
                                                subtitle: "Blur right-click menus and popup surfaces"
                                                icon: "chat_bubble"
                                                checked: ConfigService.blurPopups
                                                onToggled: ConfigService.setHyprEffect("blurPopups", !ConfigService.blurPopups)
                                            }
                                        }
                                    }

                                    // Hyprland 0.57 Window Effects Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: fxCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: fxCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "Window Motion & Glow"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            SettingSwitchRow {
                                                title: "Window Wobble"
                                                subtitle: ConfigService.wobbleEnabled ? "Elastic deformation when moving & resizing windows" : "Standard rigid window movement"
                                                icon: "waves"
                                                checked: ConfigService.wobbleEnabled
                                                onToggled: ConfigService.setHyprEffect("wobbleEnabled", !ConfigService.wobbleEnabled)
                                            }

                                            RowLayout {
                                                visible: ConfigService.wobbleEnabled
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "Wobble Intensity"
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: Theme.weightMedium
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: Math.round(ConfigService.wobbleIntensity * 100) + "%"
                                                    color: Theme.onSurfaceVariant
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                }
                                            }

                                            Slider {
                                                visible: ConfigService.wobbleEnabled
                                                Layout.fillWidth: true
                                                value: ConfigService.wobbleIntensity
                                                step: 0.05
                                                onMoved: newValue => ConfigService.wobbleIntensity = Math.max(0.05, Math.min(1.0, newValue))
                                                onCommitted: newValue => ConfigService.setHyprEffect("wobbleIntensity", Math.max(0.05, Math.min(1.0, newValue)))
                                            }

                                            SettingSwitchRow {
                                                title: "Window Inner Glow"
                                                subtitle: "Subtle Material accent inner glow on focused windows"
                                                icon: "flare"
                                                checked: ConfigService.glowEnabled
                                                onToggled: ConfigService.setHyprEffect("glowEnabled", !ConfigService.glowEnabled)
                                            }
                                        }
                                    }

                                    // Pointer & Input Card
                                    SettingSwitchRow {
                                        title: "Accent pointer"
                                        subtitle: "Match the Hyprland pointer to the wallpaper accent"
                                        icon: "arrow_selector_tool"
                                        checked: ConfigService.accentPointer
                                        onToggled: ConfigService.setAccentPointer(!ConfigService.accentPointer)
                                    }

                                    SettingSwitchRow {
                                        title: "Warp Cursor on Monitor Change"
                                        subtitle: "Move pointer to focused window when switching monitors"
                                        icon: "mouse"
                                        checked: ConfigService.warpOnMonitorChange
                                        onToggled: ConfigService.setHyprEffect("warpOnMonitorChange", !ConfigService.warpOnMonitorChange)
                                    }
                                }

                                // ── TAB 1D: LOCKSCREEN ────────────────────────
                                ColumnLayout {
                                    visible: root.activeTab === "lockscreen"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    LockOptions {
                                        Layout.fillWidth: true
                                        look: ConfigService.lockLook
                                        onChanged: (key, value) => ConfigService.setLockOption(key, value)
                                    }

                                    SettingSwitchRow {
                                        title: "Lockscreen Compositor Blur"
                                        subtitle: "Native Hyprland blur behind session lock"
                                        icon: "lock"
                                        checked: ConfigService.lockscreenBlur
                                        onToggled: ConfigService.setHyprEffect("lockscreenBlur", !ConfigService.lockscreenBlur)
                                    }
                                }

                                // ── TAB 2: MODULES ────────────────────────────
                                ColumnLayout {
                                    visible: root.activeTab === "modules"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceSm

                                    SettingSwitchRow {
                                        title: "App Dock"
                                        subtitle: "Centered bottom dock for pinned & running apps"
                                        icon: "dock_to_bottom"
                                        checked: ConfigService.dockEnabled
                                        onToggled: ConfigService.setDockEnabled(!ConfigService.dockEnabled)
                                    }

                                    SettingSwitchRow {
                                        title: "Floating Window Decorations"
                                        subtitle: "Material titlebars with macOS style window controls"
                                        icon: "web_asset"
                                        checked: ConfigService.floatingWindowsEnabled
                                        onToggled: ConfigService.setModuleFlag("floatingWindows", !ConfigService.floatingWindowsEnabled)
                                    }

                                    SettingSwitchRow {
                                        title: "Float New Windows by Default"
                                        subtitle: "Open newly launched apps as floating windows (off = tiled default)"
                                        icon: "pip"
                                        checked: ConfigService.defaultFloating
                                        onToggled: ConfigService.setModuleFlag("defaultFloating", !ConfigService.defaultFloating)
                                    }

                                    SettingSwitchRow {
                                        title: "Bottom Live Widgets"
                                        subtitle: "Android 17 style live pill (Media, Weather, System, Battery)"
                                        icon: "widgets"
                                        checked: ConfigService.showSearchPill
                                        onToggled: ConfigService.setModuleFlag("searchPill", !ConfigService.showSearchPill)
                                    }

                                    SettingSwitchRow {
                                        title: "Ask Agent Pill"
                                        subtitle: "Bottom-right Assistant trigger (Super+A works either way)"
                                        icon: "auto_awesome"
                                        checked: ConfigService.showAssistantPill
                                        onToggled: ConfigService.setModuleFlag("assistantPill", !ConfigService.showAssistantPill)
                                    }

                                    SettingSwitchRow {
                                        title: "Top Bar Now Playing"
                                        subtitle: "Wide media pill with transport controls when MPRIS plays"
                                        icon: "music_note"
                                        checked: ConfigService.showMediaPill
                                        onToggled: ConfigService.setModuleFlag("mediaPill", !ConfigService.showMediaPill)
                                    }

                                    SettingSwitchRow {
                                        title: "System Tray"
                                        subtitle: "StatusNotifierItem tray pill on the top-right bar"
                                        icon: "apps"
                                        checked: ConfigService.showSystemTray
                                        onToggled: ConfigService.setModuleFlag("systemTray", !ConfigService.showSystemTray)
                                    }

                                    SettingSwitchRow {
                                        title: "Notifications"
                                        subtitle: "Notification center panel, unread badge, and toasts"
                                        icon: "notifications"
                                        checked: ConfigService.notificationsEnabled
                                        onToggled: ConfigService.setModuleFlag("notifications", !ConfigService.notificationsEnabled)
                                    }

                                    SettingSwitchRow {
                                        title: "Today Card"
                                        subtitle: "Expand center island into Weather & Calendar card"
                                        icon: "calendar_today"
                                        checked: ConfigService.todayEnabled
                                        onToggled: ConfigService.setModuleFlag("today", !ConfigService.todayEnabled)
                                    }

                                    SettingSwitchRow {
                                        title: "Desktop At-a-Glance"
                                        subtitle: "Date & weather block on the wallpaper layer"
                                        icon: "today"
                                        checked: ConfigService.showDesktopWidget
                                        onToggled: ConfigService.setModuleFlag("desktopWidget", !ConfigService.showDesktopWidget)
                                    }

                                    SettingSwitchRow {
                                        title: "Desktop Icons"
                                        subtitle: "Show ~/Desktop apps, folders, and files on the desktop"
                                        icon: "folder_open"
                                        checked: ConfigService.desktopIconsEnabled
                                        onToggled: ConfigService.setModuleFlag("desktopIcons", !ConfigService.desktopIconsEnabled)
                                    }
                                }

                                // ── TAB 3: DOCK & BAR ─────────────────────────
                                ColumnLayout {
                                    visible: root.activeTab === "dock"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    // Pinned Apps Manager
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: pinnedCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: pinnedCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "Material icons · Dock & drawer"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Chip {
                                                    icon: "circle"
                                                    label: "Circle"
                                                    selected: ConfigService.dockIconShape === "circle"
                                                    onClicked: ConfigService.setDockIconShape("circle")
                                                }

                                                Chip {
                                                    icon: "rounded_corner"
                                                    label: "Squircle"
                                                    selected: ConfigService.dockIconShape === "squircle"
                                                    onClicked: ConfigService.setDockIconShape("squircle")
                                                }

                                                Chip {
                                                    label: "Rounded"
                                                    selected: ConfigService.dockIconShape === "rounded"
                                                    onClicked: ConfigService.setDockIconShape("rounded")
                                                }

                                                Chip {
                                                    label: "Theme drawer"
                                                    selected: ConfigService.drawerThemed
                                                    onClicked: ConfigService.setDrawerThemed(!ConfigService.drawerThemed)
                                                }

                                                Chip {
                                                    icon: "palette"
                                                    label: "Theme dock"
                                                    selected: ConfigService.dockThemedIcons
                                                    onClicked: ConfigService.setDockThemedIcons(!ConfigService.dockThemedIcons)
                                                }
                                            }

                                            Text {
                                                text: "Pinned Dock Apps (" + ConfigService.pinnedApps.length + " / " + Theme.dockMaxPinned + ")"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Repeater {
                                                model: ConfigService.pinnedApps
                                                delegate: Rectangle {
                                                    id: pinRow
                                                    required property string modelData
                                                    required property int index
                                                    readonly property var appObj: LauncherService.findApp(modelData)

                                                    Layout.fillWidth: true
                                                    height: Theme.focusBoxHeight
                                                    radius: height / 2
                                                    color: Theme.surfaceContainerHighest

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Theme.spaceMd
                                                        anchors.rightMargin: Theme.spaceSm
                                                        spacing: Theme.spaceSm

                                                        IconImage {
                                                            width: Theme.iconMd
                                                            height: Theme.iconMd
                                                            source: Quickshell.iconPath((pinRow.appObj && pinRow.appObj.icon) ? pinRow.appObj.icon : "application-x-executable", true)
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: (pinRow.appObj && pinRow.appObj.name) ? pinRow.appObj.name : pinRow.modelData
                                                            color: Theme.onSurface
                                                            font.family: Theme.fontUi
                                                            font.pixelSize: Theme.fontLabel
                                                            font.weight: Theme.weightMedium
                                                            elide: Text.ElideRight
                                                        }

                                                        SmallIconBtn {
                                                            icon: "arrow_upward"
                                                            visible: pinRow.index > 0
                                                            onTriggered: ConfigService.movePinnedApp(pinRow.index, pinRow.index - 1)
                                                        }

                                                        SmallIconBtn {
                                                            icon: "arrow_downward"
                                                            visible: pinRow.index < ConfigService.pinnedApps.length - 1
                                                            onTriggered: ConfigService.movePinnedApp(pinRow.index, pinRow.index + 1)
                                                        }

                                                        SmallIconBtn {
                                                            icon: "close"
                                                            onTriggered: ConfigService.unpinApp(pinRow.modelData)
                                                        }
                                                    }
                                                }
                                            }

                                            // Quick Add App Filter
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.topMargin: Theme.spaceXs
                                                height: Theme.inputHeight
                                                radius: height / 2
                                                color: Theme.surfaceContainer

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Theme.spaceMd
                                                    anchors.rightMargin: Theme.spaceMd
                                                    spacing: Theme.spaceSm

                                                    Icon {
                                                        name: "add"
                                                        size: Theme.iconSm
                                                        iconColor: Theme.primary
                                                    }

                                                    TextInput {
                                                        cursorDelegate: AccentCaret {}
                                                        selectionColor: Theme.primary
                                                        selectedTextColor: Theme.onPrimary
                                                        Layout.fillWidth: true
                                                        text: root.appFilter
                                                        color: Theme.onSurface
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        clip: true
                                                        onTextChanged: root.appFilter = text

                                                        Text {
                                                            visible: parent.text === ""
                                                            anchors.fill: parent
                                                            verticalAlignment: Text.AlignVCenter
                                                            text: "Search app to pin to dock..."
                                                            color: Theme.onSurfaceVariant
                                                            font: parent.font
                                                        }
                                                    }
                                                }
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Repeater {
                                                    model: {
                                                        const apps = LauncherService.searchApps(root.appFilter, 8);
                                                        const out = [];
                                                        for (let i = 0; i < apps.length; i++) {
                                                            if (!ConfigService.isPinned(apps[i])) out.push(apps[i]);
                                                        }
                                                        return out.slice(0, 6);
                                                    }
                                                    delegate: Chip {
                                                        required property var modelData
                                                        icon: "push_pin"
                                                        label: modelData.name || modelData.id
                                                        enabled: ConfigService.pinnedApps.length < Theme.dockMaxPinned
                                                        onClicked: ConfigService.pinApp(modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Bar Monitors Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: monCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: monCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "Top Bar Monitors"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Chip {
                                                    label: "All Monitors"
                                                    selected: ConfigService.barMonitors.length === 0
                                                    onClicked: ConfigService.clearBarMonitors()
                                                }

                                                Repeater {
                                                    model: Quickshell.screens
                                                    delegate: Chip {
                                                        required property ShellScreen modelData
                                                        label: modelData.name
                                                        selected: ConfigService.barMonitors.indexOf(modelData.name) !== -1
                                                        onClicked: ConfigService.toggleBarMonitor(modelData.name)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── TAB 4: WEATHER & SYSTEM ───────────────────
                                ColumnLayout {
                                    visible: root.activeTab === "system"
                                    Layout.fillWidth: true
                                    spacing: Theme.spaceMd

                                    // Weather Location Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: wxCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: wxCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Text {
                                                text: "Weather Location (wttr.in)"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontBody
                                                font.weight: Theme.weightMedium
                                            }

                                            Text {
                                                text: WeatherService.available
                                                      ? ("Current: " + WeatherService.tempC + " · " + WeatherService.condition + (WeatherService.areaName ? (" (" + WeatherService.areaName + ")") : ""))
                                                      : "Leave blank to auto-detect location via IP"
                                                color: Theme.onSurfaceVariant
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: Theme.inputHeight
                                                    radius: height / 2
                                                    color: Theme.surfaceContainer

                                                    TextInput {
                                                        cursorDelegate: AccentCaret {}
                                                        selectionColor: Theme.primary
                                                        selectedTextColor: Theme.onPrimary
                                                        id: weatherInput
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Theme.spaceMd
                                                        anchors.rightMargin: Theme.spaceMd
                                                        verticalAlignment: Text.AlignVCenter
                                                        color: Theme.onSurface
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontLabel
                                                        clip: true
                                                        onAccepted: ConfigService.setWeatherLocation(text)

                                                        Text {
                                                            visible: parent.text === ""
                                                            anchors.fill: parent
                                                            verticalAlignment: Text.AlignVCenter
                                                            text: "Auto-detect (e.g. Tokyo, London)"
                                                            color: Theme.onSurfaceVariant
                                                            font: parent.font
                                                        }
                                                    }
                                                }

                                                Chip {
                                                    icon: "check"
                                                    label: "Save"
                                                    selected: true
                                                    onClicked: ConfigService.setWeatherLocation(weatherInput.text)
                                                }

                                                Chip {
                                                    icon: "refresh"
                                                    label: "Refresh"
                                                    onClicked: WeatherService.refresh(true)
                                                }
                                            }
                                        }
                                    }

                                    // Config & Reset Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: sysCol.implicitHeight + Theme.spaceMd * 2
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh

                                        ColumnLayout {
                                            id: sysCol
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceMd

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0

                                                Text {
                                                    text: SystemInfoService.distroName + " · Kernel " + (SystemInfoService.kernelVersion || "Linux")
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                }

                                                Text {
                                                    text: ConfigService.configPath
                                                    color: Theme.onSurfaceVariant
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontCaption
                                                }
                                            }

                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                Chip {
                                                    icon: "code"
                                                    label: "Open config.json"
                                                    onClicked: {
                                                        ShellState.closePanel();
                                                        Quickshell.execDetached(["xdg-open", ConfigService.configPath]);
                                                    }
                                                }

                                                Chip {
                                                    icon: "restart_alt"
                                                    label: root.confirmReset ? "Click again to Reset" : "Reset Defaults"
                                                    selected: root.confirmReset
                                                    onClicked: {
                                                        if (root.confirmReset) {
                                                            ConfigService.resetDefaults();
                                                            weatherInput.text = "";
                                                            root.confirmReset = false;
                                                        } else {
                                                            root.confirmReset = true;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                            TouchScrollBar {
                                id: bodyScrollBar
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                target: bodyFlick
                            }
                        }
                    }
                }
            }
        }
    }

    component SettingSwitchRow: Rectangle {
        id: sRow

        property string title: ""
        property string subtitle: ""
        property string icon: ""
        property bool checked: false

        signal toggled()

        Layout.fillWidth: true
        height: Theme.tileHeight
        radius: Theme.radiusCard
        color: Theme.surfaceContainerHigh
        activeFocusOnTab: true

        Keys.onReturnPressed: event => { event.accepted = true; sRow.toggled(); }
        Keys.onSpacePressed: event => { event.accepted = true; sRow.toggled(); }

        StateLayer {
            radius: sRow.radius
            hovered: sMouse.containsMouse
            pressed: sMouse.pressed
            focused: sRow.activeFocus
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceLg
            anchors.rightMargin: Theme.spaceLg
            spacing: Theme.spaceMd

            Icon {
                name: sRow.icon
                filled: sRow.checked
                size: Theme.iconMd
                iconColor: sRow.checked ? Theme.primary : Theme.onSurfaceVariant
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: sRow.title
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    visible: sRow.subtitle !== ""
                    Layout.fillWidth: true
                    text: sRow.subtitle
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Theme.weightRegular
                    elide: Text.ElideRight
                }
            }

            // Material You Pill Switch
            Rectangle {
                width: Theme.focusBoxHeight
                height: Theme.toastBadgeHeight + Theme.spaceXs
                radius: height / 2
                color: sRow.checked ? Theme.primary : Theme.surfaceContainerHighest
                border.width: sRow.checked ? Theme.borderNone : Theme.borderOutline
                border.color: Theme.outlineVariant

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: sRow.checked ? (parent.width - width - Theme.spaceXs) : Theme.spaceXs
                    width: Theme.toastBadgeHeight - Theme.spaceXs
                    height: width
                    radius: height / 2
                    color: sRow.checked ? Theme.onPrimary : Theme.onSurfaceVariant

                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }
                }
            }
        }

        MouseArea {
            id: sMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sRow.toggled()
        }
    }

    component SmallIconBtn: Rectangle {
        id: sb

        property string icon: ""
        signal triggered()

        width: Theme.smallBtnSize
        height: Theme.smallBtnSize
        radius: height / 2
        color: Theme.colorTransparent
        activeFocusOnTab: true

        Keys.onReturnPressed: event => { event.accepted = true; sb.triggered(); }
        Keys.onSpacePressed: event => { event.accepted = true; sb.triggered(); }

        StateLayer {
            radius: sb.radius
            hovered: sbMouse.containsMouse
            pressed: sbMouse.pressed
            focused: sb.activeFocus
        }

        Icon {
            anchors.centerIn: parent
            name: sb.icon
            size: Theme.iconSm
            iconColor: Theme.onSurfaceVariant
        }

        MouseArea {
            id: sbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.triggered()
        }
    }
}
