pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"

Item {
    id: root
    required property var rows
    // Preserve delegates across signal, busy and profile updates.
    readonly property string rowKeys: JSON.stringify(rows.map(entry => entry.key))
    property string expanded: ""
    property string confirming: ""
    signal chosen(var entry, string action)
    Layout.fillWidth: true
    implicitHeight: Math.min(Theme.qsDetailMaxHeight, stack.implicitHeight)
    onExpandedChanged: confirming = ""
    onVisibleChanged: if (!visible) { expanded = ""; scroll.contentY = 0; }
    onRowsChanged: if (!rows.some(r => r.key === expanded)) expanded = ""

    function reveal(item) {
        const top = item.mapToItem(stack, 0, 0).y;
        scroll.contentY = Math.max(0, Math.min(top, Math.max(scroll.contentY, top + item.height - scroll.height)));
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        contentHeight: stack.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        Column {
            id: stack
            width: scroll.width - (bar.visible ? Theme.dp(16) : 0)
            spacing: Theme.spaceXs
            Repeater {
                model: JSON.parse(root.rowKeys)
                Column {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var entry: root.rows[row.index] ?? ({ key: "", actions: [], title: "", subtitle: "", icon: "", details: "", group: "", active: false, busy: true })
                    readonly property bool open: root.expanded === entry.key
                    readonly property bool confirm: root.confirming === entry.key
                    width: stack.width
                    Text {
                        visible: row.index === 0 || root.rows[row.index - 1]?.group !== row.entry.group
                        height: Theme.dp(32)
                        leftPadding: Theme.spaceSm
                        verticalAlignment: Text.AlignVCenter
                        text: row.entry.group
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        font.weight: Theme.weightMedium
                        color: Theme.primary
                    }
                    Rectangle {
                        id: card
                        width: parent.width
                        height: header.height + (row.open ? actions.implicitHeight + Theme.spaceMd : 0)
                        radius: Theme.dp(20)
                        color: row.entry.active ? Theme.primaryContainer : Theme.surfaceContainerHigh
                        readonly property color ink: row.entry.active ? Theme.onPrimaryContainer : Theme.onSurface
                        clip: true
                        border.width: header.activeFocus ? Theme.dp(2) : 0
                        border.color: Theme.primary
                        Behavior on height { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
                        onHeightChanged: if (row.open && visible) settle.restart()
                        Timer { id: settle; interval: 30; onTriggered: if (row.open) root.reveal(card) }
                        Item {
                            id: header
                            width: parent.width
                            height: Theme.dp(66)
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: row.entry.title + ", " + row.entry.subtitle
                            function toggle() { root.expanded = row.open ? "" : row.entry.key; }
                            Keys.onReturnPressed: toggle()
                            Keys.onSpacePressed: toggle()
                            Accessible.onPressAction: toggle()
                            onActiveFocusChanged: if (activeFocus) root.reveal(card)
                            StateLayer {
                                radius: card.radius
                                hovered: hit.containsMouse
                                pressed: hit.pressed
                                layerColor: card.ink
                            }
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.spaceMd
                                spacing: Theme.spaceMd
                                Rectangle {
                                    implicitWidth: Theme.dp(38)
                                    implicitHeight: implicitWidth
                                    radius: width / 2
                                    color: row.entry.active ? Theme.primary : Theme.surfaceContainerHighest
                                    Icon {
                                        anchors.centerIn: parent
                                        name: row.entry.icon
                                        size: Theme.iconMd
                                        iconColor: row.entry.active ? Theme.onPrimary : Theme.primary
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Theme.dp(3)
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.entry.title
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightMedium
                                        color: card.ink
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.entry.subtitle
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontCaption
                                        color: row.entry.active ? card.ink : Theme.onSurfaceVariant
                                    }
                                }
                                Icon {
                                    name: "expand_more"
                                    iconColor: card.ink
                                    rotation: row.open ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: Theme.durationState } }
                                }
                            }
                            MouseArea {
                                id: hit
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onClicked: header.toggle()
                            }
                        }
                        Column {
                            id: actions
                            anchors.top: header.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: Theme.spaceMd
                            anchors.rightMargin: Theme.spaceMd
                            spacing: Theme.spaceSm
                            visible: row.open
                            Text {
                                width: parent.width
                                text: row.confirm ? row.entry.warning : row.entry.details
                                textFormat: Text.PlainText
                                visible: text.length > 0
                                wrapMode: Text.Wrap
                                color: card.ink
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontLabel
                            }
                            Flow {
                                width: parent.width
                                spacing: Theme.spaceXs
                                Repeater {
                                    readonly property string actionKeys: JSON.stringify(row.confirm ? ["Cancel", row.entry.remove] : row.entry.actions)
                                    model: JSON.parse(actionKeys)
                                    Pill {
                                        required property string modelData
                                        required property int index
                                        readonly property bool danger: modelData === row.entry.remove
                                        readonly property bool autoJoin: modelData === "Auto-join"
                                        width: autoJoin ? Theme.dp(112) : implicitWidth
                                        label: autoJoin ? (row.entry.net?.autoJoin ? "Auto-join on" : "Auto-join off") : modelData
                                        enabled: !row.entry.busy
                                        fillColor: danger ? Theme.errorContainer : index === 0 && !row.confirm ? Theme.primary : Theme.surfaceContainerHighest
                                        contentColor: danger ? Theme.onErrorContainer : index === 0 && !row.confirm ? Theme.onPrimary : Theme.onSurface
                                        onClicked: {
                                            if (danger && !row.confirm) { root.confirming = row.entry.key; return; }
                                            root.confirming = "";
                                            if (modelData !== "Cancel") root.chosen(row.entry, modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    TouchScrollBar {
        id: bar
        target: scroll
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
    }
}
