import QtQuick
import "../theme"

Rectangle {
    id: caret
    width: Theme.dp(2)
    radius: width / 2
    color: Theme.primary
    SequentialAnimation on opacity {
        running: caret.visible
        loops: Animation.Infinite
        PauseAnimation { duration: 500 }
        NumberAnimation { to: 0; duration: 90 }
        PauseAnimation { duration: 320 }
        NumberAnimation { to: 1; duration: 90 }
    }
}
