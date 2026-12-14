import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

Variants {
    model: {
        const all = Quickshell.screens || [];
        const filter = ConfigService.barMonitors;
        if (!filter || filter.length === 0) return all;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            if (all[i] && filter.indexOf(all[i].name) !== -1) out.push(all[i]);
        }
        return out.length > 0 ? out : all;
    }

    PanelWindow {
        id: barWin
        required property ShellScreen modelData
        screen: modelData

        WlrLayershell.namespace: "pixel-topbar"
        WlrLayershell.layer: WlrLayer.Top
        exclusiveZone: Theme.barIslandHeight + Theme.barOuterMargin

        anchors {
            top: true
            left: true
            right: true
        }

        margins {
            top: Theme.barOuterMargin
            left: Theme.barOuterMargin
            right: Theme.barOuterMargin
        }

        implicitHeight: Theme.barIslandHeight
        color: Theme.colorTransparent

        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property int activeWsId: {
            if (monitor && monitor.activeWorkspace) return monitor.activeWorkspace.id;
            if (Hyprland.focusedWorkspace) return Hyprland.focusedWorkspace.id;
            return 1;
        }
        readonly property var activeToplevel: {
            const t = Hyprland.activeToplevel;
            if (!t) return null;
            if (t.workspace && t.workspace.id !== barWin.activeWsId) return null;
            return t;
        }
        readonly property string activeClass: {
            if (!activeToplevel) return "";
            if (activeToplevel.lastIpcObject && activeToplevel.lastIpcObject.class) return activeToplevel.lastIpcObject.class;
            if (activeToplevel.wayland && activeToplevel.wayland.appId) return activeToplevel.wayland.appId;
            return "";
        }
        readonly property string activeTitle: activeToplevel ? (activeToplevel.title || "") : ""
        readonly property var activeAppEntry: activeClass ? LauncherService.findApp(activeClass) : null
        readonly property string activeAppName: {
            if (!activeToplevel) return "";
            if (activeAppEntry && activeAppEntry.name) return activeAppEntry.name;
            return activeClass || activeTitle;
        }
        readonly property bool hasActiveWindow: activeToplevel !== null && activeAppName !== ""
        readonly property string activeIconSource: {
            if (!hasActiveWindow) return "";
            const iconName = (activeAppEntry && activeAppEntry.icon) ? activeAppEntry.icon : activeClass;
            return Quickshell.iconPath(iconName || "application-x-executable", true) || "";
        }

        Item {
            anchors.fill: parent

            // ── Left Island: Distro Menu | Workspaces + Active Window ───────
            Rectangle {
                id: leftIsland
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.barIslandHeight
                width: Math.min(
                    leftRow.implicitWidth + Theme.dp(5) + Theme.spaceLg,
                    Math.max(Theme.barIslandHeight, (parent.width - centerIsland.width) / 2 - Theme.spaceMd)
                )
                radius: height / 2
                color: Theme.islandFill
                border.width: Theme.borderOutline
                border.color: Theme.islandEdge
                clip: true

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durationState
                        easing.type: Theme.easingEnter
                    }
                }

                RowLayout {
                    id: leftRow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.dp(5)
                    spacing: Theme.dp(11)

                    // Quiet menu mark, with a tonal rounded-square interaction surface.
                    Rectangle {
                        id: systemBtn
                        readonly property bool menuOpen: ShellState.activePanel === "systemMenu"
                        readonly property bool hovered: systemMouse.containsMouse
                        readonly property bool pressed: systemMouse.pressed

                        Layout.preferredWidth: Theme.dp(30)
                        Layout.preferredHeight: Theme.dp(30)
                        Layout.alignment: Qt.AlignVCenter
                        radius: Theme.dp(11)
                        color: menuOpen
                               ? Theme.primary
                               : Theme.primaryContainer
                        scale: pressed ? 0.92 : 1.0
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: "System menu"

                        Behavior on scale {
                            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
                        }

                        Behavior on radius {
                            NumberAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durationState
                                easing.type: Theme.easingEnter
                            }
                        }

                        Keys.onReturnPressed: event => {
                            event.accepted = true;
                            ShellState.toggleSystemMenu(barWin.modelData.name);
                        }
                        Keys.onSpacePressed: event => {
                            event.accepted = true;
                            ShellState.toggleSystemMenu(barWin.modelData.name);
                        }

                        StateLayer {
                            radius: systemBtn.radius
                            hovered: systemBtn.hovered
                            pressed: systemBtn.pressed
                            focused: systemBtn.activeFocus
                            layerColor: systemBtn.menuOpen ? Theme.onPrimary : Theme.onSurface
                        }

                        DistroLogo {
                            anchors.centerIn: parent
                            compact: true
                            width: Theme.dp(22)
                            height: Theme.dp(22)
                            logoColor: systemBtn.menuOpen
                                       ? Theme.onPrimary
                                       : Theme.onPrimaryContainer
                        }

                        MouseArea {
                            id: systemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    ShellState.toggleLauncher(barWin.modelData.name);
                                } else {
                                    ShellState.toggleSystemMenu(barWin.modelData.name);
                                }
                            }
                        }
                    }

                    // Workspace Dots / Active Pill
                    Row {
                        id: wsRow
                        spacing: Theme.dp(7)
                        Layout.alignment: Qt.AlignVCenter

                        Repeater {
                            model: Theme.barMaxWorkspaces
                            delegate: Rectangle {
                                id: wsDot
                                required property int index
                                readonly property int wsId: index + 1
                                readonly property var wsObj: {
                                    const list = Hyprland.workspaces.values;
                                    for (let i = 0; i < list.length; i++) {
                                        if (list[i] && list[i].id === wsId) return list[i];
                                    }
                                    return null;
                                }
                                readonly property bool isActive: barWin.activeWsId === wsId
                                readonly property bool isUrgent: wsObj ? wsObj.urgent : false
                                readonly property bool isOccupied: Hyprland.toplevels.values.some(window => window.workspace?.id === wsId)

                                visible: isActive || wsObj !== null || isUrgent || wsId <= Theme.barDefaultWorkspaces
                                anchors.verticalCenter: parent.verticalCenter
                                width: isActive ? Theme.wsActiveWidth : Theme.wsDotSize
                                height: Theme.wsDotSize
                                radius: height / 2
                                color: isActive ? Theme.primary : isUrgent ? Theme.error : isOccupied ? Theme.onSurfaceVariant : Theme.outlineVariant
                                activeFocusOnTab: true

                                Behavior on width {
                                    NumberAnimation {
                                        duration: Theme.durationState
                                        easing.type: Theme.easingEnter
                                    }
                                }

                                Keys.onReturnPressed: event => {
                                    event.accepted = true;
                                    Hyprland.dispatch("workspace " + wsDot.wsId);
                                }
                                Keys.onSpacePressed: event => {
                                    event.accepted = true;
                                    Hyprland.dispatch("workspace " + wsDot.wsId);
                                }

                                StateLayer {
                                    radius: wsDot.radius
                                    hovered: wsMouse.containsMouse
                                    pressed: wsMouse.pressed
                                    focused: wsDot.activeFocus
                                    layerColor: wsDot.isActive ? Theme.onPrimary : Theme.onSurface
                                }

                                MouseArea {
                                    id: wsMouse
                                    anchors.fill: parent
                                    anchors.margins: -Theme.spaceXs
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Hyprland.dispatch("workspace " + wsDot.wsId)
                                }
                            }
                        }
                    }

                    // Material separator between workspaces and window title
                    Rectangle {
                        Layout.preferredWidth: Theme.borderOutline
                        Layout.preferredHeight: Theme.spaceLg
                        Layout.alignment: Qt.AlignVCenter
                        color: Theme.outlineVariant
                        opacity: Theme.alphaOutlineBorder
                    }

                    // Active App Logo + Name, or Hyprland Logo + "Workspace N" when empty
                    Item {
                        id: titleBox
                        Layout.preferredWidth: Theme.iconSm + Theme.spaceSm + titleText.implicitWidth
                        Layout.maximumWidth: Math.min(
                            Theme.barTitleMaxWidth,
                            Math.max(Theme.iconSm, (barWin.width - centerIsland.width) / 2 - systemBtn.width - wsRow.implicitWidth - Theme.spaceXl * 2)
                        )
                        Layout.fillHeight: true

                        Row {
                            id: titleRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spaceSm

                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.iconSm
                                height: Theme.iconSm

                                IconImage {
                                    anchors.fill: parent
                                    visible: barWin.hasActiveWindow && barWin.activeIconSource !== ""
                                    source: barWin.activeIconSource
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    visible: barWin.hasActiveWindow && barWin.activeIconSource === ""
                                    name: "web_asset"
                                    size: Theme.iconSm
                                    iconColor: Theme.onSurfaceVariant
                                }

                                HyprlandLogo {
                                    anchors.fill: parent
                                    visible: !barWin.hasActiveWindow
                                    logoColor: Theme.primary
                                }
                            }

                            Text {
                                id: titleText
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, Math.max(0, titleBox.width - Theme.iconSm - Theme.spaceSm))
                                text: barWin.hasActiveWindow ? barWin.activeAppName : ("Workspace " + barWin.activeWsId)
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: titleHover
                            anchors.fill: parent
                            hoverEnabled: true
                        }

                        PopupWindow {
                            visible: titleHover.containsMouse && barWin.hasActiveWindow && barWin.activeTitle !== ""
                            color: Theme.colorTransparent
                            anchor.window: barWin
                            anchor.adjustment: PopupAdjustment.Flip
                            anchor.onAnchoring: {
                                if (!barWin.contentItem) return;
                                anchor.rect = barWin.contentItem.mapFromItem(
                                    titleBox, 0, titleBox.height + Theme.spaceXs,
                                    titleBox.width, titleBox.height
                                );
                            }
                            implicitWidth: tipCard.width
                            implicitHeight: tipCard.height

                            Rectangle {
                                id: tipCard
                                width: Math.min(Theme.barTooltipMaxWidth, tipText.implicitWidth + Theme.spaceMd * 2)
                                height: tipText.implicitHeight + Theme.spaceSm * 2
                                radius: Theme.radiusChip
                                color: Theme.surfaceContainerHigh
                                border.width: Theme.borderNone

                                Text {
                                    id: tipText
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: Theme.spaceMd
                                    anchors.rightMargin: Theme.spaceMd
                                    text: barWin.activeTitle
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Theme.weightRegular
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // ── Center Island ("Pixel Now Bar"): Date + Clock + Weather + Notifications
            Rectangle {
                id: centerIsland
                readonly property bool hasUnread: ConfigService.notificationsEnabled && NotificationService.unreadCount > 0 && !NotificationService.dnd
                readonly property color fgPrimary: ShellState.notificationsOpen ? Theme.onPrimaryContainer : Theme.onSurface
                readonly property color fgMuted: ShellState.notificationsOpen ? Theme.onPrimaryContainer : Theme.onSurfaceVariant

                visible: true
                anchors.centerIn: parent
                height: Theme.barIslandHeight
                width: Math.min(Theme.nowBarMaxWidth, nowRow.implicitWidth + Theme.spaceLg * 2)
                radius: height / 2
                color: ShellState.notificationsOpen ? Theme.primaryContainer : Theme.islandFill
                border.width: Theme.borderOutline
                border.color: Theme.islandEdge
                activeFocusOnTab: true

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durationState
                        easing.type: Theme.easingEnter
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durationState
                        easing.type: Theme.easingEnter
                    }
                }

                Keys.onReturnPressed: event => {
                    if (!ConfigService.notificationsEnabled) return;
                    event.accepted = true;
                    ShellState.toggleNotificationsPanel(barWin.modelData.name);
                }
                Keys.onSpacePressed: event => {
                    if (!ConfigService.notificationsEnabled) return;
                    event.accepted = true;
                    ShellState.toggleNotificationsPanel(barWin.modelData.name);
                }

                StateLayer {
                    radius: centerIsland.radius
                    hovered: centerMouse.containsMouse
                    pressed: centerMouse.pressed
                    focused: centerIsland.activeFocus
                    enabled: ConfigService.notificationsEnabled
                    layerColor: centerIsland.fgPrimary
                }

                Row {
                    id: nowRow
                    anchors.centerIn: parent
                    spacing: Theme.spaceSm

                    // Date
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ClockService.dateText
                        color: centerIsland.fgMuted
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: timeLabel.implicitWidth + Theme.dp(22)
                        height: Theme.dp(28)
                        radius: height / 2
                        color: Theme.islandInset
                        Text {
                            id: timeLabel
                            anchors.centerIn: parent
                            text: Qt.formatDateTime(ClockService.currentDate, "h:mm ap").toUpperCase()
                            color: ShellState.notificationsOpen ? centerIsland.fgPrimary : Theme.primary
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    // Weather chip
                    Row {
                        visible: WeatherService.available && WeatherService.tempC !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spaceXs

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: WeatherService.iconName
                            size: Theme.iconSm
                            iconColor: centerIsland.fgMuted
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ("" + WeatherService.tempC).endsWith("°") ? WeatherService.tempC : (WeatherService.tempC + "°")
                            color: centerIsland.fgMuted
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            font.weight: Theme.weightMedium
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    // DND indicator
                    Icon {
                        visible: NotificationService.dnd
                        anchors.verticalCenter: parent.verticalCenter
                        name: "notifications_off"
                        size: Theme.iconSm
                        iconColor: centerIsland.fgMuted
                    }

                    // Unread notifications pill
                    Rectangle {
                        visible: centerIsland.hasUnread
                        anchors.verticalCenter: parent.verticalCenter
                        width: unreadRow.implicitWidth + Theme.spaceSm * 2
                        height: Theme.dp(26)
                        radius: height / 2
                        color: Theme.primary

                        Row {
                            id: unreadRow
                            anchors.centerIn: parent
                            spacing: Theme.spaceXs

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "notifications"
                                filled: true
                                size: Theme.iconSm
                                iconColor: Theme.onPrimary
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: NotificationService.unreadCount > 9 ? "9+" : ("" + NotificationService.unreadCount)
                                color: Theme.onPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.weight: Theme.weightMedium
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }
                }

                MouseArea {
                    id: centerMouse
                    anchors.fill: parent
                    enabled: ConfigService.notificationsEnabled
                    hoverEnabled: ConfigService.notificationsEnabled
                    cursorShape: ConfigService.notificationsEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: ShellState.toggleNotificationsPanel(barWin.modelData.name)
                }
            }

            // ── Right Area: Now Playing Media + System Tray + Status Island ──
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spaceSm

                // Now Playing Media Pill (visible when an MPRIS player is active)
                Rectangle {
                    id: mediaPill
                    readonly property bool playing: MediaService.playing
                    readonly property color fgMain: Theme.onSurface
                    readonly property color fgSub: Theme.onSurfaceVariant

                    readonly property real availableWidth: Math.max(0,
                        (barWin.width - centerIsland.width) / 2 - rightIsland.width
                        - (trayIsland.visible ? trayIsland.width + Theme.spaceSm : 0) - Theme.spaceLg)
                    readonly property real idealWidth: Math.min(Theme.nowMediaMaxWidth, mediaTitle.implicitWidth)
                        + Theme.iconLg + Theme.spaceSm + Theme.trayButtonSize * 3
                        + Theme.spaceXs * 3 + Theme.spaceMd * 2
                    visible: ConfigService.showMediaPill && MediaService.hasPlayer && availableWidth >= Theme.dp(52)
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barIslandHeight
                    width: Math.min(idealWidth, availableWidth)
                    radius: height / 2
                    color: Theme.islandFill
                    border.width: Theme.borderOutline
                    border.color: Theme.islandEdge
                    clip: true

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    Row {
                        id: mediaRow
                        anchors.centerIn: parent
                        width: trackTrigger.visible ? Math.max(0, mediaPill.width - Theme.spaceMd * 2) : playBtn.width
                        spacing: Theme.spaceXs

                        // Clickable album art + track title -> toggles Quick Settings
                        Item {
                            id: trackTrigger
                            anchors.verticalCenter: parent.verticalCenter
                            visible: mediaPill.width >= Theme.dp(96)
                            width: Math.max(0, mediaRow.width - playBtn.width
                                - (prevBtn.visible ? prevBtn.width : 0)
                                - (nextBtn.visible ? nextBtn.width : 0)
                                - Theme.spaceXs * (1 + (prevBtn.visible ? 1 : 0) + (nextBtn.visible ? 1 : 0)))
                            height: Theme.trayButtonSize

                            StateLayer {
                                radius: height / 2
                                hovered: trackMouse.containsMouse
                                pressed: trackMouse.pressed
                                focused: false
                                layerColor: mediaPill.fgMain
                            }

                            Row {
                                id: trackInner
                                anchors.centerIn: parent
                                width: trackTrigger.width
                                spacing: Theme.spaceSm

                                ClippingRectangle {
                                    id: barArt
                                    visible: trackTrigger.width >= Theme.dp(82)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.iconLg
                                    height: Theme.iconLg
                                    radius: Theme.dp(8)
                                    color: mediaPill.playing ? Theme.primary : Theme.surfaceContainerHigh

                                    Image {
                                        id: barArtImg
                                        anchors.fill: parent
                                        source: MediaService.artUrl
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: MediaService.artUrl !== "" && status === Image.Ready
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        visible: !barArtImg.visible
                                        name: "music_note"
                                        filled: true
                                        size: Theme.iconSm
                                        iconColor: mediaPill.playing ? Theme.onPrimary : Theme.primary
                                    }
                                }

                                Item {
                                    id: titleViewport
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, trackInner.width - (barArt.visible ? barArt.width + trackInner.spacing : 0))
                                    height: Theme.trayButtonSize
                                    clip: true
                                    onWidthChanged: {
                                        if (titleMarquee.running) titleMarquee.restart();
                                        else mediaTitle.x = 0;
                                    }

                                    Text {
                                        id: mediaTitle
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: {
                                            const t = MediaService.title || MediaService.identity || "Media";
                                            const a = MediaService.artist;
                                            return a ? (t + " · " + a) : t;
                                        }
                                        color: mediaPill.fgMain
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontLabel
                                        font.weight: Theme.weightMedium
                                        onTextChanged: if (titleMarquee.running) titleMarquee.restart()

                                        SequentialAnimation {
                                            id: titleMarquee
                                            running: mediaPill.visible && titleViewport.visible
                                                && mediaTitle.implicitWidth > titleViewport.width + Theme.spaceSm
                                            loops: Animation.Infinite
                                            onStopped: mediaTitle.x = 0
                                            PauseAnimation { duration: 1100 }
                                            NumberAnimation {
                                                target: mediaTitle
                                                property: "x"
                                                from: 0
                                                to: -Math.max(0, mediaTitle.implicitWidth - titleViewport.width)
                                                duration: Math.max(1500, (mediaTitle.implicitWidth - titleViewport.width) * 35)
                                                easing.type: Easing.Linear
                                            }
                                            PauseAnimation { duration: 1100 }
                                            NumberAnimation {
                                                target: mediaTitle
                                                property: "x"
                                                to: 0
                                                duration: Theme.durationPanel
                                                easing.type: Theme.easingEnter
                                            }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: trackMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.toggleQuickSettings("main", barWin.modelData.name)
                            }
                        }

                        // Previous track circular button
                        Rectangle {
                            id: prevBtn
                            visible: MediaService.canGoPrevious && mediaPill.width >= Theme.dp(230)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.trayButtonSize
                            height: Theme.trayButtonSize
                            radius: height / 2
                            color: Theme.colorTransparent
                            activeFocusOnTab: true

                            Keys.onReturnPressed: event => { event.accepted = true; MediaService.previous(); }
                            Keys.onSpacePressed: event => { event.accepted = true; MediaService.previous(); }

                            StateLayer {
                                radius: prevBtn.radius
                                hovered: prevMouse.containsMouse
                                pressed: prevMouse.pressed
                                focused: prevBtn.activeFocus
                                layerColor: mediaPill.fgMain
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "skip_previous"
                                size: Theme.iconSm
                                iconColor: mediaPill.fgSub
                            }

                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.previous()
                            }
                        }

                        // Play / Pause circular button
                        Rectangle {
                            id: playBtn
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.trayButtonSize
                            height: Theme.trayButtonSize
                            radius: mediaPill.playing ? Theme.dp(11) : height / 2
                            Behavior on radius { NumberAnimation { duration: Theme.durationState } }
                            color: mediaPill.playing ? Theme.primary : Theme.islandInset
                            activeFocusOnTab: true

                            Keys.onReturnPressed: event => { event.accepted = true; MediaService.togglePlaying(); }
                            Keys.onSpacePressed: event => { event.accepted = true; MediaService.togglePlaying(); }

                            StateLayer {
                                radius: playBtn.radius
                                hovered: playMouse.containsMouse
                                pressed: playMouse.pressed
                                focused: playBtn.activeFocus
                                layerColor: mediaPill.playing ? Theme.onPrimary : Theme.onSurface
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: mediaPill.playing ? "pause" : "play_arrow"
                                filled: true
                                size: Theme.iconSm
                                iconColor: mediaPill.playing ? Theme.onPrimary : Theme.onSurface
                            }

                            MouseArea {
                                id: playMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.togglePlaying()
                            }
                        }

                        // Next track circular button
                        Rectangle {
                            id: nextBtn
                            visible: MediaService.canGoNext && mediaPill.width >= Theme.dp(230)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.trayButtonSize
                            height: Theme.trayButtonSize
                            radius: height / 2
                            color: Theme.colorTransparent
                            activeFocusOnTab: true

                            Keys.onReturnPressed: event => { event.accepted = true; MediaService.next(); }
                            Keys.onSpacePressed: event => { event.accepted = true; MediaService.next(); }

                            StateLayer {
                                radius: nextBtn.radius
                                hovered: nextMouse.containsMouse
                                pressed: nextMouse.pressed
                                focused: nextBtn.activeFocus
                                layerColor: mediaPill.fgMain
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "skip_next"
                                size: Theme.iconSm
                                iconColor: mediaPill.fgSub
                            }

                            MouseArea {
                                id: nextMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.next()
                            }
                        }
                    }
                }

                // System tray application icons
                Rectangle {
                    id: trayIsland
                    visible: ConfigService.showSystemTray && SystemTray.items.values.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barIslandHeight
                    width: trayRow.implicitWidth + Theme.spaceMd
                    radius: height / 2
                    color: Theme.islandFill
                    border.width: Theme.borderOutline
                    border.color: Theme.islandEdge

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    Row {
                        id: trayRow
                        anchors.centerIn: parent
                        spacing: Theme.dp(2)

                        Repeater {
                            model: ConfigService.showSystemTray ? SystemTray.items : 0

                            delegate: Rectangle {
                                id: trayItemBtn
                                required property SystemTrayItem modelData

                                width: Theme.trayButtonSize
                                height: Theme.trayButtonSize
                                radius: height / 2
                                color: Theme.colorTransparent
                                activeFocusOnTab: true

                                Keys.onReturnPressed: event => {
                                    event.accepted = true;
                                    if (trayItemBtn.modelData.onlyMenu && trayItemBtn.modelData.hasMenu) {
                                        trayMenuAnchor.open();
                                    } else {
                                        trayItemBtn.modelData.activate();
                                    }
                                }
                                Keys.onSpacePressed: event => {
                                    event.accepted = true;
                                    if (trayItemBtn.modelData.hasMenu) trayMenuAnchor.open();
                                    else trayItemBtn.modelData.activate();
                                }

                                StateLayer {
                                    radius: trayItemBtn.radius
                                    hovered: trayMouse.containsMouse
                                    pressed: trayMouse.pressed
                                    focused: trayItemBtn.activeFocus
                                }

                                IconImage {
                                    anchors.centerIn: parent
                                    width: Theme.trayIconSize
                                    height: Theme.trayIconSize
                                    source: trayItemBtn.modelData.icon
                                }

                                QsMenuAnchor {
                                    id: trayMenuAnchor
                                    menu: trayItemBtn.modelData.menu
                                    anchor.window: trayItemBtn.QsWindow.window
                                    anchor.adjustment: PopupAdjustment.Flip
                                    anchor.onAnchoring: {
                                        const win = trayItemBtn.QsWindow.window;
                                        if (!win || !win.contentItem) return;
                                        const rect = win.contentItem.mapFromItem(
                                            trayItemBtn, 0, trayItemBtn.height + Theme.spaceXs,
                                            trayItemBtn.width, trayItemBtn.height
                                        );
                                        trayMenuAnchor.anchor.rect = rect;
                                    }
                                }

                                MouseArea {
                                    id: trayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            if (trayItemBtn.modelData.hasMenu) trayMenuAnchor.open();
                                        } else if (mouse.button === Qt.MiddleButton) {
                                            trayItemBtn.modelData.secondaryActivate();
                                        } else if (trayItemBtn.modelData.onlyMenu && trayItemBtn.modelData.hasMenu) {
                                            trayMenuAnchor.open();
                                        } else {
                                            trayItemBtn.modelData.activate();
                                        }
                                    }
                                    onWheel: wheel => {
                                        trayItemBtn.modelData.scroll(wheel.angleDelta.y, false);
                                    }
                                }
                            }
                        }
                    }
                }

                // Right Island: Wi-Fi, Bluetooth, Volume, Battery
                Rectangle {
                    id: rightIsland
                    readonly property bool hasLiveIndicators: ToolsService.recording || CaffeineService.active || NightLightService.active || NotificationService.dnd
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barIslandHeight
                    width: rightRow.implicitWidth + Theme.spaceLg * 2
                    radius: height / 2
                    color: ShellState.activePanel === "quickSettings" ? Theme.glassSurfaceContainerHighest : Theme.islandFill
                    border.width: Theme.borderOutline
                    border.color: Theme.islandEdge
                    activeFocusOnTab: true

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durationState
                            easing.type: Theme.easingEnter
                        }
                    }

                    Keys.onReturnPressed: event => {
                        event.accepted = true;
                        ShellState.toggleQuickSettings("main", barWin.modelData.name);
                    }
                    Keys.onSpacePressed: event => {
                        event.accepted = true;
                        ShellState.toggleQuickSettings("main", barWin.modelData.name);
                    }

                    StateLayer {
                        radius: rightIsland.radius
                        hovered: rightMouse.containsMouse
                        pressed: rightMouse.pressed
                        focused: rightIsland.activeFocus
                    }

                    MouseArea {
                        id: rightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.toggleQuickSettings("main", barWin.modelData.name)
                    }

                    RowLayout {
                        id: rightRow
                        anchors.centerIn: parent
                        spacing: Theme.spaceMd

                        RowLayout {
                            id: modeRow
                            visible: rightIsland.hasLiveIndicators
                            spacing: Theme.spaceXs
                        // Active Mode Indicators (Recording, Caffeine, Night Light, DND)
                        Rectangle {
                            visible: ToolsService.recording
                            Layout.preferredHeight: Theme.barStatusBadgeSize
                            Layout.preferredWidth: recRow.implicitWidth + Theme.spaceSm * 2
                            radius: height / 2
                            color: Theme.errorContainer

                            Row {
                                id: recRow
                                anchors.centerIn: parent
                                spacing: Theme.spaceXs

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "radio_button_checked"
                                    filled: true
                                    size: Theme.iconSm
                                    iconColor: Theme.onErrorContainer
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "REC"
                                    color: Theme.onErrorContainer
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Theme.weightMedium
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ToolsService.stopRecord()
                            }
                        }

                        Rectangle {
                            visible: CaffeineService.active
                            Layout.preferredWidth: Theme.barStatusBadgeSize
                            Layout.preferredHeight: Theme.barStatusBadgeSize
                            radius: height / 2
                            color: Theme.primaryContainer

                            Icon {
                                anchors.centerIn: parent
                                name: "coffee"
                                filled: true
                                size: Theme.iconSm
                                iconColor: Theme.onPrimaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CaffeineService.toggle()
                            }
                        }

                        Rectangle {
                            visible: NightLightService.active
                            Layout.preferredWidth: Theme.barStatusBadgeSize
                            Layout.preferredHeight: Theme.barStatusBadgeSize
                            radius: height / 2
                            color: Theme.primaryContainer

                            Icon {
                                anchors.centerIn: parent
                                name: "nightlight"
                                filled: true
                                size: Theme.iconSm
                                iconColor: Theme.onPrimaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NightLightService.toggle()
                            }
                        }

                        Rectangle {
                            visible: NotificationService.dnd
                            Layout.preferredWidth: Theme.barStatusBadgeSize
                            Layout.preferredHeight: Theme.barStatusBadgeSize
                            radius: height / 2
                            color: Theme.primaryContainer

                            Icon {
                                anchors.centerIn: parent
                                name: "bedtime"
                                filled: true
                                size: Theme.iconSm
                                iconColor: Theme.onPrimaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.toggleDnd()
                            }
                        }
                        }

                        Rectangle {
                            visible: rightIsland.hasLiveIndicators
                            Layout.preferredWidth: Theme.borderOutline
                            Layout.preferredHeight: Theme.iconMd
                            color: Theme.outlineVariant
                        }

                        // Wi-Fi / Network
                        Icon {
                            name: {
                                if (NetworkService.ethernetConnected) return "lan";
                                if (!NetworkService.wifiEnabled) return "wifi_off";
                                if (!NetworkService.connected) return "signal_wifi_0_bar";
                                if (NetworkService.signal >= 75) return "network_wifi";
                                if (NetworkService.signal >= 40) return "network_wifi_3_bar";
                                return "network_wifi_1_bar";
                            }
                            filled: NetworkService.connected || NetworkService.ethernetConnected
                            size: Theme.iconMd
                            iconColor: (NetworkService.connected || NetworkService.ethernetConnected) ? Theme.onSurface : Theme.onSurfaceVariant
                        }

                        // Bluetooth
                        Icon {
                            visible: BluetoothService.available
                            name: {
                                if (!BluetoothService.enabled) return "bluetooth_disabled";
                                if (BluetoothService.connectedName !== "") return "bluetooth_connected";
                                return "bluetooth";
                            }
                            filled: BluetoothService.connectedName !== ""
                            size: Theme.iconMd
                            iconColor: BluetoothService.connectedName !== "" ? Theme.primary : (BluetoothService.enabled ? Theme.onSurface : Theme.onSurfaceVariant)
                        }

                        // Volume
                        Icon {
                            name: {
                                if (AudioService.muted || AudioService.volumePercent === 0) return "volume_off";
                                if (AudioService.volumePercent < 40) return "volume_down";
                                return "volume_up";
                            }
                            filled: !AudioService.muted
                            size: Theme.iconMd
                            iconColor: AudioService.muted ? Theme.onSurfaceVariant : Theme.onSurface
                        }

                        Rectangle {
                            visible: BatteryService.present
                            Layout.preferredWidth: Theme.borderOutline
                            Layout.preferredHeight: Theme.dp(16)
                            color: Theme.islandEdge
                        }

                        // Battery
                        RowLayout {
                            visible: BatteryService.present
                            spacing: Theme.spaceXs

                            Icon {
                                name: {
                                    if (BatteryService.charging) return "battery_charging_full";
                                    if (BatteryService.low) return "battery_alert";
                                    if (BatteryService.percentage >= 90) return "battery_full";
                                    if (BatteryService.percentage >= 60) return "battery_5_bar";
                                    if (BatteryService.percentage >= 30) return "battery_3_bar";
                                    return "battery_1_bar";
                                }
                                filled: true
                                size: Theme.iconMd
                                iconColor: BatteryService.low ? Theme.error : (BatteryService.charging ? Theme.primary : Theme.onSurface)
                            }

                            Text {
                                text: BatteryService.percentage + "%"
                                color: BatteryService.low ? Theme.error : Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                font.weight: Theme.weightMedium
                                font.features: ({ "tnum": 1 })
                            }
                        }

                    }

                }
            }
        }
    }
}
