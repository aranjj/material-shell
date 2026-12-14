import QtQuick
import QtQuick.Layouts
import "../theme"
import "../primitives"

RowLayout {
    id: metric
    property string label: ""
    property string value: ""
    property string icon: "memory"
    property real progress: 0
    property color accent: Theme.primary
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: Theme.dp(108)
    spacing: Theme.dp(8)

    Canvas {
        id: gauge
        Layout.preferredWidth: Theme.dp(34)
        Layout.preferredHeight: Theme.dp(34)
        property real level: Math.max(0, Math.min(1, metric.progress))
        property color track: Theme.surfaceContainerHighest
        property color tint: metric.accent
        onLevelChanged: requestPaint()
        onTrackChanged: requestPaint()
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        Behavior on level { NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter } }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const stroke = Theme.dp(3);
            const r = (Math.min(width, height) - stroke) / 2;
            if (r <= 0) return;
            ctx.lineWidth = stroke;
            ctx.lineCap = "round";
            ctx.strokeStyle = track;
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2);
            ctx.stroke();
            if (level > 0) {
                ctx.strokeStyle = tint;
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * level);
                ctx.stroke();
            }
        }
        Icon {
            anchors.centerIn: parent
            name: metric.icon
            size: Theme.dp(16)
            iconColor: metric.accent
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 0
        Text {
            Layout.fillWidth: true
            text: metric.label
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.dp(11)
            elide: Text.ElideRight
        }
        Text {
            Layout.fillWidth: true
            text: metric.value
            color: Theme.onSurface
            font.family: Theme.fontUi
            font.pixelSize: Theme.dp(18)
            font.weight: Theme.weightMedium
            font.features: ({ "tnum": 1 })
            elide: Text.ElideRight
        }
    }
}
