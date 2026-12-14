import QtQuick
import "../theme"

Text {
    id: root

    property string name: ""
    property bool filled: false
    property int size: Theme.iconMd
    property int weight: Theme.weightRegular
    property color iconColor: Theme.onSurface

    readonly property int numericWeight: weight === Theme.weightMedium ? 500 : 400

    text: name
    color: iconColor
    font.family: Theme.fontIcon
    font.pixelSize: size
    font.weight: weight
    font.variableAxes: ({
        "FILL": filled ? 1 : 0,
        "wght": numericWeight,
        "GRAD": 0,
        "opsz": size
    })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
