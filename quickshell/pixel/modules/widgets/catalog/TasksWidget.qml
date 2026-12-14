pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../primitives"
import "../../../services"

WidgetBase {
    id: root

    readonly property bool isPreview: instanceId.indexOf("preview_") === 0 || instanceId.indexOf("detail_") === 0

    WidgetCard {
        id: card
        visible: !root.isCompact
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceSm

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Rectangle {
                    Layout.preferredWidth: root.isShort ? Theme.dp(24) : Theme.smallBtnSize
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: width / 2
                    color: card.accentBg

                    Icon {
                        anchors.centerIn: parent
                        name: "check_circle"
                        filled: true
                        size: Theme.iconSm
                        iconColor: card.accentFg
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Tasks"
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(16)
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: TasksService.openCount > 0
                    Layout.preferredHeight: Theme.toastBadgeHeight
                    Layout.preferredWidth: countLbl.implicitWidth + Theme.spaceMd
                    radius: height / 2
                    color: card.subFillColor

                    Text {
                        id: countLbl
                        anchors.centerIn: parent
                        text: TasksService.openCount + ""
                        color: card.fgColor
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontCaption
                        font.weight: Theme.weightMedium
                    }
                }
            }

            // Inline add field
            Rectangle {
                visible: !root.isShort
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.widgetSegmentedHeight
                radius: height / 2
                color: card.subFillColor

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceMd
                    anchors.rightMargin: Theme.spaceXs
                    spacing: Theme.spaceXs

                    TextInput {
                        cursorDelegate: AccentCaret {}
                        id: newTaskInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: card.fgColor
                        selectionColor: card.accentBg
                        selectedTextColor: card.accentFg
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        clip: true
                        enabled: !root.isPreview && !root.editMode

                        Text {
                            visible: newTaskInput.text === ""
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Add a task..."
                            color: card.fgMutedColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideRight
                        }

                        Keys.onReturnPressed: {
                            if (newTaskInput.text.trim() !== "") {
                                TasksService.addTask(newTaskInput.text);
                                newTaskInput.text = "";
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: Theme.widgetEditBtnSize
                        Layout.preferredHeight: Theme.widgetEditBtnSize
                        radius: width / 2
                        color: newTaskInput.text.trim() !== "" ? card.accentBg : Theme.colorTransparent

                        StateLayer {
                            radius: parent.radius
                            layerColor: newTaskInput.text.trim() !== "" ? card.accentFg : card.fgColor
                            hovered: addMouse.containsMouse && !root.isPreview
                            pressed: addMouse.pressed && !root.isPreview
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "add"
                            size: Theme.iconSm
                            iconColor: newTaskInput.text.trim() !== "" ? card.accentFg : card.fgMutedColor
                        }

                        MouseArea {
                            id: addMouse
                            anchors.fill: parent
                            enabled: !root.isPreview && !root.editMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (newTaskInput.text.trim() !== "") {
                                    TasksService.addTask(newTaskInput.text);
                                    newTaskInput.text = "";
                                }
                            }
                        }
                    }
                }
            }

            // Empty placeholder
            Text {
                visible: TasksService.tasks.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: "No tasks yet"
                color: card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
            }

            // Task list
            ListView {
                visible: TasksService.tasks.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: Theme.spaceXs
                boundsBehavior: Flickable.StopAtBounds
                model: TasksService.tasks

                delegate: Rectangle {
                    id: taskRow
                    required property var modelData
                    required property int index

                    width: ListView.view.width
                    height: root.isShort ? Theme.dp(30) : Theme.dp(40)
                    radius: Theme.dp(20)
                    color: Qt.rgba(card.fgColor.r, card.fgColor.g, card.fgColor.b, taskMouse.containsMouse ? 0.12 : 0.04)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spaceXs
                        anchors.rightMargin: Theme.spaceXs
                        spacing: Theme.spaceSm

                        // Checkbox circle
                        Rectangle {
                            Layout.preferredWidth: Theme.widgetCheckSize
                            Layout.preferredHeight: Theme.widgetCheckSize
                            radius: width / 2
                            color: taskRow.modelData.done ? card.accentBg : Theme.colorTransparent
                            border.width: taskRow.modelData.done ? Theme.borderNone : Theme.borderOutline
                            border.color: card.fgMutedColor

                            Icon {
                                visible: Boolean(taskRow.modelData.done)
                                anchors.centerIn: parent
                                name: "check"
                                size: Theme.iconSm
                                iconColor: card.accentFg
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: taskRow.modelData.text || ""
                            color: taskRow.modelData.done ? card.fgMutedColor : card.fgColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                            font.strikeout: Boolean(taskRow.modelData.done)
                            elide: Text.ElideRight
                        }

                        // Up/Down reorder buttons in editMode
                        Row {
                            visible: root.editMode && !root.isPreview
                            spacing: Theme.spaceXs

                            MiniTaskBtn {
                                icon: "arrow_upward"
                                fg: card.fgMutedColor
                                enabled: taskRow.index > 0
                                onClicked: TasksService.moveTask(taskRow.index, taskRow.index - 1)
                            }
                            MiniTaskBtn {
                                icon: "arrow_downward"
                                fg: card.fgMutedColor
                                enabled: taskRow.index < (TasksService.tasks.length - 1)
                                onClicked: TasksService.moveTask(taskRow.index, taskRow.index + 1)
                            }
                        }

                        MiniTaskBtn {
                            visible: !root.isPreview && (taskMouse.containsMouse || taskRow.modelData.done || root.editMode)
                            icon: "close"
                            fg: card.fgMutedColor
                            onClicked: TasksService.removeTask(taskRow.modelData.id)
                        }
                    }

                    MouseArea {
                        id: taskMouse
                        anchors.fill: parent
                        anchors.rightMargin: Theme.widgetEditBtnSize * (root.editMode ? 3 : 1)
                        enabled: !root.isPreview && !root.editMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TasksService.toggleTask(taskRow.modelData.id)
                    }
                }
            }
        }
    }

    component MiniTaskBtn: Item {
        id: mtb
        property string icon: ""
        property color fg: Theme.onSurfaceVariant
        signal clicked()

        width: Theme.widgetCheckSize
        height: Theme.widgetCheckSize
        opacity: enabled ? Theme.alphaFull : Theme.alphaDisabled

        StateLayer {
            radius: width / 2
            layerColor: mtb.fg
            hovered: mMouse.containsMouse && mtb.enabled
            pressed: mMouse.pressed && mtb.enabled
        }

        Icon {
            anchors.centerIn: parent
            name: mtb.icon
            size: Theme.iconSm
            iconColor: mtb.fg
        }

        MouseArea {
            id: mMouse
            anchors.fill: parent
            enabled: mtb.enabled
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mtb.clicked()
        }
    }

    WidgetGlanceCard {
        anchors.fill: parent
        visible: root.isCompact
        typeId: "tasks"
        tile: true
        tone: root.tone
        transparent: !root.showBackground
        editing: root.editMode
    }
}
