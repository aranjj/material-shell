pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import "../../../theme"
import "../../../services"

WidgetBase {
    id: root

    readonly property string face: config?.style || "digital"
    readonly property string styleMode: ["analog", "orbit", "index", "bold"].includes(face) ? "analog" : "digital"
    readonly property bool isPreview: instanceId.indexOf("preview_") === 0 || instanceId.indexOf("detail_") === 0
    readonly property bool wantsSeconds: styleMode === "analog" && activeVisible && !fullscreenCovered && !isPreview
    property bool _secAcquired: false

    function _syncSecLease() {
        if (wantsSeconds && !_secAcquired) {
            ClockService.acquireSeconds();
            _secAcquired = true;
        } else if (!wantsSeconds && _secAcquired) {
            ClockService.releaseSeconds();
            _secAcquired = false;
        }
    }

    onWantsSecondsChanged: _syncSecLease()
    Component.onCompleted: _syncSecLease()
    Component.onDestruction: {
        if (_secAcquired) {
            ClockService.releaseSeconds();
            _secAcquired = false;
        }
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone
        padding: Theme.dp(root.isCompact ? 8 : 14)

        ColumnLayout {
            visible: root.styleMode === "digital"
            anchors.fill: parent
            spacing: 0
            Text {
                Layout.fillWidth: true
                text: Qt.formatDate(ClockService.currentDate, root.isCompact ? "ddd" : "ddd, MMM d")
                color: card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(root.isCompact ? 11 : 13)
                font.weight: Font.Medium
                horizontalAlignment: root.isShort ? Text.AlignLeft : Text.AlignHCenter
            }
            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: !root.isShort ? ClockService.localeTimeText.replace(":", "\n") : ClockService.localeTimeText
                color: card.fgColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(root.isShort ? (root.isCompact ? 28 : 38) : 62)
                minimumPixelSize: Theme.dp(18)
                fontSizeMode: Text.Fit
                font.weight: Font.Medium
                font.letterSpacing: -Theme.dp(2)
                font.features: ({ "tnum": 1 })
                horizontalAlignment: root.isShort ? Text.AlignLeft : Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                lineHeight: 0.86
            }
            Text {
                Layout.fillWidth: true
                text: ClockService.amPmText
                color: card.fgMutedColor
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontCaption
                horizontalAlignment: root.isShort ? Text.AlignRight : Text.AlignHCenter
            }
        }

        RowLayout {
            visible: root.styleMode === "analog"
            anchors.fill: parent
            spacing: Theme.spaceSm
            Item {
                id: dialWrap
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: (root.isShort && !root.isCompact) || root.isWide ? height : -1
                Layout.maximumWidth: (root.isShort && !root.isCompact) || root.isWide ? height : Infinity
                Item {
                    id: dial
                    readonly property real side: Math.min(parent.width, parent.height)
                    width: side
                    height: side
                    anchors.centerIn: parent
                    readonly property bool orbit: root.face === "orbit"
                    readonly property bool bold: root.face === "bold"
                    readonly property bool indexed: root.face === "index"
                    readonly property bool flower: root.face === "analog"
                    readonly property color hand: bold ? Theme.onPrimaryContainer : card.fgColor
                    readonly property color highlight: bold ? Theme.primary : card.accentBg

                    // Twelve soft lobes give the face the Pixel flower silhouette.
                    Repeater {
                        model: dial.flower ? 12 : 0
                        delegate: Rectangle {
                            required property int index
                            width: dial.side * 0.34
                            height: width
                            radius: width / 2
                            x: dial.side / 2 + Math.sin(index * Math.PI / 6) * dial.side * 0.32 - width / 2
                            y: dial.side / 2 - Math.cos(index * Math.PI / 6) * dial.side * 0.32 - height / 2
                            color: card.subFillColor
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * (dial.flower ? 0.85 : 1)
                        height: width
                        radius: width * (dial.bold ? 0.31 : 0.5)
                        color: dial.bold ? Theme.primaryContainer : card.subFillColor
                    }
                    Repeater {
                        model: dial.indexed && root.isTall ? 60 : dial.indexed || dial.orbit ? 12 : 0
                        delegate: Item {
                            id: tick
                            required property int index
                            readonly property bool fine: dial.indexed && root.isTall && index % 5 !== 0
                            readonly property bool major: index % (dial.indexed && root.isTall ? 15 : 3) === 0
                            anchors.fill: parent
                            rotation: index * (dial.indexed && root.isTall ? 6 : 30)
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: dial.side * (dial.orbit ? 0.095 : 0.04)
                                width: Math.max(1, dial.side * (dial.orbit ? (tick.major ? 0.066 : 0.032) : tick.fine ? 0.009 : 0.026))
                                height: dial.orbit ? width : dial.side * (tick.fine ? 0.035 : tick.major ? 0.11 : 0.077)
                                radius: width / 2
                                color: tick.major ? dial.highlight : card.fgColor
                                opacity: tick.fine ? 0.42 : 1
                            }
                        }
                    }
                    Repeater {
                        model: dial.flower || dial.bold ? 4 : 0
                        delegate: Text {
                            required property int index
                            text: ["12", "3", "6", "9"][index]
                            x: dial.side / 2 + Math.sin(index * Math.PI / 2) * dial.side * 0.34 - width / 2
                            y: dial.side / 2 - Math.cos(index * Math.PI / 2) * dial.side * 0.34 - height / 2
                            color: dial.bold ? dial.hand : card.fgMutedColor
                            font.family: Theme.fontUi
                            font.pixelSize: dial.side * (dial.bold ? 0.155 : 0.105)
                            font.weight: dial.bold ? Font.Black : Font.DemiBold
                        }
                    }
                    Item {
                        anchors.fill: parent
                        rotation: ClockService.hourAngle
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: dial.side * (dial.bold ? 0.32 : 0.27)
                            width: Math.max(Theme.dp(4), dial.side * (dial.indexed ? 0.039 : dial.bold ? 0.082 : 0.065))
                            height: dial.side * (dial.bold ? 0.2 : 0.28)
                            radius: width / 2
                            color: dial.hand
                        }
                    }
                    Item {
                        anchors.fill: parent
                        rotation: ClockService.minuteAngle
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: dial.side * (dial.bold ? 0.25 : 0.14)
                            width: Math.max(Theme.dp(3), dial.side * (dial.indexed ? 0.024 : 0.045))
                            height: dial.side * (dial.bold ? 0.27 : 0.41)
                            radius: width / 2
                            color: dial.highlight
                        }
                    }
                    Item {
                        visible: !root.isPreview
                        anchors.fill: parent
                        rotation: ClockService.secondAngle
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: dial.side * (dial.orbit ? 0.015 : dial.bold ? 0.23 : 0.09)
                            width: dial.orbit ? dial.side * 0.068 : Math.max(1, dial.side * 0.012)
                            height: dial.orbit ? width : dial.side * (dial.bold ? 0.29 : 0.45)
                            radius: width / 2
                            color: dial.highlight
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(Theme.dp(6), dial.side * (dial.bold ? 0.10 : 0.08))
                        height: width
                        radius: width / 2
                        color: dial.highlight
                        border.width: Theme.dp(2)
                        border.color: dial.bold ? Theme.primaryContainer : card.subFillColor
                    }
                }
            }
            ColumnLayout {
                visible: (root.isShort && !root.isCompact) || root.isWide
                Layout.fillWidth: true
                spacing: Theme.spaceXs
                Text {
                    Layout.fillWidth: true
                    text: ClockService.localeTimeText
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(24)
                    minimumPixelSize: Theme.dp(18)
                    fontSizeMode: Text.HorizontalFit
                    font.weight: Font.Medium
                }
                Text {
                    Layout.fillWidth: true
                    text: Qt.formatDate(ClockService.currentDate, "ddd, MMM d")
                    color: card.fgMutedColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }
}
