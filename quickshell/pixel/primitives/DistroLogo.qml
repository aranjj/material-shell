import QtQuick
import "../theme"

Canvas {
    id: root

    property color logoColor: Theme.primary
    property bool compact: false

    implicitWidth: Theme.iconMd
    implicitHeight: Theme.iconMd
    renderStrategy: Canvas.Cooperative

    onLogoColorChanged: requestPaint()
    onCompactChanged: requestPaint()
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

        if (root.compact) {
            // Optical-size menu mark: rounded strokes and legible satellite dots.
            const unit = Math.min(w, h) / 24;
            ctx.save();
            ctx.translate((w - 24 * unit) / 2, (h - 24 * unit) / 2);
            ctx.scale(unit, unit);
            ctx.strokeStyle = root.logoColor;
            ctx.fillStyle = root.logoColor;
            ctx.lineWidth = 3;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.beginPath();
            ctx.moveTo(15, 5);
            ctx.lineTo(8, 5);
            ctx.lineTo(4, 12);
            ctx.lineTo(8, 19);
            ctx.lineTo(19, 19);
            ctx.stroke();
            for (const dot of [[19, 5, 1.1], [17.5, 10, 1.5], [21, 14.5, 1.9]]) {
                ctx.beginPath();
                ctx.arc(dot[0], dot[1], dot[2], 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.restore();
            return;
        }

        // CachyOS silhouette, fitted to a balanced square with optical padding.
        ctx.fillStyle = root.logoColor;
        ctx.save();
        ctx.translate(w * 0.06, h * 0.16);
        ctx.scale(w * 0.88 / 415.1, h * 0.68 / 313.35);
        ctx.translate(-244.27, -141.55);
        ctx.beginPath();
        ctx.moveTo(332.76, 141.55);
        ctx.lineTo(527.16, 141.55);
        ctx.lineTo(479.96, 224.09);
        ctx.lineTo(378.84, 224.09);
        ctx.lineTo(336.71, 297.07);
        ctx.lineTo(379.43, 371.06);
        ctx.lineTo(576.67, 371.06);
        ctx.lineTo(528.27, 454.90);
        ctx.lineTo(336.70, 454.90);
        ctx.lineTo(244.27, 294.81);
        ctx.closePath();
        ctx.fill();
        const nodes = [[578.63, 179.50, 12.44],
                       [546.04, 272.72, 24.16],
                       [627.53, 339.70, 31.82]];
        for (const node of nodes) {
            ctx.beginPath();
            ctx.arc(node[0], node[1], node[2], 0, Math.PI * 2);
            ctx.fill();
        }
        ctx.restore();
    }
}
