pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Item {
    id: root

    property var size: [2, 2]

    // Infer spans from rendered geometry. Nearest-cell rounding tolerates
    // the desktop's 0–5% column stretch without changing the layout tier.
    readonly property int columnSpan: Math.max(1, Math.round((width + Theme.widgetCellGap) / (Theme.widgetCellWidth + Theme.widgetCellGap)))
    readonly property int rowSpan: Math.max(1, Math.round((height + Theme.widgetCellGap) / (Theme.widgetCellHeight + Theme.widgetCellGap)))
    readonly property string sizeClass: rowSpan === 1 ? (columnSpan === 1 ? "tile" : "row")
        : (columnSpan <= 2 && rowSpan === 2 ? "card" : "full")
    readonly property bool isCompact: sizeClass === "tile"
    readonly property bool isWide: columnSpan >= 3
    readonly property bool isShort: rowSpan === 1
    readonly property bool isTall: rowSpan >= 2
    readonly property int heroSize: Theme.dp(rowSpan >= 2 ? 36 : (columnSpan >= 2 ? 28 : 22))

    property bool editMode: false
    property var config: ({})
    readonly property bool showBackground: !config || config.background !== false
    property string instanceId: ""
    property string tone: "neutral"
    property bool fullscreenCovered: false
    property bool activeVisible: true

    signal configUpdated(string key, var value)
    signal requestAction(string name)

    clip: true
}
