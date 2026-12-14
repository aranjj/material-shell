import QtQuick
import "../theme"

NumberAnimation {
    required property bool opening
    duration: opening ? Theme.durationPanel : Theme.durationPanelExit
    easing.type: Easing.BezierSpline
    easing.bezierCurve: opening ? [0.05, 0.7, 0.1, 1, 1, 1] : [0.3, 0, 0.8, 0.15, 1, 1]
}
