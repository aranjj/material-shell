pragma ComponentBehavior: Bound
import QtQuick
import "WidgetSizing.js" as Sizing

QtObject {
    id: spec

    property string widgetId: ""
    property string name: ""
    property string description: ""
    property string category: "General"
    property string icon: "widgets"
    property var footprints: ["Card"]
    property string defaultFootprint: "Card"
    readonly property var sizes: footprints.map(name => Sizing.footprints[name])
    readonly property var defaultSize: Sizing.footprints[defaultFootprint]
    property var configSchema: []
    property bool hasPillSummary: false
    property string componentFile: ""

    function sizeKey(sz) {
        if (!Array.isArray(sz) || sz.length < 2) return "2x2";
        return sz[0] + "x" + sz[1];
    }

    function sizeClassFor(sz) {
        const w = (Array.isArray(sz) && sz.length >= 1) ? (parseInt(sz[0]) || 2) : 2;
        const h = (Array.isArray(sz) && sz.length >= 2) ? (parseInt(sz[1]) || 1) : 1;
        if (w <= 2 && h === 1) return "compact";
        if (w <= 2 && h === 2) return "medium";
        if (w <= 2 && h >= 3) return "tall";
        if (w >= 3 && h === 1) return "wide";
        return "large";
    }

    function clampSize(sz, allowedSizes, maxCols) {
        const allowed = (allowedSizes || []).filter(size => !maxCols || size[0] <= maxCols);
        return Sizing.nearest(sz, allowed, false);
    }
}
