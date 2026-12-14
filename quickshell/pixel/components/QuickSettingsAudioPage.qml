pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    property int selectedSinkIndex: 0
    property int selectedSourceIndex: 0

    onVisibleChanged: {
        if (visible) {
            selectedSinkIndex = 0;
            selectedSourceIndex = 0;
        }
    }

    function shortDeviceLabel(node, fallback) {
        if (!node) return fallback;
        let raw = String(node.description || node.nickname || node.name || fallback).trim();
        raw = raw.replace(/^.*High Definition Audio Controller\s+/i, "");
        raw = raw.replace(/\s*\(Stereo\)\s*$/i, "");
        return raw || String(node.nickname || node.name || fallback);
    }

    spacing: Theme.spaceSm

    DetailPageHeader {
        title: "Sound & Devices"
        onBackClicked: ShellState.openQuickSettingsPage("main")
    }

    // ── Output Devices ───────────────────────────────────────────────
    Text {
        text: "Output devices"
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontCaption
        font.weight: Font.Bold
    }

    ListView {
        id: sinkList
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.dp(156), Math.max(Theme.dp(36), contentHeight))
        clip: true
        spacing: Theme.dp(4)
        model: AudioService.sinks
        currentIndex: root.selectedSinkIndex
        activeFocusOnTab: AudioService.sinks.length > 0 || activeFocus

        Keys.onUpPressed: event => {
            event.accepted = true;
            root.selectedSinkIndex = Math.max(0, root.selectedSinkIndex - 1);
            positionViewAtIndex(root.selectedSinkIndex, ListView.Contain);
        }
        Keys.onDownPressed: event => {
            event.accepted = true;
            root.selectedSinkIndex = Math.min(count - 1, root.selectedSinkIndex + 1);
            positionViewAtIndex(root.selectedSinkIndex, ListView.Contain);
        }
        Keys.onReturnPressed: event => {
            event.accepted = true;
            if (AudioService.sinks.length > 0) AudioService.setDefaultSink(AudioService.sinks[root.selectedSinkIndex]);
        }
        Keys.onSpacePressed: event => {
            event.accepted = true;
            if (AudioService.sinks.length > 0) AudioService.setDefaultSink(AudioService.sinks[root.selectedSinkIndex]);
        }

        delegate: DeviceRow {
            required property var modelData
            required property int index
            width: sinkList.width
            active: Boolean(AudioService.defaultSink && modelData && AudioService.defaultSink.id === modelData.id)
            focused: sinkList.activeFocus && root.selectedSinkIndex === index
            label: root.shortDeviceLabel(modelData, "Output")
            iconName: label.toLowerCase().includes("head") || label.toLowerCase().includes("bluez") ? "headphones" : "speaker"
            onHovered: root.selectedSinkIndex = index
            onActivated: AudioService.setDefaultSink(modelData)
        }
    }

    // ── Input Devices (Microphone) ───────────────────────────────────
    RowLayout {
        visible: AudioService.sources.length > 0 || AudioService.defaultSource !== null
        Layout.fillWidth: true
        Layout.topMargin: Theme.dp(2)
        function shortDeviceLabel(node, fallback) {
        if (!node) return fallback;
        let raw = String(node.description || node.nickname || node.name || fallback).trim();
        raw = raw.replace(/^.*High Definition Audio Controller\s+/i, "");
        raw = raw.replace(/\s*\(Stereo\)\s*$/i, "");
        return raw || String(node.nickname || node.name || fallback);
    }

    spacing: Theme.spaceSm

        Text {
            Layout.fillWidth: true
            text: "Input devices"
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            font.weight: Font.Bold
        }

        Text {
            visible: AudioService.defaultSource !== null
            text: AudioService.micMuted ? "Muted" : (AudioService.micVolumePercent + "%")
            color: AudioService.micMuted ? Theme.error : Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
        }
    }

    ListView {
        id: sourceList
        visible: AudioService.sources.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.dp(116), Math.max(Theme.dp(36), contentHeight))
        clip: true
        spacing: Theme.dp(4)
        model: AudioService.sources
        currentIndex: root.selectedSourceIndex
        activeFocusOnTab: AudioService.sources.length > 0 || activeFocus

        Keys.onUpPressed: event => {
            event.accepted = true;
            root.selectedSourceIndex = Math.max(0, root.selectedSourceIndex - 1);
            positionViewAtIndex(root.selectedSourceIndex, ListView.Contain);
        }
        Keys.onDownPressed: event => {
            event.accepted = true;
            root.selectedSourceIndex = Math.min(count - 1, root.selectedSourceIndex + 1);
            positionViewAtIndex(root.selectedSourceIndex, ListView.Contain);
        }
        Keys.onReturnPressed: event => {
            event.accepted = true;
            if (AudioService.sources.length > 0) AudioService.setDefaultSource(AudioService.sources[root.selectedSourceIndex]);
        }
        Keys.onSpacePressed: event => {
            event.accepted = true;
            if (AudioService.sources.length > 0) AudioService.setDefaultSource(AudioService.sources[root.selectedSourceIndex]);
        }

        delegate: DeviceRow {
            required property var modelData
            required property int index
            width: sourceList.width
            active: Boolean(AudioService.defaultSource && modelData && AudioService.defaultSource.id === modelData.id)
            focused: sourceList.activeFocus && root.selectedSourceIndex === index
            label: root.shortDeviceLabel(modelData, "Input")
            iconName: label.toLowerCase().includes("head") || label.toLowerCase().includes("bluez") ? "headset_mic" : "mic"
            onHovered: root.selectedSourceIndex = index
            onActivated: AudioService.setDefaultSource(modelData)
        }
    }

    Slider {
        visible: AudioService.defaultSource !== null
        Layout.fillWidth: true
        icon: AudioService.micMuted ? "mic_off" : "mic"
        value: AudioService.micVolume
        onMoved: v => AudioService.setMicVolume(v)
        onRightClicked: AudioService.toggleMicMute()
    }

    // ── App Volumes ──────────────────────────────────────────────────
    Text {
        visible: AudioService.appStreams.length > 0
        Layout.topMargin: Theme.dp(2)
        text: "App volumes"
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontCaption
        font.weight: Font.Bold
    }

    ListView {
        id: streamList
        visible: AudioService.appStreams.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.dp(132), contentHeight)
        clip: true
        spacing: Theme.spaceXs
        model: AudioService.appStreams

        delegate: ColumnLayout {
            id: streamItem
            required property var modelData
            width: streamList.width
            spacing: Theme.dp(2)

            readonly property string appLabel: modelData.description || modelData.nickname || modelData.name || "Application"
            readonly property bool streamMuted: modelData.audio ? modelData.audio.muted : false
            readonly property real streamVol: modelData.audio ? modelData.audio.volume : 0

            RowLayout {
                Layout.fillWidth: true
                function shortDeviceLabel(node, fallback) {
        if (!node) return fallback;
        let raw = String(node.description || node.nickname || node.name || fallback).trim();
        raw = raw.replace(/^.*High Definition Audio Controller\s+/i, "");
        raw = raw.replace(/\s*\(Stereo\)\s*$/i, "");
        return raw || String(node.nickname || node.name || fallback);
    }

    spacing: Theme.spaceSm

                Text {
                    Layout.fillWidth: true
                    text: streamItem.appLabel
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    text: streamItem.streamMuted ? "Muted" : (Math.round(streamItem.streamVol * 100) + "%")
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                }
            }

            Slider {
                Layout.fillWidth: true
                icon: streamItem.streamMuted ? "volume_off" : "volume_up"
                value: streamItem.streamVol
                onMoved: v => AudioService.setStreamVolume(streamItem.modelData, v)
                onRightClicked: AudioService.toggleStreamMute(streamItem.modelData)
            }
        }
    }

    component DeviceRow: Rectangle {
        id: devRow
        property string label: ""
        property string iconName: "speaker"
        property bool active: false
        property bool focused: false
        signal hovered()
        signal activated()

        height: Theme.dp(36)
        radius: height / 2
        color: active ? Theme.primaryContainer : Theme.surfaceContainerHigh

        StateLayer {
            radius: devRow.radius
            hovered: devMouse.containsMouse
            pressed: devMouse.pressed
            focused: devRow.focused
            layerColor: devRow.active ? Theme.onPrimaryContainer : Theme.onSurface
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceSm + Theme.dp(2)
            anchors.rightMargin: Theme.spaceSm + Theme.dp(2)
            function shortDeviceLabel(node, fallback) {
        if (!node) return fallback;
        let raw = String(node.description || node.nickname || node.name || fallback).trim();
        raw = raw.replace(/^.*High Definition Audio Controller\s+/i, "");
        raw = raw.replace(/\s*\(Stereo\)\s*$/i, "");
        return raw || String(node.nickname || node.name || fallback);
    }

    spacing: Theme.spaceSm

            Icon {
                name: devRow.iconName
                filled: devRow.active
                size: Theme.iconSm
                iconColor: devRow.active ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
            }

            Text {
                Layout.fillWidth: true
                text: devRow.label
                color: devRow.active ? Theme.onPrimaryContainer : Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
                font.weight: devRow.active ? Theme.weightMedium : Theme.weightRegular
                elide: Text.ElideRight
            }

            Icon {
                visible: devRow.active
                name: "check"
                filled: true
                size: Theme.iconSm
                iconColor: Theme.onPrimaryContainer
            }
        }

        MouseArea {
            id: devMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: devRow.hovered()
            onClicked: devRow.activated()
        }
    }
}
