pragma ComponentBehavior: Bound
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
    property bool compactLayout: false
    property bool transparent: false
    property string tone: "tertiary"
    property bool interactive: true
    property bool animatePlayback: true
    property bool openOnBody: false
    property string widgetSizeClass: ""
    readonly property string layoutMode: widgetSizeClass !== "" ? (widgetSizeClass === "row" ? "bar" : (widgetSizeClass === "full" ? "full" : widgetSizeClass))
        : width < Theme.dp(112) ? "tile"
        : height < Theme.dp(130) ? "bar"
        : width < Theme.dp(260) ? "card" : "full"
    readonly property int artSize: compactLayout ? Theme.dp(78) : Theme.dp(90)
    readonly property int controlSize: compactLayout ? Theme.dp(36) : Theme.dp(40)
    readonly property bool hasArt: MediaService.artUrl !== "" && cover.status === Image.Ready
    readonly property bool idle: !MediaService.hasPlayer
    readonly property var suggestedApps: {
        if (!idle) return [];
        const apps = LauncherService.allApplications || [];
        const groups = [
            ["youtube music", "youtube-music", "youtube_music"],
            ["spotify"],
            ["podcast", "gpodder"]
        ];
        const found = [];
        for (let g = 0; g < groups.length; g++) {
            for (let i = 0; i < apps.length; i++) {
                const app = apps[i];
                if (!app || app.noDisplay) continue;
                const haystack = ((app.name || "") + " " + (app.genericName || "") + " " + (app.id || "")).toLowerCase();
                if (groups[g].some(term => haystack.includes(term))) {
                    if (!found.some(item => item.id === app.id)) found.push(app);
                    break;
                }
            }
        }
        return found;
    }
    implicitHeight: compactLayout ? Theme.dp(178) : Theme.dp(192)
    radius: Theme.radiusWindow
    color: transparent ? Theme.colorTransparent : widgetSizeClass ? Theme.widgetSurface(Theme.surfaceContainerHigh) : Theme.glassSurfaceContainerHigh
    border.width: transparent ? 0 : Theme.borderOutline
    border.color: widgetSizeClass ? Theme.widgetGlassEdge : Theme.glassBorder
    clip: true

    function timeLabel(seconds) {
        const total = Math.max(0, Math.floor(seconds || 0));
        return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
    }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: root.tone === "secondary" ? Theme.secondaryContainer : root.tone === "primary" ? Theme.primaryContainer : (root.tone === "neutral" ? Theme.surfaceContainerHigh : Theme.tertiaryContainer)
        opacity: root.transparent ? 0 : root.widgetSizeClass === "" ? Theme.alphaMuted * 0.35
            : (root.tone !== "neutral" ? 0.52 : Theme.alphaMuted * 0.35) * Theme.widgetGlassAlpha
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.openOnBody && root.interactive && MediaService.hasPlayer
        cursorShape: Qt.ArrowCursor
        onClicked: ShellState.openMediaPlayer()
    }

    ColumnLayout {
        visible: root.layoutMode === "full" && !root.idle
        anchors.fill: parent
        anchors.margins: Theme.spaceLg
        spacing: Theme.spaceMd

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceMd
            ClippingRectangle {
                Layout.preferredWidth: root.artSize
                Layout.preferredHeight: root.artSize
                radius: Theme.radiusArt
                color: Theme.tertiaryContainer
                Image {
                    id: cover
                    anchors.fill: parent
                    source: MediaService.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: root.hasArt
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !root.hasArt
                    name: "music_note"
                    filled: true
                    size: Theme.iconLg
                    iconColor: Theme.onTertiaryContainer
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Theme.spaceXs
                Text {
                    Layout.fillWidth: true
                    text: !MediaService.hasPlayer ? "MEDIA" : (MediaService.playing ? "NOW PLAYING" : "PAUSED")
                    color: Theme.primary
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Font.Bold
                    font.letterSpacing: 1.0
                }
                Text {
                    Layout.fillWidth: true
                    text: MediaService.title || MediaService.identity || "Playing media"
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: root.compactLayout ? Theme.dp(17) : Theme.dp(18)
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: MediaService.artist || MediaService.identity || "Media player"
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    elide: Text.ElideRight
                }
            }
            ControlButton {
                iconName: MediaService.playing ? "pause" : "play_arrow"
                emphasized: true
                usable: root.interactive && MediaService.canTogglePlaying
                buttonSize: Theme.dp(52)
                onActivated: MediaService.togglePlaying()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceMd
            ControlButton {
                iconName: "skip_previous"
                usable: root.interactive && MediaService.canGoPrevious
                buttonSize: root.controlSize
                Layout.bottomMargin: timeRow.implicitHeight
                onActivated: MediaService.previous()
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Item {
                    id: seekArea
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.controlSize
                    activeFocusOnTab: (root.interactive && MediaService.canSeek) || activeFocus
                    Keys.onLeftPressed: event => { if (root.interactive && MediaService.canSeek) { event.accepted = true; MediaService.seekRatio(MediaService.progress - Theme.sliderDefaultStep); } }
                    Keys.onRightPressed: event => { if (root.interactive && MediaService.canSeek) { event.accepted = true; MediaService.seekRatio(MediaService.progress + Theme.sliderDefaultStep); } }
                    MediaSeekBar {
                        anchors.fill: parent
                        animatePlayback: root.animatePlayback
                        seekEnabled: root.interactive
                        trackColor: Theme.onSurfaceVariant
                        trackOpacity: 0.32
                    }
                }
                RowLayout {
                    id: timeRow
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.spaceXs
                    Layout.rightMargin: Theme.spaceXs
                    Text {
                        text: root.timeLabel(MediaService.position)
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        font.features: ({ "tnum": 1 })
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.timeLabel(MediaService.length)
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
            ControlButton {
                iconName: "skip_next"
                usable: root.interactive && MediaService.canGoNext
                buttonSize: root.controlSize
                Layout.bottomMargin: timeRow.implicitHeight
                onActivated: MediaService.next()
            }
        }
    }

    // The same media surface adapts to the smaller widget footprints.
    ColumnLayout {
        visible: root.layoutMode === "card" && !root.idle
        anchors.fill: parent
        anchors.margins: Theme.spaceMd
        spacing: Theme.spaceXs

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceSm
            ClippingRectangle {
                Layout.preferredWidth: Theme.dp(62)
                Layout.preferredHeight: Theme.dp(62)
                radius: Theme.dp(12)
                color: Theme.tertiaryContainer
                Image {
                    anchors.fill: parent
                    source: MediaService.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Icon {
                    anchors.centerIn: parent
                    visible: MediaService.artUrl === ""
                    name: "music_note"
                    filled: true
                    size: Theme.iconMd
                    iconColor: Theme.onTertiaryContainer
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Theme.dp(2)
                Text {
                    Layout.fillWidth: true
                    text: MediaService.playing ? "NOW PLAYING" : "PAUSED"
                    color: Theme.primary
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: MediaService.title || MediaService.identity || "No active media"
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: MediaService.artist || MediaService.identity || ""
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
        Item { Layout.fillHeight: true }
        MediaSeekBar {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.dp(20)
            animatePlayback: root.animatePlayback
            seekEnabled: root.interactive
            trackColor: Theme.onSurfaceVariant
            trackOpacity: 0.32
        }
        RowLayout {
            Layout.fillWidth: true
            Text { text: root.timeLabel(MediaService.position); color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
            Item { Layout.fillWidth: true }
            Text { text: root.timeLabel(MediaService.length); color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceSm
            ControlButton { iconName: "skip_previous"; buttonSize: Theme.dp(34); usable: root.interactive && MediaService.canGoPrevious; onActivated: MediaService.previous() }
            Item { Layout.fillWidth: true }
            ControlButton { iconName: MediaService.playing ? "pause" : "play_arrow"; emphasized: true; buttonSize: Theme.dp(38); usable: root.interactive && MediaService.canTogglePlaying; onActivated: MediaService.togglePlaying() }
            Item { Layout.fillWidth: true }
            ControlButton { iconName: "skip_next"; buttonSize: Theme.dp(34); usable: root.interactive && MediaService.canGoNext; onActivated: MediaService.next() }
        }
    }

    ColumnLayout {
        visible: root.layoutMode === "bar" && !root.idle
        anchors.fill: parent
        anchors.margins: Theme.spaceSm
        spacing: Theme.dp(2)
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spaceXs
            ClippingRectangle {
                Layout.preferredWidth: Theme.dp(42)
                Layout.preferredHeight: Theme.dp(42)
                radius: Theme.dp(10)
                color: Theme.tertiaryContainer
                Image { anchors.fill: parent; source: MediaService.artUrl; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
                Icon { anchors.centerIn: parent; visible: MediaService.artUrl === ""; name: "music_note"; filled: true; size: Theme.iconMd; iconColor: Theme.onTertiaryContainer }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0
                Text { Layout.fillWidth: true; text: MediaService.title || MediaService.identity || "No media"; color: Theme.onSurface; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; font.weight: Theme.weightMedium; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; text: MediaService.artist || MediaService.identity || ""; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
            }
            ControlButton { iconName: MediaService.playing ? "pause" : "play_arrow"; emphasized: true; buttonSize: Theme.dp(32); usable: root.interactive && MediaService.canTogglePlaying; onActivated: MediaService.togglePlaying() }
        }
        Item { Layout.fillHeight: true }
        MediaSeekBar { Layout.fillWidth: true; Layout.preferredHeight: Theme.dp(16); animatePlayback: root.animatePlayback; seekEnabled: root.interactive; trackColor: Theme.onSurfaceVariant; trackOpacity: 0.32 }
    }

    Item {
        visible: root.layoutMode === "tile" && !root.idle
        anchors.fill: parent
        Image {
            anchors.fill: parent
            source: MediaService.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: status === Image.Ready
        }
        Rectangle { anchors.fill: parent; color: Theme.mediaScrimBottom; visible: MediaService.artUrl !== "" }
        Icon { anchors.centerIn: parent; visible: MediaService.artUrl === ""; name: "music_note"; filled: true; size: Theme.iconLg; iconColor: Theme.onTertiaryContainer }
        ControlButton {
            anchors.centerIn: parent
            width: buttonSize
            height: buttonSize
            iconName: MediaService.playing ? "pause" : "play_arrow"
            emphasized: true
            buttonSize: Theme.dp(36)
            usable: root.interactive && MediaService.canTogglePlaying
            onActivated: MediaService.togglePlaying()
        }
        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spaceXs
            text: MediaService.title || "Media"
            color: MediaService.artUrl !== "" ? Theme.mediaOnArt : Theme.onSurface
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    Loader {
        anchors.fill: parent
        active: root.idle
        enabled: root.interactive
        sourceComponent: Item {
            id: idleView
            readonly property bool tile: root.layoutMode === "tile"
            readonly property bool bar: root.layoutMode === "bar"
            readonly property bool wide: root.layoutMode === "full"
            readonly property bool iconsOnly: root.layoutMode === "card" && root.suggestedApps.length >= 3
            readonly property int discSize: Theme.dp(tile ? 60 : bar ? 48 : wide ? 124 : 76)

            function openSource(app) {
                if (!root.interactive) return;
                if (app) LauncherService.launchApp(app);
                else ShellState.openAppDrawer();
            }

            Rectangle {
                id: record
                width: idleView.discSize
                height: width
                radius: width / 2
                x: idleView.wide ? Theme.dp(20) : idleView.bar ? Theme.dp(12) : (parent.width - width) / 2
                y: root.layoutMode === "card" ? (parent.height - height - actions.height - Theme.dp(12)) / 2 : (parent.height - height) / 2
                color: Theme.primaryContainer
                scale: discMouse.pressed ? 0.94 : discMouse.containsMouse ? 1.04 : 1
                Behavior on scale { NumberAnimation { duration: Theme.durationState } }
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        required property int index
                        anchors.centerIn: parent
                        width: record.width * (0.89 - index * 0.13)
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.color: Theme.onPrimaryContainer
                        opacity: 0.21
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.54
                    height: width
                    radius: width / 2
                    color: Theme.primary
                    Icon { anchors.centerIn: parent; name: "music_note"; filled: true; size: Math.round(parent.width * 0.66); iconColor: Theme.onPrimary }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    id: discMouse
                    hoverEnabled: true
                    onClicked: idleView.openSource(root.suggestedApps[0])
                }
            }

            Column {
                id: actions
                visible: !idleView.tile
                x: idleView.wide || idleView.bar ? record.x + record.width + Theme.dp(idleView.bar ? 8 : 18) : Theme.dp(12)
                width: Math.max(0, parent.width - x - Theme.dp(idleView.wide ? 20 : 12))
                y: root.layoutMode === "card" ? record.y + record.height + Theme.dp(12) : (parent.height - height) / 2
                spacing: Theme.dp(idleView.wide ? 14 : 7)
                Text {
                    width: parent.width
                    text: "Nothing playing"
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(idleView.wide ? 21 : idleView.bar ? 13 : 16)
                    minimumPixelSize: Theme.dp(11)
                    fontSizeMode: Text.HorizontalFit
                    horizontalAlignment: root.layoutMode === "card" ? Text.AlignHCenter : Text.AlignLeft
                    color: Theme.onSurface
                }
                RowLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: idleView.iconsOnly ? Theme.dp(122) : parent.width
                    spacing: Theme.dp(6)
                    Repeater {
                        model: root.suggestedApps.length ? root.suggestedApps.slice(0, idleView.bar ? 1 : 3) : [null]
                        delegate: Rectangle {
                            id: choice
                            required property var modelData
                            required property int index
                            Layout.fillWidth: index === 0 && !idleView.iconsOnly
                            Layout.preferredWidth: Theme.dp(34)
                            implicitHeight: Theme.dp(idleView.bar ? 30 : 36)
                            radius: height / 2
                            color: index === 0 ? Theme.primary : Theme.surfaceContainerHighest
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Theme.dp(4)
                                Icon {
                                    name: choice.modelData ? "play_arrow" : "apps"
                                    filled: true
                                    size: Theme.iconSm
                                    iconColor: Theme.onPrimary
                                    visible: choice.index === 0 && !idleView.bar && !idleView.iconsOnly
                                }
                                IconImage {
                                    visible: choice.index > 0 || idleView.iconsOnly
                                    Layout.preferredWidth: Theme.dp(18); Layout.preferredHeight: Theme.dp(18)
                                    source: visible && choice.modelData ? Quickshell.iconPath(choice.modelData.icon, true) : ""
                                }
                                Text {
                                    visible: choice.index === 0 && !idleView.iconsOnly
                                    Layout.maximumWidth: Math.max(0, choice.width - Theme.dp(idleView.bar ? 12 : 36))
                                    text: choice.modelData ? choice.modelData.name : "Open apps"
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.dp(idleView.bar ? 11 : 13)
                                    color: Theme.onPrimary
                                    elide: Text.ElideRight
                                }
                            }
                            scale: chipMouse.pressed ? 0.95 : chipMouse.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.durationState } }
                            activeFocusOnTab: root.interactive
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData ? modelData.name : "Open apps"
                            Keys.onReturnPressed: idleView.openSource(modelData)
                            Keys.onSpacePressed: idleView.openSource(modelData)
                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: idleView.openSource(choice.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    component ControlButton: Rectangle {
        id: button
        property string iconName: ""
        property bool usable: true
        property bool emphasized: false
        property int buttonSize: Theme.dp(40)
        signal activated()
        Layout.preferredWidth: buttonSize
        Layout.preferredHeight: buttonSize
        readonly property bool highlighted: usable && (buttonMouse.containsMouse || activeFocus)
        Accessible.role: Accessible.Button
        Accessible.name: emphasized ? (MediaService.playing ? "Pause" : "Play")
                                    : iconName === "skip_previous" ? "Previous track" : "Next track"
        radius: buttonMouse.pressed ? height * 0.28 : emphasized && MediaService.playing ? Theme.radiusArt : height / 2
        color: emphasized ? (highlighted ? Qt.tint(Theme.primary, Qt.rgba(1,1,1,0.12)) : Theme.primary)
                          : highlighted ? Theme.primaryContainer : Theme.colorTransparent
        scale: buttonMouse.pressed ? 0.90 : highlighted ? 1.05 : 1
        Behavior on scale { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
        opacity: usable ? 1 : Theme.alphaDisabled
        activeFocusOnTab: usable || activeFocus
        Behavior on radius { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
        Behavior on color { ColorAnimation { duration: Theme.durationState } }
        Icon {
            anchors.centerIn: parent
            name: button.iconName
            filled: true
            size: Math.round(button.buttonSize * (button.emphasized ? 0.55 : 0.7))
            iconColor: button.emphasized ? Theme.onPrimary : button.highlighted ? Theme.onPrimaryContainer : Theme.onSurface
        }
        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            enabled: button.usable
            hoverEnabled: true
            cursorShape: button.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: button.activated()
        }
        Keys.onReturnPressed: event => { if (button.usable) { event.accepted = true; button.activated(); } }
        Keys.onSpacePressed: event => { if (button.usable) { event.accepted = true; button.activated(); } }
    }

}
