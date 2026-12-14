pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../primitives"
import "../../services"

Scope {
    id: root

    readonly property bool menuOpen: ConfigService.widgetsEnabled && ShellState.widgetMenuId !== ""
    readonly property bool isDesktopMenu: ShellState.widgetMenuId === "__desktop__"
    property string renamePath: ""
    property string renameInitial: ""
    readonly property bool settingsOpen: ConfigService.widgetsEnabled && ShellState.widgetSettingsId !== ""
    readonly property var rawMenuInstance: (menuOpen && !isDesktopMenu) ? WidgetsService.findInstance(ShellState.widgetMenuId) : null
    readonly property var menuInstance: rawMenuInstance ? WidgetsService.layoutInstance(rawMenuInstance) : null
    readonly property var menuSpec: menuInstance ? WidgetRegistry.specFor(menuInstance.type) : null
    readonly property var menuSizes: WidgetRegistry.sizesFor(menuSpec, menuInstance?.where)
    readonly property var settingsInstance: settingsOpen ? WidgetsService.findInstance(ShellState.widgetSettingsId) : null
    readonly property var settingsSpec: settingsInstance ? WidgetRegistry.specFor(settingsInstance.type) : null

    onMenuOpenChanged: {
        if (menuOpen) {
            Qt.callLater(() => {
                if (root.menuOpen && !root.isDesktopMenu && !root.menuInstance) ShellState.closeWidgetMenu();
            });
        }
    }

    PanelWindow {
        id: menuWindow

        visible: root.menuOpen && (root.isDesktopMenu || Boolean(root.menuInstance)) && Quickshell.screens.length > 0
        color: Theme.colorTransparent
        WlrLayershell.namespace: "pixel-widgets-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        screen: {
            const screens = Quickshell.screens || [];
            if (screens.length === 0) return null;
            const target = ShellState.widgetMenuScreen || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === target) return screens[i];
            }
            return screens[0];
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: ShellState.closeWidgetMenu()
        }

        FocusScope {
            anchors.fill: parent
            focus: menuWindow.visible
            Keys.onEscapePressed: event => {
                event.accepted = true;
                ShellState.closeWidgetMenu();
            }
        }

        Rectangle {
            id: menuCard
            readonly property int safeMargin: Theme.barOuterMargin
            x: Math.max(safeMargin, Math.min(parent.width - width - safeMargin, Math.round(ShellState.widgetMenuX)))
            y: Math.max(Theme.qsTopMargin, Math.min(parent.height - height - Theme.assistantBottomMargin, Math.round(ShellState.widgetMenuY)))
            width: Theme.widgetContextMenuWidth
            height: menuCol.implicitHeight + Theme.spaceMd * 2
            radius: Theme.dockMenuRadius
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            clip: true

            scale: root.menuOpen ? 1.0 : Theme.panelEnterScale
            Behavior on scale {
                PanelMotion { opening: root.menuOpen }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
            }

            ColumnLayout {
                id: menuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spaceMd
                spacing: Theme.spaceSm

                // Title header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Icon {
                        name: root.isDesktopMenu ? "desktop_windows" : (root.menuSpec ? root.menuSpec.icon : "widgets")
                        size: Theme.iconSm
                        iconColor: Theme.primary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.isDesktopMenu ? "Desktop" : (root.menuInstance?.type === "desktopentry" ? root.menuInstance.config.name : (root.menuSpec ? root.menuSpec.name : ""))
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Text {
                        text: (!root.isDesktopMenu && root.menuInstance && root.menuInstance.size)
                              ? (root.menuInstance.size[0] + "×" + root.menuInstance.size[1])
                              : ""
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.borderOutline
                    color: Theme.glassDivider
                }

                MenuRow {
                    visible: root.isDesktopMenu
                    icon: "widgets"
                    label: "Add widget"
                    onClicked: {
                        const sc = ShellState.widgetMenuScreen;
                        ShellState.closeWidgetMenu();
                        ShellState.toggleWidgetGallery(sc);
                    }
                }
                MenuRow {
                    visible: root.isDesktopMenu
                    icon: "wallpaper"
                    label: "Change wallpaper"
                    onClicked: {
                        const sc = ShellState.widgetMenuScreen;
                        ShellState.closeWidgetMenu();
                        ShellState.toggleWallpaper(sc);
                    }
                }
                MenuRow {
                    visible: root.isDesktopMenu
                    icon: "open_with"
                    label: "Edit desktop layout"
                    onClicked: {
                        const sc = ShellState.widgetMenuScreen;
                        ShellState.closeWidgetMenu();
                        ShellState.setDesktopEdit(true, sc);
                    }
                }

                MenuRow {
                    visible: !root.isDesktopMenu && root.menuInstance?.type === "desktopentry"
                    icon: "open_in_new"
                    label: "Open"
                    onClicked: { DesktopItemsService.open(root.menuInstance.config.path); ShellState.closeWidgetMenu(); }
                }
                MenuRow {
                    visible: !root.isDesktopMenu && root.menuInstance?.type === "desktopentry"
                    icon: "edit"
                    label: "Rename"
                    onClicked: {
                        const inst = root.menuInstance;
                        if (!inst || !inst.config || !inst.config.path) return;
                        root.renameInitial = inst.config.name || "";
                        root.renamePath = inst.config.path;
                        renameInput.text = root.renameInitial;
                        ShellState.closeWidgetMenu();
                    }
                }
                MenuRow {
                    visible: root.isDesktopMenu || root.menuInstance?.type === "desktopentry"
                    icon: "create_new_folder"
                    label: "Pin a folder to desktop"
                    onClicked: { ShellState.closeWidgetMenu(); DesktopItemsService.pinFolder(); }
                }
                MenuRow {
                    visible: root.isDesktopMenu || root.menuInstance?.type === "desktopentry"
                    icon: "folder_open"
                    label: "Open Desktop folder"
                    onClicked: { DesktopItemsService.openDesktop(); ShellState.closeWidgetMenu(); }
                }
                MenuRow {
                    visible: root.isDesktopMenu || root.menuInstance?.type === "desktopentry"
                    icon: "visibility"
                    label: "Show hidden desktop items"
                    onClicked: { DesktopItemsService.run("restore", ""); ShellState.closeWidgetMenu(); }
                }

                // Move action
                MenuRow {
                    visible: {
                        if (!root.menuInstance) return false;
                        return root.menuInstance.where === "desktop"
                            ? ConfigService.widgetsTabEnabled && WidgetRegistry.sizesFor(root.menuSpec, "tab").length > 0
                            : ConfigService.widgetsDesktopEnabled;
                    }
                    icon: (root.menuInstance && root.menuInstance.where === "desktop") ? "view_agenda" : "desktop_windows"
                    label: (root.menuInstance && root.menuInstance.where === "desktop") ? "Move to widgets tab" : "Move to desktop"
                    onClicked: {
                        const inst = root.menuInstance;
                        if (!inst) return;
                        const dest = inst.where === "desktop" ? "tab" : "desktop";
                        WidgetsService.moveInstance(inst.id, dest, ShellState.widgetMenuScreen);
                        ShellState.closeWidgetMenu();
                    }
                }

                // Resize chips
                Text {
                    visible: root.menuSizes.length > 1
                    text: "Size"
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Theme.weightMedium
                }

                Flow {
                    visible: root.menuSizes.length > 1
                    Layout.fillWidth: true
                    spacing: Theme.spaceXs

                    Repeater {
                        model: root.menuSizes

                        delegate: Chip {
                            required property var modelData
                            label: WidgetRegistry.sizeName(modelData) + " · " + modelData[0] + "×" + modelData[1]
                            selected: Boolean(root.menuInstance && root.menuInstance.size && root.menuInstance.size[0] === modelData[0] && root.menuInstance.size[1] === modelData[1])
                            enabled: Boolean(root.menuInstance) && (selected || WidgetsService.canResizeInstance(root.menuInstance.id, modelData))
                            onClicked: {
                                if (!root.menuInstance) return;
                                if (selected || WidgetsService.resizeInstance(root.menuInstance.id, modelData))
                                    ShellState.closeWidgetMenu();
                            }
                        }
                    }
                }

                // Style chips
                Text {
                    visible: !root.isDesktopMenu && root.menuInstance?.type !== "desktopentry"
                    text: "Style"
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Theme.weightMedium
                }

                GridLayout {
                    columns: 2
                    visible: !root.isDesktopMenu && root.menuInstance?.type !== "desktopentry"
                    Layout.fillWidth: true
                    columnSpacing: Theme.spaceXs
                    rowSpacing: Theme.spaceXs

                    Repeater {
                        model: [
                            { id: "neutral", label: "Neutral" },
                            { id: "primary", label: "Primary" },
                            { id: "secondary", label: "Secondary" },
                            { id: "tertiary", label: "Tertiary" }
                        ]

                        delegate: Chip {
                            required property var modelData
                            Layout.fillWidth: true
                            label: modelData.label
                            selected: Boolean(root.menuInstance && root.menuInstance.tone === modelData.id)
                            enabled: Boolean(root.menuInstance)
                            onClicked: {
                                if (!root.menuInstance) return;
                                WidgetsService.setTone(root.menuInstance.id, modelData.id);
                                ShellState.closeWidgetMenu();
                            }
                        }
                    }
                }

                MenuRow {
                    visible: Boolean(root.menuSpec && root.menuSpec.supportsBackgroundToggle)
                    icon: root.menuInstance && root.menuInstance.config && root.menuInstance.config.background === false
                        ? "check_box_outline_blank" : "check_box"
                    iconFilled: true
                    label: root.menuInstance && root.menuInstance.config && root.menuInstance.config.background === false
                        ? "Show background" : "Hide background"
                    onClicked: {
                        if (!root.menuInstance) return;
                        const current = !root.menuInstance.config || root.menuInstance.config.background !== false;
                        WidgetsService.setConfig(root.menuInstance.id, "background", !current);
                        ShellState.closeWidgetMenu();
                    }
                }

                // Show in pill toggle
                MenuRow {
                    visible: Boolean(root.menuSpec && root.menuSpec.hasPillSummary)
                    icon: (root.menuInstance && WidgetsService.hasPillPage(root.menuInstance.id)) ? "check_box" : "check_box_outline_blank"
                    iconFilled: Boolean(root.menuInstance && WidgetsService.hasPillPage(root.menuInstance.id))
                    label: "Show in pill"
                    onClicked: {
                        if (!root.menuInstance) return;
                        WidgetsService.togglePillPage(root.menuInstance.id);
                        ShellState.closeWidgetMenu();
                    }
                }

                // Desktop edit shortcut when clicked from desktop
                MenuRow {
                    visible: Boolean(root.menuInstance && root.menuInstance.where === "desktop")
                    icon: "open_with"
                    label: "Edit desktop layout"
                    onClicked: {
                        const inst = root.menuInstance;
                        if (!inst) return;
                        ShellState.closeWidgetMenu();
                        ShellState.setDesktopEdit(true, ShellState.widgetMenuScreen || inst.monitor, inst.id);
                    }
                }

                // Settings action (schema modal; full dynamic controls completed in Phase 7)
                MenuRow {
                    visible: !root.isDesktopMenu && root.menuInstance?.type !== "desktopentry"
                    icon: "tune"
                    label: "Settings"
                    onClicked: {
                        if (!root.menuInstance) return;
                        ShellState.openWidgetSettings(root.menuInstance.id);
                    }
                }

                Rectangle {
                    visible: !root.isDesktopMenu
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.borderOutline
                    color: Theme.glassDivider
                }

                MenuRow {
                    visible: !root.isDesktopMenu
                    icon: root.menuInstance?.type === "desktopentry" ? "visibility_off" : "delete"
                    label: root.menuInstance?.type === "desktopentry" ? "Hide from desktop" : "Remove"
                    destructive: root.menuInstance?.type !== "desktopentry"
                    onClicked: {
                        if (!root.menuInstance) return;
                        WidgetsService.removeInstance(root.menuInstance.id);
                        ShellState.closeWidgetMenu();
                    }
                }
                MenuRow {
                    visible: !root.isDesktopMenu && root.menuInstance?.type === "desktopentry"
                    icon: "delete"
                    label: "Move to Trash"
                    destructive: true
                    onClicked: {
                        const inst = root.menuInstance;
                        if (!inst || !inst.config || !inst.config.path) return;
                        DesktopItemsService.trash(inst.config.path);
                        WidgetsService.removeInstance(inst.id);
                        ShellState.closeWidgetMenu();
                    }
                }
            }
        }
    }

    // Per-instance Settings dialog (Phase 2 stub showing schema info; Phase 7 replaces with live configSchema controls)
    PanelWindow {
        id: settingsWindow

        visible: root.settingsOpen && Boolean(root.settingsInstance) && Quickshell.screens.length > 0
        color: Theme.colorTransparent
        WlrLayershell.namespace: "pixel-widgets-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeWidgetSettings()
        }

        FocusScope {
            anchors.fill: parent
            focus: settingsWindow.visible
            Keys.onEscapePressed: event => {
                event.accepted = true;
                ShellState.closeWidgetSettings();
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(Theme.polkitWidth, parent.width - Theme.spaceXl * 2)
            height: settingsCol.implicitHeight + Theme.spaceXl * 2
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: settingsCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spaceXl
                spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Icon {
                        name: root.settingsSpec ? root.settingsSpec.icon : "tune"
                        size: Theme.iconMd
                        iconColor: Theme.primary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (root.settingsSpec ? root.settingsSpec.name : "Widget") + " Settings"
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Pill {
                        icon: "close"
                        label: "Close"
                        fillColor: Theme.glassSurfaceContainerHighest
                        contentColor: Theme.onSurface
                        onClicked: ShellState.closeWidgetSettings()
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    active: root.settingsSpec?.id === "media"
                    visible: active
                    sourceComponent: Component { SeekbarSettings {} }
                }

                Text {
                    visible: root.settingsSpec?.id !== "media" && !root.settingsSpec?.configSchema?.length
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    text: root.settingsSpec && root.settingsSpec.id === "calendar"
                          ? "Calendar reads local .ics paths or iCal URLs from ~/.config/hyprquickshell/config.json under widgets.calendar.sources."
                          : "This widget has no custom options. Open the widget menu to change its size or tone, or move it."
                }

                Repeater {
                    model: (root.settingsSpec && root.settingsSpec.configSchema) ? root.settingsSpec.configSchema : []

                    delegate: ColumnLayout {
                        id: fieldWrap
                        required property var modelData
                        readonly property var curVal: {
                            const cfg = (root.settingsInstance && root.settingsInstance.config) ? root.settingsInstance.config : ({});
                            return cfg[modelData.key] !== undefined ? cfg[modelData.key] : modelData.default;
                        }

                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: fieldWrap.modelData.label || fieldWrap.modelData.key
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            font.weight: Theme.weightMedium
                            elide: Text.ElideRight
                        }

                        // Select options row
                        Flow {
                            visible: fieldWrap.modelData.type === "select"
                            Layout.fillWidth: true
                            spacing: Theme.spaceXs

                            Repeater {
                                model: fieldWrap.modelData.options || []

                                delegate: Chip {
                                    required property string modelData
                                    label: modelData
                                    selected: ("" + fieldWrap.curVal) === modelData
                                    onClicked: {
                                        if (root.settingsInstance) {
                                            WidgetsService.setConfig(root.settingsInstance.id, fieldWrap.modelData.key, modelData);
                                        }
                                    }
                                }
                            }
                        }

                        // Boolean toggle chip
                        Chip {
                            visible: fieldWrap.modelData.type === "bool"
                            label: Boolean(fieldWrap.curVal) ? "Enabled" : "Disabled"
                            selected: Boolean(fieldWrap.curVal)
                            onClicked: {
                                if (root.settingsInstance) {
                                    WidgetsService.setConfig(root.settingsInstance.id, fieldWrap.modelData.key, !Boolean(fieldWrap.curVal));
                                }
                            }
                        }

                        // String text input
                        Rectangle {
                            visible: fieldWrap.modelData.type === "string"
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.inputHeight
                            radius: Theme.radiusChip
                            color: Theme.glassSurfaceContainerHighest
                            border.width: strInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                            border.color: strInput.activeFocus ? Theme.primary : Theme.glassBorder

                            TextInput {
                                cursorDelegate: AccentCaret {}
                                id: strInput
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spaceMd
                                anchors.rightMargin: Theme.spaceMd
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.onSurface
                                selectionColor: Theme.primary
                                selectedTextColor: Theme.onPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                                clip: true
                                text: fieldWrap.curVal !== undefined ? ("" + fieldWrap.curVal) : ""
                                activeFocusOnTab: true
                                onTextEdited: {
                                    if (root.settingsInstance) {
                                        WidgetsService.setConfig(root.settingsInstance.id, fieldWrap.modelData.key, text);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Item {
        id: mRow
        property string icon: ""
        property bool iconFilled: false
        property string label: ""
        property bool destructive: false
        signal clicked()

        Layout.fillWidth: true
        implicitHeight: Theme.widgetMenuRowHeight

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusTile
            color: Theme.colorTransparent
            activeFocusOnTab: true
            Keys.onReturnPressed: mRow.clicked()
            Keys.onSpacePressed: mRow.clicked()

            StateLayer {
                radius: parent.radius
                layerColor: mRow.destructive ? Theme.error : Theme.onSurface
                hovered: rowMouse.containsMouse
                pressed: rowMouse.pressed
                focused: parent.activeFocus
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceSm

                Icon {
                    name: mRow.icon
                    filled: mRow.iconFilled
                    size: Theme.iconSm
                    iconColor: mRow.destructive ? Theme.error : Theme.onSurface
                }

                Text {
                    Layout.fillWidth: true
                    text: mRow.label
                    color: mRow.destructive ? Theme.error : Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mRow.clicked()
            }
        }
    }

    PanelWindow {
        id: renameWindow

        visible: root.renamePath !== "" && Quickshell.screens.length > 0
        color: Theme.colorTransparent
        WlrLayershell.namespace: "pixel-widgets-rename"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors { top: true; bottom: true; left: true; right: true }

        MouseArea {
            anchors.fill: parent
            onClicked: root.renamePath = ""
        }

        onVisibleChanged: {
            if (visible) Qt.callLater(() => { renameInput.forceActiveFocus(); renameInput.selectAll(); });
        }

        Rectangle {
            anchors.centerIn: parent
            width: Theme.dp(320)
            height: renameCol.implicitHeight + Theme.spaceLg * 2
            radius: Theme.radiusWindow
            color: Theme.surfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: renameCol
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                Text {
                    text: "Rename"
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.dp(40)
                    radius: Theme.dp(20)
                    color: Theme.surfaceContainer
                    border.width: Theme.borderOutline
                    border.color: renameInput.activeFocus ? Theme.primary : Theme.outlineVariant

                    TextInput {
                        cursorDelegate: AccentCaret {}
                        id: renameInput
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceMd
                        anchors.rightMargin: Theme.spaceMd
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.onSurface
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.onPrimary
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        clip: true
                        Keys.onEscapePressed: root.renamePath = ""
                        Keys.onReturnPressed: {
                            const nextName = renameInput.text.trim();
                            if (nextName && nextName !== root.renameInitial) {
                                DesktopItemsService.rename(root.renamePath, nextName);
                            }
                            root.renamePath = "";
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm
                    Item { Layout.fillWidth: true }

                    Chip {
                        label: "Cancel"
                        onClicked: root.renamePath = ""
                    }

                    Chip {
                        label: "Rename"
                        selected: true
                        onClicked: {
                            const nextName = renameInput.text.trim();
                            if (nextName && nextName !== root.renameInitial) {
                                DesktopItemsService.rename(root.renamePath, nextName);
                            }
                            root.renamePath = "";
                        }
                    }
                }
            }
        }
    }
}
