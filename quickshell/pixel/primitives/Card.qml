import QtQuick
import "../theme"

Rectangle {
    id: root

    property color surfaceColor: Theme.glassSurfaceContainer
    property int padding: Theme.spaceLg
    default property alias content: body.data

    implicitWidth: (body.children.length === 1 && body.children[0].implicitWidth > 0 ? body.children[0].implicitWidth : body.childrenRect.width) + padding * 2
    implicitHeight: (body.children.length === 1 && body.children[0].implicitHeight > 0 ? body.children[0].implicitHeight : body.childrenRect.height) + padding * 2
    radius: Theme.radiusCard
    color: surfaceColor
    border.width: Theme.borderNone
    border.color: Theme.glassBorder

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
