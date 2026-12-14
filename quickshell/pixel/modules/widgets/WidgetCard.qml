pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Rectangle {
    id: root

    property string tone: "neutral"
    property bool transparent: false
    property int padding: height < Theme.dp(120) ? Theme.dp(10) : (height < Theme.dp(200) ? Theme.dp(12) : Theme.dp(16))
    default property alias content: body.data

    // Blend the Matugen tone before applying transparency to the surface alone.
    function blend(base, tint, amount) {
        return Qt.rgba(base.r * (1 - amount) + tint.r * amount,
                       base.g * (1 - amount) + tint.g * amount,
                       base.b * (1 - amount) + tint.b * amount, 1);
    }

    readonly property color tonalColor: tone === "secondary" ? Theme.secondaryContainer : tone === "tertiary" ? Theme.tertiaryContainer : Theme.primaryContainer
    readonly property color fillColor: transparent ? Theme.colorTransparent
        : Theme.widgetSurface(blend(Theme.surfaceContainerHigh, tonalColor,
                tone === "neutral" ? 0.0 : (Theme.isDark ? 0.54 : 0.72)))
    function luminance(c) {
        function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }
        return linear(c.r) * 0.2126 + linear(c.g) * 0.7152 + linear(c.b) * 0.0722;
    }
    function contrast(a, b) {
        const x = luminance(a), y = luminance(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    function readable(preferred, background) {
        if (contrast(preferred, background) >= 4.5) return preferred;
        return contrast(Theme.onSurface, background) >= contrast(Theme.surface, background) ? Theme.onSurface : Theme.surface;
    }
    readonly property color fgColor: transparent ? Theme.onSurface : readable(Theme.onSurface, color)
    readonly property color fgMutedColor: !transparent && contrast(Theme.onSurfaceVariant, subFillColor) >= 4.5
        && contrast(Theme.onSurfaceVariant, color) >= 4.5 ? Theme.onSurfaceVariant : fgColor
    readonly property color accentBg: Theme.primary
    readonly property color accentFg: readable(Theme.onPrimary, accentBg)
    readonly property color subFillColor: {
        const base = blend(transparent ? Theme.surfaceContainerHigh : color, fgColor, Theme.isDark ? 0.07 : 0.05);
        return transparent ? base : Theme.widgetSurface(base);
    }

    radius: transparent ? 0 : Math.min(Theme.dp(28), Math.min(width, height) * 0.28)
    color: fillColor
    border.width: transparent ? 0 : Theme.borderOutline
    border.color: Theme.widgetGlassEdge
    clip: true

    Behavior on color {
        ColorAnimation {
            duration: Theme.durationState
            easing.type: Theme.easingEnter
        }
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
