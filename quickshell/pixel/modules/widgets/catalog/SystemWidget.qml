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
    readonly property bool wantsPoll: activeVisible && !fullscreenCovered && !isPreview
    property bool acquired: false
    readonly property string layoutMode: columnSpan === 1 ? "tile" : rowSpan === 1 ? "bar" : columnSpan < 4 ? "card" : rowSpan > 2 ? "large" : "banner"
    readonly property string memoryText: SystemInfoService.ramPercent + "%"
    readonly property string memoryDetail: SystemInfoService.memTotalGb > 0 ? SystemInfoService.memUsedGb.toFixed(1) + " / " + SystemInfoService.memTotalGb.toFixed(1) + " GB" : "In use"
    readonly property string temperatureText: SystemInfoService.tempC > 0 ? SystemInfoService.tempC + "°" : "—"
    readonly property string gpuText: SystemInfoService.gpuFreqMhz > 0 ? SystemInfoService.gpuFreqMhz + " MHz" : "—"

    function syncLease() {
        if (wantsPoll && !acquired) { SystemInfoService.acquireTelemetry(); acquired = true; }
        else if (!wantsPoll && acquired) { SystemInfoService.releaseTelemetry(); acquired = false; }
    }
    onWantsPollChanged: syncLease()
    Component.onCompleted: syncLease()
    Component.onDestruction: { if (acquired) SystemInfoService.releaseTelemetry(); }

    component UsageRing: Item {
        id: meter
        property real value: 0
        property int valueSize: Theme.dp(28)
        property color ink: Theme.onSurface
        property color accent: Theme.primary
        property color track: Theme.surfaceContainerHighest
        Canvas {
            id: ring
            anchors.fill: parent
            property real amount: meter.value
            property color activeColor: meter.accent
            property color inactiveColor: meter.track
            onAmountChanged: requestPaint()
            onActiveColorChanged: requestPaint()
            onInactiveColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const stroke = Math.max(5, Math.round(width * 0.09));
                const radius = Math.max(0, Math.min(width, height) / 2 - stroke / 2 - 1);
                ctx.lineWidth = stroke;
                ctx.lineCap = "round";
                ctx.strokeStyle = inactiveColor.toString();
                ctx.beginPath(); ctx.arc(width / 2, height / 2, radius, 0, Math.PI * 2); ctx.stroke();
                if (amount > 0) {
                    ctx.strokeStyle = activeColor.toString();
                    ctx.beginPath(); ctx.arc(width / 2, height / 2, radius, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(100, amount) / 100); ctx.stroke();
                }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: -Theme.dp(2)
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(meter.value) + "%"; color: meter.ink; font.family: Theme.fontUi; font.pixelSize: meter.valueSize; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU"; color: meter.ink; opacity: 0.78; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
        }
    }

    component MetricRow: Rectangle {
        id: metric
        property string glyph: "memory"
        property string title: "Memory"
        property string value: "0%"
        property string detail: ""
        property color fill: Theme.surfaceContainerHighest
        property color ink: Theme.onSurface
        property color muted: Theme.onSurfaceVariant
        property color accent: Theme.primary
        property color iconInk: Theme.onPrimary
        radius: Theme.dp(18)
        color: fill
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.dp(9)
            anchors.rightMargin: Theme.dp(9)
            spacing: Theme.dp(7)
            Rectangle {
                Layout.preferredWidth: Theme.dp(28)
                Layout.preferredHeight: Theme.dp(28)
                radius: Theme.dp(10)
                color: metric.accent
                Icon { anchors.centerIn: parent; name: metric.glyph; size: Theme.dp(17); iconColor: metric.iconInk }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0
                Text { Layout.fillWidth: true; text: metric.title; color: metric.ink; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium; elide: Text.ElideRight }
                Text { visible: metric.detail !== ""; Layout.fillWidth: true; text: metric.detail; color: metric.muted; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); elide: Text.ElideRight }
            }
            Text { text: metric.value; color: metric.ink; font.family: Theme.fontUi; font.pixelSize: Theme.dp(16); font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
        }
    }

    WidgetCard {
        id: card
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone

        ColumnLayout {
            visible: root.layoutMode === "tile"
            anchors.fill: parent
            spacing: Theme.dp(2)
            UsageRing { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: Theme.dp(57); Layout.preferredHeight: Theme.dp(57); value: SystemInfoService.cpuPercent; valueSize: Theme.dp(16); ink: card.fgColor; accent: card.accentBg; track: card.subFillColor }
            Text { Layout.fillWidth: true; text: "SYSTEM"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); font.weight: Font.Bold; horizontalAlignment: Text.AlignHCenter }
        }

        RowLayout {
            visible: root.layoutMode === "bar"
            anchors.fill: parent
            spacing: Theme.spaceSm
            UsageRing { Layout.preferredWidth: Theme.dp(62); Layout.preferredHeight: Theme.dp(62); value: SystemInfoService.cpuPercent; valueSize: Theme.dp(19); ink: card.fgColor; accent: card.accentBg; track: card.subFillColor }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Theme.dp(2)
                Text { Layout.fillWidth: true; text: "SYSTEM"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); font.weight: Font.Bold }
                Text { Layout.fillWidth: true; text: "Memory " + root.memoryText; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; text: "CPU · " + root.temperatureText; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
            }
        }

        ColumnLayout {
            visible: root.layoutMode === "card"
            anchors.fill: parent
            spacing: Theme.dp(7)
            RowLayout {
                Layout.fillWidth: true
                Icon { name: "monitor_heart"; size: Theme.iconSm; iconColor: card.accentBg }
                Text { Layout.fillWidth: true; text: "System"; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold }
                Text { text: "LIVE"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); font.weight: Font.Bold }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.dp(8)
                UsageRing { Layout.preferredWidth: Theme.dp(82); Layout.preferredHeight: Theme.dp(82); value: SystemInfoService.cpuPercent; valueSize: Theme.dp(25); ink: card.fgColor; accent: card.accentBg; track: card.subFillColor }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.dp(3)
                    Text { text: "MEMORY"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); font.weight: Font.Bold }
                    Text { text: root.memoryText; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(25); font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                    Text { Layout.fillWidth: true; text: root.memoryDetail; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); elide: Text.ElideRight }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.dp(30)
                radius: Theme.dp(15)
                color: card.subFillColor
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.dp(10)
                    anchors.rightMargin: Theme.dp(10)
                    Icon { name: "device_thermostat"; size: Theme.dp(15); iconColor: card.accentBg }
                    Text { text: root.temperatureText; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
                    Item { Layout.fillWidth: true }
                    Icon { name: "speed"; size: Theme.dp(15); iconColor: card.accentBg }
                    Text { text: root.gpuText; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
                }
            }
        }

        ColumnLayout {
            visible: root.layoutMode === "banner"
            anchors.fill: parent
            spacing: Theme.dp(8)
            RowLayout {
                Layout.fillWidth: true
                Icon { name: "monitor_heart"; size: Theme.iconSm; iconColor: card.accentBg }
                Text { Layout.fillWidth: true; text: "System overview"; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold }
                Text { text: "LIVE"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(10); font.weight: Font.Bold }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spaceSm
                UsageRing { Layout.preferredWidth: Theme.dp(120); Layout.preferredHeight: Theme.dp(120); value: SystemInfoService.cpuPercent; valueSize: Theme.dp(36); ink: card.fgColor; accent: card.accentBg; track: card.subFillColor }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Theme.dp(5)
                    MetricRow { Layout.fillWidth: true; Layout.fillHeight: true; glyph: "memory"; title: "Memory"; value: root.memoryText; detail: root.memoryDetail; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
                    MetricRow { Layout.fillWidth: true; Layout.fillHeight: true; glyph: "device_thermostat"; title: "CPU temp"; value: root.temperatureText; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
                    MetricRow { Layout.fillWidth: true; Layout.fillHeight: true; glyph: "speed"; title: "GPU clock"; value: root.gpuText; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
                }
            }
        }

        ColumnLayout {
            visible: root.layoutMode === "large"
            anchors.fill: parent
            spacing: Theme.dp(6)
            RowLayout {
                Layout.fillWidth: true
                Icon { name: "monitor_heart"; size: Theme.iconMd; iconColor: card.accentBg }
                Text { Layout.fillWidth: true; text: "System overview"; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
                Text { text: "LIVE"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Bold }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.dp(136)
                spacing: Theme.spaceMd
                UsageRing { Layout.preferredWidth: Theme.dp(130); Layout.preferredHeight: Theme.dp(130); value: SystemInfoService.cpuPercent; valueSize: Theme.dp(38); ink: card.fgColor; accent: card.accentBg; track: card.subFillColor }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.dp(5)
                    Text { text: "PROCESSOR"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; font.weight: Font.Bold }
                    Text { Layout.fillWidth: true; text: SystemInfoService.cpuModel || "CPU activity"; color: card.fgColor; font.family: Theme.fontUi; font.pixelSize: Theme.dp(17); font.weight: Font.Medium; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight }
                    Text { text: root.temperatureText + "  ·  Current temperature"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption }
                }
            }
            MetricRow { Layout.fillWidth: true; Layout.preferredHeight: Theme.dp(48); glyph: "memory"; title: "Memory"; value: root.memoryText; detail: root.memoryDetail; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
            MetricRow { Layout.fillWidth: true; Layout.preferredHeight: Theme.dp(48); glyph: "device_thermostat"; title: "CPU temperature"; value: root.temperatureText; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
            MetricRow { Layout.fillWidth: true; Layout.preferredHeight: Theme.dp(48); glyph: "speed"; title: "GPU clock"; value: root.gpuText; fill: card.subFillColor; ink: card.fgColor; muted: card.fgMutedColor; accent: card.accentBg; iconInk: card.accentFg }
            Text { Layout.fillWidth: true; text: SystemInfoService.uptimeText ? "Uptime · " + SystemInfoService.uptimeText : "Live device activity"; color: card.fgMutedColor; font.family: Theme.fontUi; font.pixelSize: Theme.fontCaption; elide: Text.ElideRight }
        }
    }
}
