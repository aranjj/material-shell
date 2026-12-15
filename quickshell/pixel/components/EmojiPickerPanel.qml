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

    readonly property bool isOpen: ShellState.activePanel === "emojis"
    property bool panelShown: false
    property bool animOpen: false
    property string filterText: ""
    property string activeCategory: "Recent"
    property int selectedIndex: 0
    property var allEmojis: []
    property var recentEmojis: []
    property var clearedRecents: []
    readonly property bool recentView: activeCategory === "Recent" && !filterText.trim()
    onRecentViewChanged: if (!recentView) clearedRecents = []
    property string targetAddress: ""
    property string pendingEmoji: ""
    readonly property string categoryLabel: categoryList.find(c => c.id === activeCategory)?.label || "All"

    readonly property string dataDir: (Quickshell.env("HOME") || "/home/aran") + "/.config/quickshell/data"
    readonly property var categoryList: [
        { id: "All", label: "All", icon: "apps" },
        { id: "Recent", label: "Recent", icon: "schedule" },
        { id: "Smileys & Emotion", label: "Smileys", icon: "mood" },
        { id: "People & Body", label: "People", icon: "waving_hand" },
        { id: "Animals & Nature", label: "Animals", icon: "pets" },
        { id: "Food & Drink", label: "Food", icon: "restaurant" },
        { id: "Travel & Places", label: "Travel", icon: "flight" },
        { id: "Activities", label: "Activity", icon: "sports_soccer" },
        { id: "Objects", label: "Objects", icon: "lightbulb" },
        { id: "Symbols", label: "Symbols", icon: "favorite" },
        { id: "Flags", label: "Flags", icon: "flag" }
    ]

    function parseEmojis(raw) {
        if (!raw) return [];
        try {
            const p = JSON.parse(raw);
            return Array.isArray(p) ? p : [];
        } catch (e) {
            return [];
        }
    }

    function filterEmojiList(emojis, filterStr, limit) {
        if (!emojis || emojis.length === 0) return [];
        const max = limit || emojis.length;
        let q = (filterStr || "").trim().toLowerCase();
        if (!q) return emojis.slice(0, max);
        if (q.length > 1 && q.startsWith(":")) q = q.slice(1);
        if (q.length > 1 && q.endsWith(":")) q = q.slice(0, -1);

        const exact = [], prefix = [], word = [], contain = [];
        for (let i = 0; i < emojis.length; i++) {
            const item = emojis[i];
            const name = (item.n || "").toLowerCase();
            const sub = (item.s || "").toLowerCase();
            const grp = (item.g || "").toLowerCase();
            if (item.e === q || name === q) exact.push(item);
            else if (name.startsWith(q)) prefix.push(item);
            else if (name.includes(" " + q) || sub.includes(q) || grp.includes(q)) word.push(item);
            else if (name.includes(q)) contain.push(item);
        }
        return exact.concat(prefix, word, contain).slice(0, max);
    }

    readonly property var filteredEmojis: {
        const q = filterText.trim();
        let baseList = allEmojis;
        if (activeCategory === "Recent") {
            baseList = recentEmojis;
        } else if (activeCategory !== "All") {
            baseList = allEmojis.filter(item => item.g === activeCategory);
        }
        return filterEmojiList(q ? allEmojis : baseList, q);
    }

    readonly property var currentEmoji: (filteredEmojis.length > 0 && selectedIndex >= 0 && selectedIndex < filteredEmojis.length)
        ? filteredEmojis[selectedIndex]
        : null

    IpcHandler {
        target: "emojis"
        function toggle(): void { ShellState.toggleEmojis(); }
        function open(): void { ShellState.openEmojis(); }
        function close(): void { ShellState.closePanel(); }
        function query(text: string): void {
            ShellState.openEmojis();
            root.filterText = text || "";
        }
    }

    function pickEmoji(item) {
        if (!item || !item.e) return;
        if (!isOpen) return;
        pendingEmoji = item.e;
        const next = [item].concat((recentEmojis || []).filter(r => r.e !== item.e)).slice(0, 36);
        recentEmojis = next;
        recentsFile.setText(JSON.stringify(next));
        ShellState.closePanel();

    }

    onFilteredEmojisChanged: {
        selectedIndex = 0;
        Qt.callLater(() => emojiGrid.positionViewAtBeginning());
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            pendingEmoji = "";
            targetAddress = "";
            activeCategory = "Recent";
            filterText = "";
            selectedIndex = 0;
            capture.running = true;
        } else {
            clearedRecents = [];
            animOpen = false;
            exitTimer.restart();
        }
    }

    Process {
        id: capture
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.isOpen) return;
                try { root.targetAddress = JSON.parse(text).address || ""; }
                catch (_) { root.targetAddress = ""; }
                root.panelShown = true;
                root.animOpen = true;
                Qt.callLater(() => searchInput.forceActiveFocus());
            }
        }
    }

    FileView {
        id: emojiDataFile
        path: root.dataDir + "/emojis.json"
        preload: true
        printErrors: false
        onLoaded: {
            root.allEmojis = root.parseEmojis(text());
            console.log("QS_DEBUG [Emojis]", "loaded count=" + root.allEmojis.length);
        }
    }

    FileView {
        id: recentsFile
        path: root.dataDir + "/recent_emojis.json"
        preload: true
        printErrors: false
        onLoaded: {
            root.recentEmojis = root.parseEmojis(text());
        }
    }

    Timer {
        id: exitTimer
        interval: Theme.durationPanelExit
        repeat: false
        onTriggered: {
            if (root.isOpen) return;
            root.panelShown = false;
            if (root.pendingEmoji) {
                const emoji = root.pendingEmoji;
                const target = root.targetAddress;
                root.pendingEmoji = "";
                Qt.callLater(() => Quickshell.execDetached(["bash", root.dataDir + "/../scripts/emoji-insert.sh", emoji, target]));
            }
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
    WlrLayershell.namespace: "pixel-emojis"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen && animOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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
        width: Math.min(Theme.emojiPickerWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.spaceXl * 2))
        height: Math.min(Theme.emojiPickerHeight, Math.max(Theme.qsPanelWidth, parent.height - Theme.spaceXl * 2))
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            PanelMotion { opening: root.animOpen }
        }

        // Inner panel card (1 NumberAnimation: opacity)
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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                // Search Pill
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.dp(46)
                    radius: height / 2
                    color: Theme.glassSurfaceContainerHigh
                    border.width: Theme.borderOutline
                    border.color: Theme.glassBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceMd
                        anchors.rightMargin: Theme.spaceMd
                        spacing: Theme.spaceSm

                        Icon {
                            name: "search"
                            filled: true
                            size: Theme.iconMd
                            iconColor: Theme.primary
                        }

                        TextInput {
                            cursorDelegate: AccentCaret {}
                            selectionColor: Theme.primary
                            selectedTextColor: Theme.onPrimary
                            id: searchInput
                            clip: true
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.onSurface
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontBody
                            text: root.filterText
                            onTextChanged: {
                                root.filterText = text;
                                root.selectedIndex = 0;
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                visible: !searchInput.text
                                text: "Search all emojis"
                                color: Theme.onSurfaceVariant
                                font: searchInput.font
                                elide: Text.ElideRight
                            }

                            Keys.onEnterPressed: root.pickEmoji(root.currentEmoji)
                            Keys.onEscapePressed: event => {
                                event.accepted = true;
                                ShellState.closePanel();
                            }
                            Keys.onLeftPressed: event => {
                                if (searchInput.text.length > 0 && searchInput.cursorPosition > 0) return;
                                if (root.filteredEmojis.length === 0) return;
                                event.accepted = true;
                                root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                                emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                            Keys.onRightPressed: event => {
                                if (searchInput.text.length > 0 && searchInput.cursorPosition < searchInput.text.length) return;
                                if (root.filteredEmojis.length === 0) return;
                                event.accepted = true;
                                root.selectedIndex = Math.min(root.filteredEmojis.length - 1, root.selectedIndex + 1);
                                emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                            Keys.onDownPressed: event => {
                                if (root.filteredEmojis.length === 0) return;
                                event.accepted = true;
                                const cols = emojiGrid.columns;
                                root.selectedIndex = Math.min(root.filteredEmojis.length - 1, root.selectedIndex + cols);
                                emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                            Keys.onUpPressed: event => {
                                if (root.filteredEmojis.length === 0) return;
                                event.accepted = true;
                                const cols = emojiGrid.columns;
                                root.selectedIndex = Math.max(0, root.selectedIndex - cols);
                                emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                            Keys.onReturnPressed: event => {
                                event.accepted = true;
                                if (root.currentEmoji) root.pickEmoji(root.currentEmoji);
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.dp(2)
                    Repeater {
                        model: root.categoryList
                        Rectangle {
                            id: category
                            required property var modelData
                            readonly property bool selected: !root.filterText.trim() && root.activeCategory === modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: Theme.dp(36)
                            radius: height / 2
                            color: selected ? Theme.primaryContainer : categoryMouse.containsMouse ? Theme.islandInset : "transparent"
                            Accessible.name: modelData.label
                            Accessible.role: Accessible.Button
                            Behavior on color { ColorAnimation { duration: Theme.durationState } }
                            Icon {
                                anchors.centerIn: parent
                                name: category.modelData.icon
                                filled: category.selected
                                size: Theme.dp(20)
                                iconColor: category.selected ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                            }
                            MouseArea {
                                id: categoryMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onClicked: {
                                    root.filterText = "";
                                    root.activeCategory = category.modelData.id;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spaceSm
                    Layout.rightMargin: Theme.spaceSm
                    Text {
                        Layout.fillWidth: true
                        text: root.filterText.trim() ? "Search results" : root.activeCategory === "All" ? "All emojis" : root.categoryLabel
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        font.weight: Theme.weightMedium
                    }
                    Pill {
                        visible: root.recentView && (root.recentEmojis.length > 0 || root.clearedRecents.length > 0)
                        label: root.clearedRecents.length ? "Undo" : "Clear recents"
                        icon: root.clearedRecents.length ? "undo" : "delete_sweep"
                        fillColor: Theme.surfaceContainerHigh
                        contentColor: Theme.primary
                        onClicked: {
                            const previous = root.recentEmojis;
                            root.recentEmojis = root.clearedRecents;
                            root.clearedRecents = previous;
                            recentsFile.setText(JSON.stringify(root.recentEmojis));
                            searchInput.forceActiveFocus();
                        }
                    }
                    Text {
                        text: root.filteredEmojis.length
                        color: Theme.primary
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                    }
                }

                // Emoji Grid
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radiusCard
                    color: Theme.glassSurfaceContainerHigh
                    border.width: Theme.borderOutline
                    border.color: Theme.glassBorder
                    clip: true

                    GridView {
                        id: emojiGrid
                        anchors.fill: parent
                        anchors.margins: Theme.spaceSm
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        readonly property int columns: Math.max(1, Math.floor(width / Theme.emojiCellSize))
                        cellWidth: width / columns
                        cellHeight: Theme.emojiCellSize
                        model: root.filteredEmojis
                        currentIndex: root.selectedIndex

                        delegate: Rectangle {
                            id: eCell
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.selectedIndex

                            width: emojiGrid.cellWidth
                            height: Theme.emojiCellSize
                            radius: isSel ? Theme.radiusArt : (height / 2)
                            color: isSel ? Theme.primaryContainer : Theme.colorTransparent

                            StateLayer {
                                radius: eCell.radius
                                hovered: eMouse.containsMouse
                                pressed: eMouse.pressed
                                layerColor: eCell.isSel ? Theme.onPrimaryContainer : Theme.onSurface
                            }

                            Text {
                                anchors.centerIn: parent
                                text: eCell.modelData.e || ""
                                font.family: "Noto Color Emoji"
                                font.pixelSize: Theme.dp(25)
                                scale: eMouse.pressed ? 0.92 : eMouse.containsMouse ? 1.12 : 1
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Theme.easingEnter } }
                            }

                            MouseArea {
                                id: eMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: root.selectedIndex = eCell.index
                                onClicked: root.pickEmoji(eCell.modelData)
                            }
                        }
                    }

                    Text {
                        visible: root.filteredEmojis.length === 0
                        anchors.centerIn: parent
                        text: root.recentView ? "No recent emojis yet" : "No matching emojis"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm
                    Text {
                        text: root.currentEmoji?.e || ""
                        font.family: "Noto Color Emoji"
                        font.pixelSize: Theme.dp(30)
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.currentEmoji?.n || (root.recentView ? "Search or choose a category" : "Try another search")
                        color: Theme.onSurface
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                    }
                    Pill {
                        icon: "keyboard_return"
                        label: root.targetAddress ? "Insert" : "Copy"
                        enabled: !!root.currentEmoji
                        fillColor: Theme.primary
                        contentColor: Theme.onPrimary
                        onClicked: root.pickEmoji(root.currentEmoji)
                    }
                }
            }
        }
    }
}
