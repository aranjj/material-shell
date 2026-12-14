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
    property string activeCategory: "All"
    property int selectedIndex: 0
    property var allEmojis: []
    property var recentEmojis: []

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
        const max = limit || 240;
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
            if (name === q) exact.push(item);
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
        return filterEmojiList(baseList, q, 240);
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
        const script = (Quickshell.env("HOME") || "/home/aran") + "/.config/quickshell/scripts/emoji-insert.sh";
        console.log("QS_DEBUG [Emojis]", "insert=" + item.e, "name=" + (item.n || ""));

        const next = [item].concat((recentEmojis || []).filter(r => r.e !== item.e)).slice(0, 36);
        recentEmojis = next;
        recentsFile.setText(JSON.stringify(next));
        ShellState.closePanel();
        Quickshell.execDetached([script, item.e]);
    }

    onFilteredEmojisChanged: {
        if (selectedIndex >= filteredEmojis.length) {
            selectedIndex = Math.max(0, filteredEmojis.length - 1);
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            filterText = "";
            selectedIndex = 0;
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            animOpen = false;
            exitTimer.restart();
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
    WlrLayershell.namespace: "pixel-emojis"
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
        width: Math.min(Theme.emojiPickerWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.spaceXl * 2))
        height: Math.min(Theme.emojiPickerHeight, Math.max(Theme.qsPanelWidth, parent.height - Theme.spaceXl * 2))
        transformOrigin: Item.Center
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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd

                // Search Pill
                Rectangle {
                    Layout.fillWidth: true
                    height: Theme.inputHeight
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
                            name: "mood"
                            filled: true
                            size: Theme.iconMd
                            iconColor: Theme.primary
                        }

                        TextInput {
                            id: searchInput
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
                                text: "Search emojis..."
                                color: Theme.onSurfaceVariant
                                font: searchInput.font
                                elide: Text.ElideRight
                            }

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
                                const cols = Math.max(1, Math.floor(emojiGrid.width / emojiGrid.cellWidth));
                                root.selectedIndex = Math.min(root.filteredEmojis.length - 1, root.selectedIndex + cols);
                                emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
                            }
                            Keys.onUpPressed: event => {
                                if (root.filteredEmojis.length === 0) return;
                                event.accepted = true;
                                const cols = Math.max(1, Math.floor(emojiGrid.width / emojiGrid.cellWidth));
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

                // Category Chips Row
                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.chipHeight
                    contentWidth: catRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: catRow
                        spacing: Theme.spaceXs

                        Repeater {
                            model: root.categoryList
                            delegate: Chip {
                                required property var modelData
                                icon: modelData.icon
                                label: modelData.label
                                selected: root.activeCategory === modelData.id
                                onClicked: {
                                    root.activeCategory = modelData.id;
                                    root.selectedIndex = 0;
                                }
                            }
                        }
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
                        cellWidth: Theme.emojiCellSize
                        cellHeight: Theme.emojiCellSize
                        model: root.filteredEmojis
                        currentIndex: root.selectedIndex

                        delegate: Rectangle {
                            id: eCell
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.selectedIndex

                            width: Theme.emojiCellSize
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
                                font.pixelSize: Theme.emojiFontSize
                            }

                            MouseArea {
                                id: eMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.selectedIndex = eCell.index
                                onClicked: root.pickEmoji(eCell.modelData)
                            }
                        }
                    }

                    Text {
                        visible: root.filteredEmojis.length === 0
                        anchors.centerIn: parent
                        text: root.activeCategory === "Recent" ? "No recent emojis yet" : "No matching emojis"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                    }
                }

                // Footer Name Preview
                Text {
                    Layout.fillWidth: true
                    text: root.currentEmoji ? (root.currentEmoji.e + "  " + (root.currentEmoji.n || "")) : "Click or press Enter to copy"
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }
}
