import QtQuick
import "../theme"

Canvas {
    id: root

    property color logoColor: Theme.primary

    implicitWidth: Theme.iconSm
    implicitHeight: Theme.iconSm
    renderStrategy: Canvas.Cooperative

    onLogoColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        if (w <= 0 || h <= 0) return;

        ctx.reset();
        ctx.clearRect(0, 0, w, h);

        // Stylized Hyprland droplet + inner wave swirl
        ctx.fillStyle = root.logoColor;
        ctx.beginPath();
        ctx.moveTo(w * 0.68, h * 0.06);
        ctx.bezierCurveTo(w * 0.72, h * 0.24, w * 0.90, h * 0.42, w * 0.90, h * 0.62);
        ctx.bezierCurveTo(w * 0.90, h * 0.83, w * 0.72, h * 0.94, w * 0.50, h * 0.94);
        ctx.bezierCurveTo(w * 0.27, h * 0.94, w * 0.12, h * 0.81, w * 0.12, h * 0.60);
        ctx.bezierCurveTo(w * 0.12, h * 0.36, w * 0.38, h * 0.22, w * 0.68, h * 0.06);
        ctx.closePath();
        ctx.fill();

        // Carve negative-space double wave swirl inside droplet
        ctx.globalCompositeOperation = "destination-out";
        ctx.strokeStyle = root.logoColor;
        ctx.lineCap = "round";
        ctx.lineWidth = Math.max(1.4, w * 0.11);

        ctx.beginPath();
        ctx.moveTo(w * 0.30, h * 0.68);
        ctx.bezierCurveTo(w * 0.36, h * 0.48, w * 0.50, h * 0.46, w * 0.52, h * 0.60);
        ctx.bezierCurveTo(w * 0.54, h * 0.74, w * 0.68, h * 0.72, w * 0.74, h * 0.52);
        ctx.stroke();

        ctx.globalCompositeOperation = "source-over";
    }
}
