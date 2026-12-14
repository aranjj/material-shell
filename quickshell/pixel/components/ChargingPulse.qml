pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Wayland
import "../theme"
import "../services"
import "../primitives"

PanelWindow {
    id: root
    // Arm only after a stable battery reading. Reloads and charging limits
    // must not look like a new power connection.
    readonly property bool externalPower: !UPower.onBattery
    property bool armed: false
    property real phase: 0
    Timer {
        running: BatteryService.present && !root.externalPower
        interval: 750
        onTriggered: root.armed = true
    }
    onExternalPowerChanged: {
        if (externalPower && armed && BatteryService.present)
            pulse.restart();
        if (!externalPower)
            pulse.stop();
        armed = false;
    }
    Connections {
        target: BatteryService
        function onPresentChanged() {
            if (!BatteryService.present) {
                root.armed = false;
                pulse.stop();
            }
        }
    }

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0] || null
    visible: pulse.running
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "pixel-charging"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    margins.bottom: Theme.assistantBottomMargin
    implicitWidth: Theme.dp(380)
    implicitHeight: Theme.dp(192)

    NumberAnimation {
        id: pulse
        target: root
        property: "phase"
        from: 0
        to: 1
        duration: 2200
    }

    Repeater {
        model: 2
        Rectangle {
            required property int index
            readonly property real progress: Math.min(1, Math.max(0, (root.phase - index * 0.08) * 2))
            anchors.centerIn: parent
            width: badge.width + Theme.dp(130) * (1 - Math.pow(1 - progress, 3))
            height: badge.height + width - badge.width
            radius: height / 2
            color: Theme.primary
            opacity: 0.22 * Math.sin(Math.PI * Math.sqrt(progress))
        }
    }

    Rectangle {
        id: badge
        anchors.centerIn: parent
        height: Theme.dp(56)
        width: content.width + Theme.dp(28)
        radius: height / 2
        color: Theme.primaryContainer
        opacity: Math.max(0, Math.min(1, root.phase * 18, (1 - root.phase) * 10))
        scale: 1 - 0.32 * Math.pow(1 - Math.min(1, root.phase * 7), 3) - 0.08 * Math.pow(Math.max(0, root.phase * 10 - 9), 2)

        Row {
            id: content
            anchors.left: parent.left
            anchors.leftMargin: Theme.dp(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(10)
            Rectangle {
                width: Theme.dp(40)
                height: width
                radius: width / 2
                color: Theme.primary
                Icon {
                    anchors.centerIn: parent
                    name: "bolt"
                    filled: true
                    size: Theme.dp(26)
                    iconColor: Theme.onPrimary
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: BatteryService.percentage + "%"
                color: Theme.onPrimaryContainer
                font.family: Theme.fontUi
                font.pixelSize: Theme.dp(20)
                font.weight: Font.DemiBold
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: BatteryService.fullyCharged ? "Full" : BatteryService.charging ? "Charging" : "Plugged in"
                color: Theme.onPrimaryContainer
                font.family: Theme.fontUi
                font.pixelSize: Theme.fontBody
            }
        }
    }
}
