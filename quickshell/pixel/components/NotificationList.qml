import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../primitives"
import "../services"

ColumnLayout {
    id: root
    property var expandedApps: ({})
    readonly property var groupedNotifications: {
        const groups = [];
        for (const n of NotificationService.history) {
            const name = n.appName || "System";
            let group = groups.find(g => g.appName === name);
            if (!group) { group = {appName: name, items: []}; groups.push(group); }
            group.items.push(n);
        }
        return groups;
    }
    spacing: Theme.spaceSm
    Repeater {
        model: root.groupedNotifications
        delegate: Rectangle {
            id: group
            required property var modelData
            readonly property bool expanded: !!root.expandedApps[modelData.appName]
            Layout.fillWidth: true
            implicitHeight: body.implicitHeight + Theme.spaceLg * 2
            radius: Theme.dp(24)
            color: Theme.islandCardFill
            border.width: Theme.borderOutline
            border.color: Theme.islandEdge
            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: Theme.spaceLg
                spacing: Theme.spaceMd
                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        width: Theme.dp(32); height: width; radius: Theme.dp(12)
                        color: Theme.primaryContainer
                        Image {
                            id: appImage
                            anchors.centerIn: parent
                            width: Theme.iconMd; height: width
                            source: group.modelData.items[0].appIcon ? Quickshell.iconPath(group.modelData.items[0].appIcon) : ""
                            fillMode: Image.PreserveAspectFit
                        }
                        Icon { anchors.centerIn: parent; visible: appImage.status !== Image.Ready; name: "notifications"; size: Theme.iconSm; iconColor: Theme.onPrimaryContainer }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: group.modelData.appName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
                        color: Theme.onSurface
                    }
                    Text { text: group.modelData.items[0].timeStr; color: Theme.onSurfaceVariant; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                    Pill {
                        visible: group.modelData.items.length > 1
                        label: String(group.modelData.items.length)
                        icon: group.expanded ? "expand_less" : "expand_more"
                        onClicked: {
                            const next = Object.assign({}, root.expandedApps);
                            next[group.modelData.appName] = !group.expanded;
                            root.expandedApps = next;
                        }
                    }
                }
                Repeater {
                    model: group.expanded ? group.modelData.items : group.modelData.items.slice(0, 1)
                    delegate: ColumnLayout {
                        id: entry
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm
                        Rectangle { visible: entry.index > 0; Layout.fillWidth: true; height: 1; color: Theme.glassDivider }
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: entry.modelData.summary || ""
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                font.family: Theme.fontUi; font.pixelSize: Theme.fontBody; font.weight: Font.Medium
                                color: Theme.onSurface
                            }
                            Pill { icon: "close"; implicitWidth: Theme.dp(32); implicitHeight: Theme.dp(32); fillColor: Theme.surfaceContainerHighest; onClicked: NotificationService.dismissNotification(entry.modelData) }
                        }
                        Text {
                            visible: text !== ""
                            Layout.fillWidth: true
                            text: entry.modelData.body || ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
                            font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel
                            color: Theme.onSurfaceVariant
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: Theme.spaceXs
                            visible: actionRepeater.count > 0
                            Repeater {
                                id: actionRepeater
                                model: entry.modelData.notif ? entry.modelData.notif.actions : []
                                delegate: Pill {
                                    required property var modelData
                                    label: modelData.text || "Open"
                                    onClicked: modelData.invoke()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Item {
        visible: NotificationService.history.length === 0
        Layout.fillWidth: true
        implicitHeight: emptyContent.implicitHeight + Theme.spaceXl * 2
        Column {
            id: emptyContent
            anchors.centerIn: parent
            width: parent.width
            spacing: Theme.spaceMd
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.dp(64)
                height: width
                radius: Theme.dp(24)
                color: Theme.primaryContainer
                Icon {
                    anchors.centerIn: parent
                    name: NotificationService.dnd ? "notifications_off" : "notifications_none"
                    size: Theme.dp(28)
                    iconColor: Theme.onPrimaryContainer
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "You're all caught up"
                color: Theme.onSurface
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontBody
                font.weight: Font.Medium
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: NotificationService.dnd ? "Do not disturb is on" : "New notifications will appear here"
                color: Theme.onSurfaceVariant
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontLabel
            }
        }
    }
}
