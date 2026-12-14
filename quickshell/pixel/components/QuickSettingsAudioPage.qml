import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    property int selectedSinkIndex: 0

    onVisibleChanged: {
        if (visible) selectedSinkIndex = 0;
    }

    spacing: Theme.spaceMd

    DetailPageHeader {
        title: "Sound & Outputs"
        onBackClicked: ShellState.openQuickSettingsPage("main")
    }

    Text {
        text: "Output devices"
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        font.weight: Theme.weightMedium
    }

    ListView {
        id: sinkList
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.qsDetailMaxHeight / 2, Math.max(Theme.listRowHeight, contentHeight))
        clip: true
        spacing: Theme.spaceXs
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

        delegate: Rectangle {
            id: sinkRow
            required property var modelData
            required property int index

            readonly property bool isActive: AudioService.defaultSink && modelData && AudioService.defaultSink.id === modelData.id
            readonly property string sinkLabel: modelData.description || modelData.nickname || modelData.name || "Output"

            width: sinkList.width
            height: Theme.listRowHeight
            radius: height / 2
            color: isActive ? Theme.primaryContainer : Theme.surfaceContainerHigh

            StateLayer {
                radius: sinkRow.radius
                hovered: sinkMouse.containsMouse
                pressed: sinkMouse.pressed
                focused: sinkList.activeFocus && root.selectedSinkIndex === sinkRow.index
                layerColor: sinkRow.isActive ? Theme.onPrimaryContainer : Theme.onSurface
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceMd

                Icon {
                    name: sinkRow.sinkLabel.toLowerCase().includes("head") || sinkRow.sinkLabel.toLowerCase().includes("bluez") ? "headphones" : "speaker"
                    filled: sinkRow.isActive
                    size: Theme.iconMd
                    iconColor: sinkRow.isActive ? Theme.onPrimaryContainer : Theme.onSurface
                }

                Text {
                    Layout.fillWidth: true
                    text: sinkRow.sinkLabel
                    color: sinkRow.isActive ? Theme.onPrimaryContainer : Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Icon {
                    visible: sinkRow.isActive
                    name: "check"
                    filled: true
                    size: Theme.iconMd
                    iconColor: Theme.primary
                }
            }

            MouseArea {
                id: sinkMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedSinkIndex = sinkRow.index
                onClicked: AudioService.setDefaultSink(sinkRow.modelData)
            }
        }
    }

    Text {
        text: "App volumes"
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        font.weight: Theme.weightMedium
    }

    ListView {
        id: streamList
        visible: AudioService.appStreams.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.qsDetailMaxHeight / 2, contentHeight)
        clip: true
        spacing: Theme.spaceSm
        model: AudioService.appStreams

        delegate: ColumnLayout {
            id: streamItem
            required property var modelData
            width: streamList.width
            spacing: Theme.spaceXs

            readonly property string appLabel: modelData.description || modelData.nickname || modelData.name || "Application"
            readonly property bool streamMuted: modelData.audio ? modelData.audio.muted : false
            readonly property real streamVol: modelData.audio ? modelData.audio.volume : 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Text {
                    Layout.fillWidth: true
                    text: streamItem.appLabel
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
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

    Card {
        visible: AudioService.appStreams.length === 0
        Layout.fillWidth: true
        surfaceColor: Theme.surfaceContainerHigh
        padding: Theme.spaceMd

        Text {
            anchors.centerIn: parent
            text: "No active app audio streams"
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
        }
    }

    // Microphone Input Section
    RowLayout {
        visible: AudioService.defaultSource !== null
        Layout.fillWidth: true
        spacing: Theme.spaceSm

        Text {
            Layout.fillWidth: true
            text: "Microphone (" + AudioService.micName + ")"
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontLabel
            font.weight: Theme.weightMedium
            elide: Text.ElideRight
        }

        Text {
            text: AudioService.micMuted ? "Muted" : (AudioService.micVolumePercent + "%")
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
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
}
