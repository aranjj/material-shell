pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root

    property string mode: "timer" // "timer" | "stopwatch"
    readonly property bool isTimer: mode === "timer"

    WidgetCard {
        id: card
        visible: !root.isCompact
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceSm

            // Mode switcher bar
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXs

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.isShort ? Theme.dp(22) : Theme.chipHeight
                    radius: height / 2
                    color: card.subFillColor

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Theme.spaceXs
                        spacing: Theme.spaceXs

                        Repeater {
                            model: [
                                { id: "timer", label: "Timer", icon: "timer" },
                                { id: "stopwatch", label: "Stopwatch", icon: "timer_10" }
                            ]

                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool active: root.mode === modelData.id

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: height / 2
                                color: active ? card.accentBg : Theme.colorTransparent

                                StateLayer {
                                    radius: parent.radius
                                    layerColor: tabBtn.active ? card.accentFg : card.fgColor
                                    hovered: tbMouse.containsMouse && !root.editMode
                                    pressed: tbMouse.pressed && !root.editMode
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: Theme.spaceXs

                                    Icon {
                                        name: tabBtn.modelData.icon
                                        filled: tabBtn.active
                                        size: Theme.iconSm
                                        visible: !root.isShort
                                        iconColor: tabBtn.active ? card.accentFg : card.fgColor
                                    }

                                    Text {
                                        text: tabBtn.modelData.label
                                        color: tabBtn.active ? card.accentFg : card.fgColor
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        font.weight: Theme.weightMedium
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: tbMouse
                                    anchors.fill: parent
                                    enabled: !root.editMode
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mode = tabBtn.modelData.id
                                }
                            }
                        }
                    }
                }
            }

            // Preset chips in [2,2] timer mode
            RowLayout {
                visible: !root.isShort && root.isTimer
                Layout.fillWidth: true
                spacing: Theme.spaceXs

                Repeater {
                    model: [
                        { sec: 60, label: "1m" },
                        { sec: 300, label: "5m" },
                        { sec: 600, label: "10m" },
                        { sec: 1500, label: "25m" }
                    ]

                    delegate: Rectangle {
                        id: pChip
                        required property var modelData
                        readonly property bool active: TimerService.timerDurationSec === modelData.sec

                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.toastBadgeHeight + Theme.spaceXs
                        radius: height / 2
                        color: active ? card.accentBg : card.subFillColor

                        StateLayer {
                            radius: parent.radius
                            layerColor: pChip.active ? card.accentFg : card.fgColor
                            hovered: pMouse.containsMouse && !root.editMode
                            pressed: pMouse.pressed && !root.editMode
                        }

                        Text {
                            anchors.centerIn: parent
                            text: pChip.modelData.label
                            color: pChip.active ? card.accentFg : card.fgColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            font.weight: Theme.weightMedium
                        }

                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            enabled: !root.editMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TimerService.setTimerDuration(pChip.modelData.sec)
                        }
                    }
                }
            }

            Item {
                visible: !root.isShort
                Layout.fillWidth: true
                Layout.fillHeight: true
                Text {
                    anchors.centerIn: parent
                    text: root.isTimer
                          ? TimerService.formatClock(TimerService.timerRemainingSec)
                          : TimerService.formatStopwatch(TimerService.stopwatchElapsedMs)
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: root.heroSize
                    font.features: ({ "tnum": 1 })
                    font.weight: Theme.weightMedium
                }
            }

            // Readout + controls row
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Text {
                    visible: root.isShort
                    Layout.fillWidth: true
                    text: root.isTimer
                          ? TimerService.formatClock(TimerService.timerRemainingSec)
                          : TimerService.formatStopwatch(TimerService.stopwatchElapsedMs)
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: root.heroSize
                    font.features: ({ "tnum": 1 })
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Item { visible: !root.isShort; Layout.fillWidth: true }

                // Reset button
                Rectangle {
                    Layout.preferredWidth: root.isShort ? Theme.dp(28) : Theme.mediaControlSize
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: width / 2
                    color: card.subFillColor

                    StateLayer {
                        radius: parent.radius
                        layerColor: card.fgColor
                        hovered: rstMouse.containsMouse && !root.editMode
                        pressed: rstMouse.pressed && !root.editMode
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "replay"
                        size: Theme.iconSm
                        iconColor: card.fgColor
                    }

                    MouseArea {
                        id: rstMouse
                        anchors.fill: parent
                        enabled: !root.editMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.isTimer ? TimerService.resetTimer() : TimerService.resetStopwatch()
                    }
                }

                // Play/Pause button
                Rectangle {
                    readonly property bool isRunning: root.isTimer ? TimerService.timerRunning : TimerService.stopwatchRunning
                    Layout.preferredWidth: root.isShort ? Theme.dp(32) : Theme.mediaPlayButtonSize
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: width / 2
                    color: card.accentBg

                    StateLayer {
                        radius: parent.radius
                        layerColor: card.accentFg
                        hovered: ppMouse.containsMouse && !root.editMode
                        pressed: ppMouse.pressed && !root.editMode
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: parent.isRunning ? "pause" : "play_arrow"
                        filled: true
                        size: Theme.iconMd
                        iconColor: card.accentFg
                    }

                    MouseArea {
                        id: ppMouse
                        anchors.fill: parent
                        enabled: !root.editMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.isTimer ? TimerService.toggleTimer() : TimerService.toggleStopwatch()
                    }
                }
            }
        }
    }

    WidgetGlanceCard {
        anchors.fill: parent
        visible: root.isCompact
        typeId: "timer"
        tile: true
        tone: root.tone
        transparent: !root.showBackground
        editing: root.editMode
    }
}
