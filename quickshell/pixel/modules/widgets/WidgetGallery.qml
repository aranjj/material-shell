pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../primitives"
import "../../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ConfigService.widgetsEnabled && ShellState.activePanel === "widgetGallery"
    property bool panelShown: false
    property bool animOpen: false

    property string searchQuery: ""
    property string selectedCategory: "All"
    property string selectedSpecId: "clock"
    property var selectedSize: [2, 1]
    property string selectedTone: "neutral"
    property bool selectedBackground: true
    property bool appearanceExpanded: false
    property string addError: ""

    readonly property var filteredSpecs: {
        const specs = WidgetRegistry.specs || [];
        const q = searchQuery.trim().toLowerCase();
        const cat = selectedCategory;
        const out = [];
        for (let i = 0; i < specs.length; i++) {
            const sp = specs[i];
            if (!sp || sp.internal) continue;
            if (cat !== "All" && sp.category !== cat) continue;
            if (q !== "") {
                const hay = ((sp.name || "") + " " + (sp.description || "") + " " + (sp.category || "") + " " + (sp.id || "")).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            out.push(sp);
        }
        return out;
    }

    readonly property var activeSpec: {
        const found = WidgetRegistry.specFor(selectedSpecId);
        if (found) return found;
        return (filteredSpecs.length > 0) ? filteredSpecs[0] : ((WidgetRegistry.specs && WidgetRegistry.specs.length > 0) ? WidgetRegistry.specs[0] : null);
    }

    readonly property var availableSizes: {
        const sizes = [];
        if (ConfigService.widgetsTabEnabled)
            sizes.push(...WidgetRegistry.sizesFor(activeSpec, "tab"));
        if (ConfigService.widgetsDesktopEnabled) {
            for (const size of WidgetRegistry.sizesFor(activeSpec, "desktop")) {
                if (!sizes.some(existing => existing[0] === size[0] && existing[1] === size[1]))
                    sizes.push(size);
            }
        }
        return sizes;
    }

    function selectedSizeFits(surface) {
        return WidgetRegistry.sizesFor(activeSpec, surface).some(
            size => size[0] === selectedSize[0] && size[1] === selectedSize[1]);
    }

    function selectSpec(sp) {
        if (!sp) return;
        selectedSpecId = sp.id;
        selectedSize = (sp.defaultSize && sp.defaultSize.length >= 2) ? [sp.defaultSize[0], sp.defaultSize[1]] : [2, 1];
        selectedTone = "neutral";
        selectedBackground = true;
        appearanceExpanded = false;
        addError = "";
        detailScroll.contentY = 0;
    }

    function addToTab() {
        const sp = activeSpec;
        if (!sp || !ConfigService.widgetsTabEnabled) return;
        const id = WidgetsService.addInstance(sp.id, "tab", selectedSize, "", null, selectedTone, selectedBackground);
        if (!id) { addError = "Choose a supported size for this surface."; return; }
        ShellState.openLiveWidgets(root.screen ? root.screen.name : "");
    }

    function addToDesktop() {
        const sp = activeSpec;
        if (!sp || !ConfigService.widgetsDesktopEnabled) return;
        const mon = root.screen ? root.screen.name : WidgetsService.primaryMonitorName();
        const id = WidgetsService.addInstance(sp.id, "desktop", selectedSize, mon, null, selectedTone, selectedBackground);
        if (!id) { addError = "No room on the desktop. Try a smaller size."; return; }
        ShellState.setDesktopEdit(true, mon, id);
    }

    onFilteredSpecsChanged: {
        if (filteredSpecs.length === 0) return;
        let stillVisible = false;
        for (let i = 0; i < filteredSpecs.length; i++) {
            if (filteredSpecs[i].id === selectedSpecId) {
                stillVisible = true;
                break;
            }
        }
        if (!stillVisible) {
            selectSpec(filteredSpecs[0]);
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            searchQuery = "";
            selectedCategory = "All";
            if ((!WidgetRegistry.specFor(selectedSpecId) || activeSpec.desktopOnly) && WidgetRegistry.specs.length > 0) {
                selectSpec(WidgetRegistry.specFor("clock") || WidgetRegistry.specs[0]);
            } else if (activeSpec) {
                selectSpec(activeSpec);
            }
            panelShown = true;
            animOpen = true;
            focusTimer.restart();
        } else {
            animOpen = false;
            exitTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: Theme.durationState
        repeat: false
        onTriggered: {
            if (root.isOpen) searchInput.forceActiveFocus();
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
        }
    }

    screen: {
        const screens = Quickshell.screens || [];
        if (screens.length === 0) return null;
        const target = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name === target) return screens[i];
        }
        return screens[0];
    }

    visible: ConfigService.widgetsEnabled && panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-widgets-gallery"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    Item {
        id: scaleBox
        anchors.centerIn: parent
        width: Math.min(Theme.widgetGalleryWidth, parent.width - Theme.spaceXl * 2)
        height: Math.min(Theme.widgetGalleryHeight, parent.height - Theme.spaceXl * 2)
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            PanelMotion { opening: root.animOpen }
        }

        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainerHigh
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            clip: true
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                PanelMotion { opening: root.animOpen }
            }

            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                anchors.fill: parent
                focus: root.isOpen
                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    ShellState.closePanel();
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spaceLg
                    spacing: Theme.spaceMd

                    // Top bar: Search input + Close button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        Rectangle {
                            id: searchBox
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.inputHeight
                            radius: Theme.inputHeight / 2
                            color: Theme.glassSurfaceContainerHighest
                            border.width: searchInput.activeFocus ? Theme.focusRingWidth : Theme.borderOutline
                            border.color: searchInput.activeFocus ? Theme.primary : Theme.glassBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spaceLg
                                anchors.rightMargin: Theme.spaceMd
                                spacing: Theme.spaceSm

                                Icon {
                                    name: "search"
                                    size: Theme.iconMd
                                    iconColor: Theme.primary
                                }

                                TextInput {
                                    cursorDelegate: AccentCaret {}
                                    id: searchInput
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    color: Theme.onSurface
                                    selectionColor: Theme.primary
                                    selectedTextColor: Theme.onPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontBody
                                    clip: true
                                    text: root.searchQuery
                                    activeFocusOnTab: true
                                    onTextEdited: root.searchQuery = text

                                    Text {
                                        visible: searchInput.text === ""
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Search widgets by name or description..."
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        elide: Text.ElideRight
                                    }

                                    Keys.onEscapePressed: event => {
                                        event.accepted = true;
                                        if (root.searchQuery !== "") {
                                            root.searchQuery = "";
                                            searchInput.text = "";
                                        } else {
                                            ShellState.closePanel();
                                        }
                                    }

                                    Keys.onReturnPressed: event => {
                                        event.accepted = true;
                                        if (ConfigService.widgetsTabEnabled) root.addToTab();
                                        else if (ConfigService.widgetsDesktopEnabled) root.addToDesktop();
                                    }
                                }

                                Rectangle {
                                    visible: root.searchQuery !== ""
                                    Layout.preferredWidth: Theme.smallBtnSize
                                    Layout.preferredHeight: Theme.smallBtnSize
                                    radius: Theme.smallBtnSize / 2
                                    color: Theme.colorTransparent

                                    StateLayer {
                                        radius: parent.radius
                                        layerColor: Theme.onSurface
                                        hovered: clrMouse.containsMouse
                                        pressed: clrMouse.pressed
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: Theme.iconSm
                                        iconColor: Theme.onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: clrMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.searchQuery = "";
                                            searchInput.text = "";
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: Theme.inputHeight
                            Layout.preferredHeight: Theme.inputHeight
                            radius: Theme.inputHeight / 2
                            color: Theme.glassSurfaceContainerHighest
                            activeFocusOnTab: true

                            Keys.onReturnPressed: ShellState.closePanel()
                            Keys.onSpacePressed: ShellState.closePanel()

                            StateLayer {
                                radius: parent.radius
                                layerColor: Theme.onSurface
                                hovered: closeGalleryMouse.containsMouse
                                pressed: closeGalleryMouse.pressed
                                focused: parent.activeFocus
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Theme.iconMd
                                iconColor: Theme.onSurface
                            }

                            MouseArea {
                                id: closeGalleryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.closePanel()
                            }
                        }
                    }

                    // Category chips
                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.chipHeight
                        contentWidth: catRow.implicitWidth
                        contentHeight: Theme.chipHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        RowLayout {
                            id: catRow
                            height: parent.height
                            spacing: Theme.spaceSm

                            Repeater {
                                model: WidgetRegistry.categories

                                delegate: Chip {
                                    required property string modelData
                                    label: modelData
                                    selected: root.selectedCategory === modelData
                                    onClicked: root.selectedCategory = modelData
                                }
                            }
                        }
                    }

                    // Main split: left catalog grid + right detail pane
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.spaceLg

                        // Left catalog grid
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                visible: root.filteredSpecs.length === 0
                                anchors.centerIn: parent
                                text: "No matching widgets"
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                            }

                            GridView {
                                id: catalogGrid
                                visible: root.filteredSpecs.length > 0
                                anchors.fill: parent
                                anchors.rightMargin: catalogScrollBar.visible ? Theme.dp(18) : 0
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                cellWidth: Math.floor(width / 2)
                                cellHeight: Theme.widgetGalleryCardHeight
                                model: root.filteredSpecs

                                delegate: Item {
                                    id: cardWrap
                                    required property var modelData
                                    readonly property bool isSelected: Boolean(root.activeSpec && root.activeSpec.id === modelData.id)

                                    width: catalogGrid.cellWidth
                                    height: catalogGrid.cellHeight

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.rightMargin: Theme.spaceSm
                                        anchors.bottomMargin: Theme.spaceSm
                                        radius: Theme.radiusCard
                                        color: cardWrap.isSelected ? Theme.primaryContainer : Theme.glassSurfaceContainer
                                        border.width: cardWrap.isSelected ? Theme.focusRingWidth : Theme.borderOutline
                                        border.color: cardWrap.isSelected ? Theme.primary : Theme.glassBorder
                                        clip: true
                                        activeFocusOnTab: true

                                        Keys.onReturnPressed: root.selectSpec(cardWrap.modelData)
                                        Keys.onSpacePressed: root.selectSpec(cardWrap.modelData)

                                        StateLayer {
                                            radius: parent.radius
                                            layerColor: cardWrap.isSelected ? Theme.onPrimaryContainer : Theme.onSurface
                                            hovered: cardMouse.containsMouse
                                            pressed: cardMouse.pressed
                                            focused: parent.activeFocus
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            // Scaled live preview at defaultSize
                                            Item {
                                                id: gridPreviewBox
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Theme.widgetGalleryPreviewHeight
                                                clip: true

                                                readonly property int defW: (cardWrap.modelData.defaultSize && cardWrap.modelData.defaultSize[0]) ? cardWrap.modelData.defaultSize[0] : 2
                                                readonly property int defH: (cardWrap.modelData.defaultSize && cardWrap.modelData.defaultSize[1]) ? cardWrap.modelData.defaultSize[1] : 1
                                                readonly property real natW: defW * Theme.widgetCellWidth + Math.max(0, defW - 1) * Theme.widgetCellGap
                                                readonly property real natH: defH * Theme.widgetCellHeight + Math.max(0, defH - 1) * Theme.widgetCellGap
                                                readonly property real fitScale: Math.min(width / natW, height / natH, Theme.widgetPreviewMaxScale)

                                                Loader {
                                                    id: cardPreviewLoader
                                                    active: root.panelShown
                                                    source: cardWrap.modelData.componentUrl
                                                    width: gridPreviewBox.natW
                                                    height: gridPreviewBox.natH
                                                    x: Math.round((gridPreviewBox.width - width * gridPreviewBox.fitScale) / 2)
                                                    y: Math.round((gridPreviewBox.height - height * gridPreviewBox.fitScale) / 2)
                                                    enabled: false
                                                    transformOrigin: Item.TopLeft
                                                    scale: gridPreviewBox.fitScale

                                                    Binding { target: cardPreviewLoader.item; property: "instanceId"; value: "preview_" + cardWrap.modelData.id; when: Boolean(cardPreviewLoader.item) }
                                                    Binding { target: cardPreviewLoader.item; property: "size"; value: cardWrap.modelData.defaultSize; when: Boolean(cardPreviewLoader.item) }
                                                    Binding { target: cardPreviewLoader.item; property: "tone"; value: "neutral"; when: Boolean(cardPreviewLoader.item) }
                                                    Binding { target: cardPreviewLoader.item; property: "activeVisible"; value: root.panelShown; when: Boolean(cardPreviewLoader.item) }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Icon {
                                                    name: cardWrap.modelData.icon
                                                    size: Theme.iconSm
                                                    iconColor: cardWrap.isSelected ? Theme.onPrimaryContainer : Theme.primary
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: cardWrap.modelData.name
                                                    color: cardWrap.isSelected ? Theme.onPrimaryContainer : Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontLabel
                                                    font.weight: Theme.weightMedium
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: cardMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.selectSpec(cardWrap.modelData)
                                        }
                                    }
                                }
                            }

                            TouchScrollBar {
                                id: catalogScrollBar
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                target: catalogGrid
                            }
                        }

                        // Right detail pane
                        Rectangle {
                            Layout.preferredWidth: Theme.widgetGalleryDetailWidth
                            Layout.fillHeight: true
                            radius: Theme.radiusCard
                            color: Theme.glassSurfaceContainer
                            border.width: Theme.borderOutline
                            border.color: Theme.glassBorder
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spaceLg
                                spacing: Theme.spaceSm

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.minimumHeight: 0

                                    Flickable {
                                        id: detailScroll
                                        anchors.fill: parent
                                        anchors.rightMargin: detailScrollBar.visible ? Theme.dp(18) : 0
                                        clip: true
                                        contentWidth: width
                                        contentHeight: detailOptions.implicitHeight
                                        boundsBehavior: Flickable.StopAtBounds
                                        flickableDirection: Flickable.VerticalFlick

                                    ColumnLayout {
                                        id: detailOptions
                                        width: detailScroll.width
                                        spacing: Theme.spaceSm
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceSm

                                            Rectangle {
                                                Layout.preferredWidth: Theme.smallBtnSize
                                                Layout.preferredHeight: Theme.smallBtnSize
                                                radius: Theme.radiusArt
                                                color: Theme.primaryContainer

                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: root.activeSpec ? root.activeSpec.icon : "widgets"
                                                    filled: true
                                                    size: Theme.iconSm
                                                    iconColor: Theme.onPrimaryContainer
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.activeSpec ? root.activeSpec.name : ""
                                                    color: Theme.onSurface
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontBody
                                                    font.weight: Theme.weightMedium
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.activeSpec ? root.activeSpec.category : ""
                                                    color: Theme.onSurfaceVariant
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: Theme.fontCaption
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        // Live preview at selected size
                                        Rectangle {
                                            id: detailPreviewFrame
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Theme.widgetGalleryDetailPreviewHeight
                                            radius: Theme.radiusArt
                                            color: Theme.glassSurfaceContainerHighest
                                            clip: true

                                            readonly property int selW: (root.selectedSize && root.selectedSize[0]) ? root.selectedSize[0] : 2
                                            readonly property int selH: (root.selectedSize && root.selectedSize[1]) ? root.selectedSize[1] : 1
                                            readonly property real natW: selW * Theme.widgetCellWidth + Math.max(0, selW - 1) * Theme.widgetCellGap
                                            readonly property real natH: selH * Theme.widgetCellHeight + Math.max(0, selH - 1) * Theme.widgetCellGap
                                            readonly property real fitScale: Math.min((width - Theme.spaceMd * 2) / natW, (height - Theme.spaceMd * 2) / natH, Theme.widgetPreviewMaxScale)

                                            Loader {
                                                id: detailPreviewLoader
                                                active: root.panelShown && Boolean(root.activeSpec)
                                                source: root.activeSpec ? root.activeSpec.componentUrl : ""
                                                width: detailPreviewFrame.natW
                                                height: detailPreviewFrame.natH
                                                x: Math.round((detailPreviewFrame.width - width * detailPreviewFrame.fitScale) / 2)
                                                y: Math.round((detailPreviewFrame.height - height * detailPreviewFrame.fitScale) / 2)
                                                enabled: false
                                                transformOrigin: Item.TopLeft
                                                scale: detailPreviewFrame.fitScale

                                                Binding { target: detailPreviewLoader.item; property: "instanceId"; value: "detail_" + (root.activeSpec ? root.activeSpec.id : ""); when: Boolean(detailPreviewLoader.item) }
                                                Binding { target: detailPreviewLoader.item; property: "size"; value: root.selectedSize; when: Boolean(detailPreviewLoader.item) }
                                                Binding { target: detailPreviewLoader.item; property: "tone"; value: root.selectedTone; when: Boolean(detailPreviewLoader.item) }
                                                Binding { target: detailPreviewLoader.item; property: "config"; value: ({ background: root.selectedBackground }); when: Boolean(detailPreviewLoader.item) }
                                                Binding { target: detailPreviewLoader.item; property: "activeVisible"; value: root.panelShown; when: Boolean(detailPreviewLoader.item) }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 3
                                            elide: Text.ElideRight
                                            text: root.activeSpec ? root.activeSpec.description : ""
                                            color: Theme.onSurfaceVariant
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontCaption
                                        }

                                        Text {
                                            text: "Size"
                                            color: Theme.onSurface
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontLabel
                                            font.weight: Theme.weightMedium
                                        }

                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceXs

                                            Repeater {
                                                model: root.availableSizes

                                                delegate: Chip {
                                                    required property var modelData
                                                    label: WidgetRegistry.sizeName(modelData) + " · " + modelData[0] + "×" + modelData[1]
                                                    selected: root.selectedSize[0] === modelData[0] && root.selectedSize[1] === modelData[1]
                                                    onClicked: root.selectedSize = [modelData[0], modelData[1]]
                                                }
                                            }
                                        }

                                        Pill {
                                            Layout.fillWidth: true
                                            label: "Appearance"
                                            icon: root.appearanceExpanded ? "expand_less" : "expand_more"
                                            fillColor: Theme.glassSurfaceContainerHighest
                                            contentColor: Theme.onSurface
                                            onClicked: root.appearanceExpanded = !root.appearanceExpanded
                                        }

                                        ColumnLayout {
                                            visible: root.appearanceExpanded
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceSm
                                            Text {
                                                text: "Style"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                            }

                                            GridLayout {
                                                columns: 2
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
                                                        selected: root.selectedTone === modelData.id
                                                        onClicked: root.selectedTone = modelData.id
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: Boolean(root.activeSpec && root.activeSpec.supportsBackgroundToggle)
                                                text: "Background"
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                            }

                                            RowLayout {
                                                visible: Boolean(root.activeSpec && root.activeSpec.supportsBackgroundToggle)
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceXs

                                                Chip {
                                                    Layout.fillWidth: true
                                                    label: "On"
                                                    selected: root.selectedBackground
                                                    onClicked: root.selectedBackground = true
                                                }

                                                Chip {
                                                    Layout.fillWidth: true
                                                    label: "Off"
                                                    selected: !root.selectedBackground
                                                    onClicked: root.selectedBackground = false
                                                }
                                            }

                                        }

                                    }
                                    }

                                    TouchScrollBar {
                                        id: detailScrollBar
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.right: parent.right
                                        target: detailScroll
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Theme.borderOutline
                                    color: Theme.glassBorder
                                }
                                Text {
                                    visible: root.addError !== ""
                                    Layout.fillWidth: true
                                    text: root.addError
                                    wrapMode: Text.WordWrap
                                    color: Theme.error
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                }


                                Pill {
                                    Layout.fillWidth: true
                                    icon: "view_agenda"
                                    label: "Add to widgets tab"
                                    enabled: ConfigService.widgetsTabEnabled && root.selectedSizeFits("tab")
                                    fillColor: Theme.primary
                                    contentColor: Theme.onPrimary
                                    stateLayerColor: Theme.onPrimary
                                    onClicked: root.addToTab()
                                }

                                Pill {
                                    Layout.fillWidth: true
                                    icon: "desktop_windows"
                                    label: "Add to desktop"
                                    enabled: ConfigService.widgetsDesktopEnabled && root.selectedSizeFits("desktop")
                                    fillColor: Theme.secondaryContainer
                                    contentColor: Theme.onSecondaryContainer
                                    stateLayerColor: Theme.onSecondaryContainer
                                    onClicked: root.addToDesktop()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
