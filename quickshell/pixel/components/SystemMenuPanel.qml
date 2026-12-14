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

    readonly property bool isOpen: ShellState.activePanel === "systemMenu"
    property bool panelShown: false
    property bool animOpen: false
    property string page: "menu" // "menu" | "about"
    property string confirmAction: "" // "" | "reboot" | "poweroff"
    property int focusIndex: 0

    function menuFocusTargets() {
        const list = [aboutHeaderCard];
        for (let i = 0; i < toolsRepeater.count; i++) {
            const it = toolsRepeater.itemAt(i);
            if (it) list.push(it);
        }
        list.push(sleepRow, restartRow, poweroffRow, lockRow, logoutRow);
        return list;
    }

    function moveFocus(delta) {
        if (page !== "menu") return;
        const list = menuFocusTargets();
        if (list.length === 0) return;
        const next = ((focusIndex + delta) % list.length + list.length) % list.length;
        focusIndex = next;
        confirmAction = "";
        if (list[next]) list[next].forceActiveFocus();
    }

    function setFocusByItem(item) {
        const list = menuFocusTargets();
        const idx = list.indexOf(item);
        if (idx >= 0) focusIndex = idx;
    }

    function focusCurrentMenuTarget() {
        if (!isOpen) return;
        if (page === "about") {
            aboutBackHeader.focusBack();
            return;
        }
        const list = menuFocusTargets();
        const idx = Math.max(0, Math.min(list.length - 1, focusIndex));
        if (list[idx]) list[idx].forceActiveFocus();
    }

    IpcHandler {
        target: "systemmenu"
        function toggle(): void { ShellState.toggleSystemMenu(); }
        function open(): void { ShellState.openSystemMenu(); }
        function close(): void {
            if (root.isOpen) ShellState.closePanel();
        }
    }

    IpcHandler {
        target: "powermenu"
        function open(): void { ShellState.openSystemMenu(); }
        function toggle(): void { ShellState.toggleSystemMenu(); }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { SystemInfoService.lockScreen(); }
    }

    Timer {
        id: hideTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) {
                root.panelShown = false;
                root.page = "menu";
                root.confirmAction = "";
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hideTimer.stop();
            page = "menu";
            confirmAction = "";
            focusIndex = 0;
            SystemInfoService.refreshUptime();
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => root.focusCurrentMenuTarget());
        } else {
            animOpen = false;
            hideTimer.restart();
        }
    }

    onPageChanged: {
        if (isOpen) {
            Qt.callLater(() => root.focusCurrentMenuTarget());
        }
    }

    onVisibleChanged: {
        if (visible && isOpen) {
            Qt.callLater(() => root.focusCurrentMenuTarget());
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
    WlrLayershell.namespace: "pixel-system-menu"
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
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: Theme.qsTopMargin
        anchors.leftMargin: Theme.barOuterMargin
        width: Theme.systemMenuWidth
        height: menuCard.height
        transformOrigin: Item.TopLeft
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner card (1 NumberAnimation: opacity)
        Rectangle {
            id: menuCard
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: bodyCol.implicitHeight + Theme.spaceLg * 2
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
                    if (root.page !== "menu") {
                        root.page = "menu";
                    } else if (root.confirmAction !== "") {
                        root.confirmAction = "";
                    } else {
                        ShellState.closePanel();
                    }
                }

                Keys.onPressed: event => {
                    if (root.page === "about") {
                        if (event.key === Qt.Key_Left || event.key === Qt.Key_Back || event.key === Qt.Key_Backspace) {
                            event.accepted = true;
                            root.page = "menu";
                        }
                        return;
                    }
                    if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                        event.accepted = true;
                        root.moveFocus(1);
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                        event.accepted = true;
                        root.moveFocus(-1);
                    } else if (event.key === Qt.Key_Home || event.key === Qt.Key_PageUp) {
                        event.accepted = true;
                        root.focusIndex = 0;
                        root.moveFocus(0);
                    } else if (event.key === Qt.Key_End || event.key === Qt.Key_PageDown) {
                        event.accepted = true;
                        const n = root.menuFocusTargets().length;
                        root.focusIndex = Math.max(0, n - 1);
                        root.moveFocus(0);
                    }
                }

                ColumnLayout {
                    id: bodyCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.spaceLg
                    spacing: Theme.spaceSm

                    // ── Main Apple-style System Menu Page ─────────────────────
                    ColumnLayout {
                        visible: root.page === "menu"
                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        // About This System header card
                        Rectangle {
                            id: aboutHeaderCard
                            Layout.fillWidth: true
                            height: Theme.tileHeight
                            radius: Theme.radiusCard
                            color: Theme.surfaceContainerHigh
                            border.width: activeFocus ? Theme.focusRingWidth : Theme.borderNone
                            border.color: Theme.primary
                            activeFocusOnTab: root.page === "menu" || activeFocus

                            onActiveFocusChanged: if (activeFocus) root.setFocusByItem(aboutHeaderCard)
                            Keys.onReturnPressed: event => { event.accepted = true; root.page = "about"; }
                            Keys.onSpacePressed: event => { event.accepted = true; root.page = "about"; }
                            Keys.onRightPressed: event => { event.accepted = true; root.page = "about"; }

                            StateLayer {
                                radius: aboutHeaderCard.radius
                                hovered: aboutMouse.containsMouse
                                pressed: aboutMouse.pressed
                                focused: aboutHeaderCard.activeFocus
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spaceMd
                                spacing: Theme.spaceMd

                                Rectangle {
                                    width: Theme.assistantBadgeSize
                                    height: Theme.assistantBadgeSize
                                    radius: height / 2
                                    color: Theme.primaryContainer

                                    DistroLogo {
                                        anchors.centerIn: parent
                                        width: Theme.iconMd
                                        height: Theme.iconMd
                                        logoColor: Theme.onPrimaryContainer
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: "About " + SystemInfoService.distroName
                                        color: Theme.onSurface
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightMedium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: SystemInfoService.kernelVersion ? ("Kernel " + SystemInfoService.kernelVersion) : "Hyprland · Quickshell"
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightRegular
                                        elide: Text.ElideRight
                                    }
                                }

                                Icon {
                                    name: "chevron_right"
                                    size: Theme.iconSm
                                    iconColor: Theme.onSurfaceVariant
                                }
                            }

                            MouseArea {
                                id: aboutMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.page = "about"
                            }
                        }

                        Item { height: Theme.spaceXs; Layout.fillWidth: true }

                        // System menu item helper via Repeater section 1: Desktop & Tools
                        Repeater {
                            id: toolsRepeater
                            model: [
                                { id: "settings", label: "System Settings...", icon: "tune", shortcut: "" },
                                { id: "wallpapers", label: "Wallpaper Switcher", icon: "wallpaper", shortcut: "Super+W" },
                                { id: "launcher", label: "App Launcher", icon: "search", shortcut: "Alt+Space" },
                                { id: "assistant", label: "Personal Assistant", icon: "auto_awesome", shortcut: "Super+A" }
                            ]
                            delegate: MenuActionRow {
                                required property var modelData
                                menuIcon: modelData.icon
                                menuLabel: modelData.label
                                menuShortcut: modelData.shortcut
                                tabEligible: root.page === "menu"
                                onTriggered: {
                                    if (modelData.id === "settings") {
                                        ShellState.openSettings();
                                    } else if (modelData.id === "wallpapers") {
                                        ShellState.toggleWallpaper();
                                    } else if (modelData.id === "launcher") {
                                        ShellState.toggleLauncher();
                                    } else if (modelData.id === "assistant") {
                                        ShellState.toggleAssistant();
                                    }
                                }
                            }
                        }

                        // Subtle divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: Theme.spaceXs
                            Layout.bottomMargin: Theme.spaceXs
                            height: Theme.borderOutline
                            color: Theme.outlineVariant
                            opacity: Theme.alphaDivider
                        }

                        // Section 2: Power & Hardware Actions
                        MenuActionRow {
                            id: sleepRow
                            menuIcon: "bedtime"
                            menuLabel: "Sleep"
                            menuShortcut: ""
                            tabEligible: root.page === "menu"
                            onTriggered: {
                                ShellState.closePanel();
                                SystemInfoService.sleepSystem();
                            }
                        }

                        MenuActionRow {
                            id: restartRow
                            menuIcon: "restart_alt"
                            menuLabel: root.confirmAction === "reboot" ? "Press again to Restart" : "Restart..."
                            menuShortcut: ""
                            destructiveHighlight: root.confirmAction === "reboot"
                            tabEligible: root.page === "menu"
                            onTriggered: {
                                if (root.confirmAction === "reboot") {
                                    ShellState.closePanel();
                                    SystemInfoService.restartSystem();
                                } else {
                                    root.confirmAction = "reboot";
                                }
                            }
                        }

                        MenuActionRow {
                            id: poweroffRow
                            menuIcon: "power_settings_new"
                            menuLabel: root.confirmAction === "poweroff" ? "Press again to Shut Down" : "Shut Down..."
                            menuShortcut: ""
                            destructiveHighlight: root.confirmAction === "poweroff"
                            tabEligible: root.page === "menu"
                            onTriggered: {
                                if (root.confirmAction === "poweroff") {
                                    ShellState.closePanel();
                                    SystemInfoService.shutdownSystem();
                                } else {
                                    root.confirmAction = "poweroff";
                                }
                            }
                        }

                        // Subtle divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: Theme.spaceXs
                            Layout.bottomMargin: Theme.spaceXs
                            height: Theme.borderOutline
                            color: Theme.outlineVariant
                            opacity: Theme.alphaDivider
                        }

                        // Section 3: Lock & Session
                        MenuActionRow {
                            id: lockRow
                            menuIcon: "lock"
                            menuLabel: "Lock Screen"
                            menuShortcut: "Super+L"
                            tabEligible: root.page === "menu"
                            onTriggered: {
                                ShellState.closePanel();
                                SystemInfoService.lockScreen();
                            }
                        }

                        MenuActionRow {
                            id: logoutRow
                            menuIcon: "logout"
                            menuLabel: "Log Out..."
                            menuShortcut: ""
                            tabEligible: root.page === "menu"
                            onTriggered: {
                                ShellState.closePanel();
                                SystemInfoService.logoutSession();
                            }
                        }
                    }

                    // ── Inline "About This System" Detail Page ─────────────────
                    ColumnLayout {
                        visible: root.page === "about"
                        Layout.fillWidth: true
                        spacing: Theme.spaceMd

                        DetailPageHeader {
                            id: aboutBackHeader
                            title: "About System"
                            backEnabled: root.page === "about"
                            onBackClicked: root.page = "menu"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Theme.spaceSm

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: Theme.mediaArtSize
                                height: Theme.mediaArtSize
                                radius: height / 2
                                color: Theme.primaryContainer

                                DistroLogo {
                                    anchors.centerIn: parent
                                    width: Theme.iconLg
                                    height: Theme.iconLg
                                    logoColor: Theme.onPrimaryContainer
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: SystemInfoService.distroName
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontTitle
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: SystemInfoService.hostname || "localhost"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                font.weight: Theme.weightRegular
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: specsCol.implicitHeight + Theme.spaceMd * 2
                            radius: Theme.radiusCard
                            color: Theme.surfaceContainerHigh

                            ColumnLayout {
                                id: specsCol
                                anchors.fill: parent
                                anchors.margins: Theme.spaceMd
                                spacing: Theme.spaceSm

                                Repeater {
                                    model: [
                                        { k: "Processor", v: SystemInfoService.cpuModel || "Unknown" },
                                        { k: "Memory", v: SystemInfoService.memTotal || "Unknown" },
                                        { k: "Kernel", v: SystemInfoService.kernelVersion || "Unknown" },
                                        { k: "Uptime", v: SystemInfoService.uptimeText || "Active" },
                                        { k: "Desktop", v: "Hyprland · Pixel Shell" }
                                    ]
                                    delegate: RowLayout {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        spacing: Theme.spaceSm

                                        Text {
                                            text: modelData.k
                                            color: Theme.onSurfaceVariant
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontCaption
                                            font.weight: Theme.weightMedium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignRight
                                            text: modelData.v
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
                }
            }
        }
    }

    component MenuActionRow: Rectangle {
        id: rowRoot

        property string menuIcon: ""
        property string menuLabel: ""
        property string menuShortcut: ""
        property bool destructiveHighlight: false
        property bool tabEligible: true

        signal triggered()

        Layout.fillWidth: true
        height: Theme.systemMenuRowHeight
        radius: height / 2
        color: destructiveHighlight ? Theme.errorContainer : Theme.colorTransparent
        border.width: activeFocus ? Theme.focusRingWidth : Theme.borderNone
        border.color: rowRoot.destructiveHighlight ? Theme.error : Theme.primary
        activeFocusOnTab: rowRoot.tabEligible || rowRoot.activeFocus

        onActiveFocusChanged: if (activeFocus) root.setFocusByItem(rowRoot)
        Keys.onReturnPressed: event => { event.accepted = true; rowRoot.triggered(); }
        Keys.onSpacePressed: event => { event.accepted = true; rowRoot.triggered(); }

        StateLayer {
            radius: rowRoot.radius
            hovered: rowMouse.containsMouse
            pressed: rowMouse.pressed
            focused: rowRoot.activeFocus
            layerColor: rowRoot.destructiveHighlight ? Theme.onErrorContainer : Theme.onSurface
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            spacing: Theme.spaceMd

            Icon {
                name: rowRoot.menuIcon
                filled: rowRoot.destructiveHighlight
                size: Theme.iconMd
                iconColor: rowRoot.destructiveHighlight ? Theme.onErrorContainer : Theme.onSurfaceVariant
            }

            Text {
                Layout.fillWidth: true
                text: rowRoot.menuLabel
                color: rowRoot.destructiveHighlight ? Theme.onErrorContainer : Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: Theme.weightMedium
                elide: Text.ElideRight
            }

            Text {
                visible: rowRoot.menuShortcut !== ""
                text: rowRoot.menuShortcut
                color: rowRoot.destructiveHighlight ? Theme.onErrorContainer : Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                font.weight: Theme.weightRegular
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowRoot.triggered()
        }
    }
}
