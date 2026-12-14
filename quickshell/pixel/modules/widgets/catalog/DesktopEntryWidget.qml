pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../../../services"
import "../../../theme"

WidgetBase {
    id: root

    readonly property bool wallpaperIsDarkHere: Theme.hasGlanceLuminance ? Theme.glanceIsDark : Theme.wallpaperIsDark
    readonly property color adaptiveInk: (wallpaperIsDarkHere === Theme.isDark) ? Theme.onSurface : Theme.surface

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusWindow
        color: pointer.containsMouse ? Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.45) : Theme.colorTransparent
        Behavior on color { ColorAnimation { duration: Theme.durationState } }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spaceSm
        spacing: Theme.spaceXs
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Theme.dp(48)
            Layout.preferredHeight: Theme.dp(48)
            Image {
                anchors.centerIn: parent
                width: Theme.dp(46)
                height: Theme.dp(46)
                source: root.config.icon && root.config.icon.startsWith("/") ? "file://" + root.config.icon : Quickshell.iconPath(root.config.icon || "text-x-generic", true)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: root.config.name || "Desktop item"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignTop
            color: root.adaptiveInk
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
            font.weight: Theme.weightMedium
            style: Text.Outline
            styleColor: root.wallpaperIsDarkHere ? Qt.rgba(0, 0, 0, 0.55) : Qt.rgba(1, 1, 1, 0.45)
            maximumLineCount: 2
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            elide: Text.ElideRight
        }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: !root.editMode
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }
}
