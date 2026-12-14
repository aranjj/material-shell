import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../../theme"
import "../../primitives"
import "../../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "mediaPlayer"
    property bool panelShown: false
    property bool animOpen: false
    property bool _acquired: false

    function _syncLease() {
        const want = panelShown && MediaService.hasPlayer;
        if (want && !_acquired) {
            MediaService.acquirePosition();
            _acquired = true;
        } else if (!want && _acquired) {
            MediaService.releasePosition();
            _acquired = false;
        }
    }

    function formatTime(sec) {
        const s = Math.max(0, Math.floor(sec || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    onPanelShownChanged: _syncLease()
    Component.onDestruction: {
        if (_acquired) {
            MediaService.releasePosition();
            _acquired = false;
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            exitTimer.stop();
            panelShown = true;
            animOpen = true;
            _syncLease();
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

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-widgets-menu"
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
        width: Math.min(Theme.mediaExpandedWidth, parent.width - Theme.spaceXl * 2)
        height: cardCol.implicitHeight + Theme.spaceXl * 2
        transformOrigin: Item.Center
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainerHigh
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

            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                anchors.fill: parent
                focus: root.isOpen

                Keys.onEscapePressed: event => { event.accepted = true; ShellState.closePanel(); }
                Keys.onSpacePressed: event => { event.accepted = true; MediaService.togglePlaying(); }
                Keys.onLeftPressed: event => { event.accepted = true; MediaService.previous(); }
                Keys.onRightPressed: event => { event.accepted = true; MediaService.next(); }

                ColumnLayout {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.spaceXl
                    spacing: Theme.spaceLg

                    // Header: Player identity + collapse
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        Rectangle {
                            Layout.preferredHeight: Theme.chipHeight
                            Layout.preferredWidth: idRow.implicitWidth + Theme.spaceMd * 2
                            radius: height / 2
                            color: Theme.tertiaryContainer

                            RowLayout {
                                id: idRow
                                anchors.centerIn: parent
                                spacing: Theme.spaceXs

                                Icon {
                                    name: "music_note"
                                    filled: true
                                    size: Theme.iconSm
                                    iconColor: Theme.onTertiaryContainer
                                }

                                Text {
                                    text: MediaService.hasPlayer ? (MediaService.identity || "Now Playing") : "Media"
                                    color: Theme.onTertiaryContainer
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Theme.weightMedium
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.preferredWidth: Theme.smallBtnSize
                            Layout.preferredHeight: Theme.smallBtnSize
                            radius: width / 2
                            color: Theme.glassSurfaceContainerHighest

                            StateLayer {
                                radius: parent.radius
                                hovered: closeM.containsMouse
                                pressed: closeM.pressed
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Theme.iconSm
                                iconColor: Theme.onSurface
                            }

                            MouseArea {
                                id: closeM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.closePanel()
                            }
                        }
                    }

                    // Empty state
                    Text {
                        visible: !MediaService.hasPlayer
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: "No active MPRIS media player"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                    }

                    // Art + Title/Artist/Album
                    RowLayout {
                        visible: MediaService.hasPlayer
                        Layout.fillWidth: true
                        spacing: Theme.spaceLg

                        ClippingRectangle {
                            Layout.preferredWidth: Theme.mediaExpandedArtSize
                            Layout.preferredHeight: Theme.mediaExpandedArtSize
                            radius: Theme.radiusCard
                            color: Theme.tertiaryContainer

                            Image {
                                anchors.fill: parent
                                visible: MediaService.artUrl !== ""
                                source: MediaService.artUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            Icon {
                                visible: MediaService.artUrl === ""
                                anchors.centerIn: parent
                                name: "album"
                                filled: true
                                size: Theme.iconLg
                                iconColor: Theme.onTertiaryContainer
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spaceXs

                            Text {
                                Layout.fillWidth: true
                                text: MediaService.title || "Unknown Title"
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontTitle
                                font.weight: Theme.weightMedium
                                maximumLineCount: 2
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: MediaService.artist || MediaService.identity || ""
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontBody
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: MediaService.album !== ""
                                Layout.fillWidth: true
                                text: MediaService.album
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Player switcher if multiple players exist
                    Flow {
                        visible: MediaService.players.length > 1
                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        Repeater {
                            model: MediaService.players

                            delegate: Chip {
                                required property var modelData
                                label: modelData.identity || "Player"
                                selected: MediaService.activePlayer === modelData
                                onClicked: MediaService.selectPlayer(modelData.identity)
                            }
                        }
                    }

                    // Wavy Seekbar + Timestamps
                    ColumnLayout {
                        visible: MediaService.hasPlayer
                        Layout.fillWidth: true
                        spacing: Theme.spaceXs

                        MediaSeekBar {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Theme.mediaThumbHeight + Theme.spaceSm
                            animatePlayback: root.panelShown
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: root.formatTime(MediaService.position)
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.features: ({ "tnum": 1 })
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.formatTime(MediaService.length)
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }

                    // Large playback controls
                    RowLayout {
                        visible: MediaService.hasPlayer
                        Layout.fillWidth: true
                        spacing: Theme.spaceLg

                        Item { Layout.fillWidth: true }

                        PanelCtrlBtn {
                            icon: "skip_previous"
                            fg: Theme.onSurface
                            bg: Theme.glassSurfaceContainerHighest
                            enabled: MediaService.canGoPrevious
                            onClicked: MediaService.previous()
                        }

                        PanelCtrlBtn {
                            icon: MediaService.playing ? "pause" : "play_arrow"
                            iconFilled: true
                            sizePx: Theme.mediaPlayLargeSize
                            fg: Theme.onPrimary
                            bg: Theme.primary
                            enabled: MediaService.canTogglePlaying
                            onClicked: MediaService.togglePlaying()
                        }

                        PanelCtrlBtn {
                            icon: "skip_next"
                            fg: Theme.onSurface
                            bg: Theme.glassSurfaceContainerHighest
                            enabled: MediaService.canGoNext
                            onClicked: MediaService.next()
                        }

                        Item { Layout.fillWidth: true }
                    }
                }
            }
        }
    }

    component PanelCtrlBtn: Item {
        id: pbtn
        property string icon: ""
        property bool iconFilled: false
        property color fg: Theme.onSurface
        property color bg: Theme.glassSurfaceContainerHighest
        property int sizePx: Theme.mediaPlayButtonSize
        signal clicked()

        Layout.preferredWidth: sizePx
        Layout.preferredHeight: sizePx
        opacity: enabled ? Theme.alphaFull : Theme.alphaDisabled

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: pbtn.bg

            StateLayer {
                radius: parent.radius
                layerColor: pbtn.fg
                hovered: pmMouse.containsMouse && pbtn.enabled
                pressed: pmMouse.pressed && pbtn.enabled
            }

            Icon {
                anchors.centerIn: parent
                name: pbtn.icon
                filled: pbtn.iconFilled
                size: Theme.iconLg
                iconColor: pbtn.fg
            }

            MouseArea {
                id: pmMouse
                anchors.fill: parent
                enabled: pbtn.enabled
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: pbtn.clicked()
            }
        }
    }
}
