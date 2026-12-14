import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root

    spacing: Theme.spaceMd

    DetailPageHeader {
        title: ClockService.dateText
        onBackClicked: ShellState.openQuickSettingsPage("main")

        Pill {
            icon: NotificationService.dnd ? "notifications_off" : "notifications"
            iconFilled: NotificationService.dnd
            label: NotificationService.dnd ? "DND On" : "DND"
            fillColor: NotificationService.dnd ? Theme.primary : Theme.surfaceContainerHighest
            contentColor: NotificationService.dnd ? Theme.onPrimary : Theme.onSurface
            stateLayerColor: NotificationService.dnd ? Theme.onPrimary : Theme.onSurface
            onClicked: NotificationService.toggleDnd()
        }

        Pill {
            visible: NotificationService.history.length > 0
            label: "Clear"
            fillColor: Theme.secondaryContainer
            contentColor: Theme.onSecondaryContainer
            stateLayerColor: Theme.onSecondaryContainer
            onClicked: NotificationService.clearAll()
        }
    }

    Text {
        text: ClockService.fullDateText
        color: Theme.onSurfaceVariant
        font.family: Theme.fontUi
        font.pixelSize: Theme.fontLabel
        font.weight: Theme.weightRegular
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    ListView {
        id: notifList
        visible: NotificationService.history.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Theme.qsDetailMaxHeight, contentHeight)
        clip: true
        spacing: Theme.spaceSm
        model: NotificationService.history
        activeFocusOnTab: visible || activeFocus

        property int selectedIndex: 0

        Keys.onUpPressed: event => {
            event.accepted = true;
            selectedIndex = Math.max(0, selectedIndex - 1);
            positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        Keys.onDownPressed: event => {
            event.accepted = true;
            selectedIndex = Math.min(count - 1, selectedIndex + 1);
            positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        Keys.onDeletePressed: event => {
            event.accepted = true;
            if (NotificationService.history.length > 0) {
                NotificationService.dismissNotification(NotificationService.history[Math.min(selectedIndex, NotificationService.history.length - 1)]);
            }
        }

        delegate: Card {
            id: notifCard
            required property var modelData
            width: notifList.width
            surfaceColor: Theme.surfaceContainerHigh
            padding: Theme.spaceMd

            ColumnLayout {
                anchors.fill: parent
                spacing: Theme.spaceXs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spaceSm

                    Icon {
                        name: "notifications"
                        filled: true
                        size: Theme.iconSm
                        iconColor: Theme.primary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: notifCard.modelData.appName + " · " + notifCard.modelData.timeStr
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: dismissBtn
                        width: Theme.smallBtnSize
                        height: Theme.smallBtnSize
                        radius: height / 2
                        color: Theme.colorTransparent
                        activeFocusOnTab: true

                        Keys.onReturnPressed: event => { event.accepted = true; NotificationService.dismissNotification(notifCard.modelData); }
                        Keys.onSpacePressed: event => { event.accepted = true; NotificationService.dismissNotification(notifCard.modelData); }

                        StateLayer {
                            radius: parent.radius
                            hovered: dismissMouse.containsMouse
                            pressed: dismissMouse.pressed
                            focused: dismissBtn.activeFocus
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: Theme.iconSm
                            iconColor: Theme.onSurfaceVariant
                        }

                        MouseArea {
                            id: dismissMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.dismissNotification(notifCard.modelData)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: notifCard.modelData.summary
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    visible: notifCard.modelData.body !== ""
                    Layout.fillWidth: true
                    text: notifCard.modelData.body
                    color: Theme.onSurfaceVariant
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontLabel
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }
    }

    Card {
        visible: NotificationService.history.length === 0
        Layout.fillWidth: true
        surfaceColor: Theme.surfaceContainerHigh
        padding: Theme.spaceXl

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Theme.spaceXs

            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: "notifications_none"
                size: Theme.iconLg
                iconColor: Theme.onSurfaceVariant
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "No notifications"
                color: Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
            }
        }
    }
}
