import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

Scope {
    id: root

    component CornerOverlay: PanelWindow {
        id: cWin
        property int cornerType: 0 // 0=TL, 1=TR, 2=BL, 3=BR
        property bool fullscreen: false

        visible: ConfigService.screenCornersEnabled && !fullscreen
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "pixel-screen-corners"
        WlrLayershell.layer: WlrLayer.Overlay
        color: Theme.colorTransparent
        mask: Region {}

        readonly property bool isTop: cornerType === 0 || cornerType === 1
        readonly property bool isLeft: cornerType === 0 || cornerType === 2

        anchors {
            top: isTop
            bottom: !isTop
            left: isLeft
            right: !isLeft
        }

        implicitWidth: Theme.screenCornerRadius
        implicitHeight: Theme.screenCornerRadius

        Canvas {
            id: cCanvas
            anchors.fill: parent
            readonly property int sz: Theme.screenCornerRadius
            readonly property color col: Theme.screenCornerColor

            onSzChanged: requestPaint()
            onColChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const r = width;
                ctx.save();
                ctx.fillStyle = col.toString();
                ctx.beginPath();
                if (cWin.cornerType === 0) { // Top-Left
                    ctx.moveTo(0, 0);
                    ctx.lineTo(r, 0);
                    ctx.arc(r, r, r, -Math.PI / 2, Math.PI, true);
                    ctx.closePath();
                } else if (cWin.cornerType === 1) { // Top-Right
                    ctx.moveTo(r, 0);
                    ctx.lineTo(r, r);
                    ctx.arc(0, r, r, 0, -Math.PI / 2, true);
                    ctx.closePath();
                } else if (cWin.cornerType === 2) { // Bottom-Left
                    ctx.moveTo(0, r);
                    ctx.lineTo(0, 0);
                    ctx.arc(r, 0, r, Math.PI, Math.PI / 2, true);
                    ctx.closePath();
                } else { // Bottom-Right
                    ctx.moveTo(r, r);
                    ctx.lineTo(0, r);
                    ctx.arc(0, 0, r, Math.PI / 2, 0, true);
                    ctx.closePath();
                }
                ctx.fill();
                ctx.restore();
            }
        }
    }

    Variants {
        model: ConfigService.screenCornersEnabled ? Quickshell.screens : []

        Scope {
            id: monScope
            required property var modelData

            readonly property bool isFullscreen: {
                if (!modelData) return false;
                const wss = Hyprland.workspaces ? Hyprland.workspaces.values : [];
                for (let i = 0; i < wss.length; i++) {
                    const ws = wss[i];
                    if (ws && ws.active && ws.monitor && ws.monitor.name === modelData.name) {
                        return Boolean(ws.hasFullscreen);
                    }
                }
                return false;
            }

            CornerOverlay { screen: monScope.modelData; cornerType: 0; fullscreen: monScope.isFullscreen }
            CornerOverlay { screen: monScope.modelData; cornerType: 1; fullscreen: monScope.isFullscreen }
            CornerOverlay { screen: monScope.modelData; cornerType: 2; fullscreen: monScope.isFullscreen }
            CornerOverlay { screen: monScope.modelData; cornerType: 3; fullscreen: monScope.isFullscreen }
        }
    }
}
