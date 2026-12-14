pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../../../components"
import "../../../services"

WidgetBase {
    id: root

    readonly property bool isPreview: instanceId.indexOf("preview_") === 0 || instanceId.indexOf("detail_") === 0
    readonly property bool wantsPoll: activeVisible && !fullscreenCovered && !isPreview && MediaService.hasPlayer
    property bool _acquired: false

    function _syncLease() {
        if (wantsPoll && !_acquired) {
            MediaService.acquirePosition();
            _acquired = true;
        } else if (!wantsPoll && _acquired) {
            MediaService.releasePosition();
            _acquired = false;
        }
    }

    onWantsPollChanged: _syncLease()
    Component.onCompleted: _syncLease()
    Component.onDestruction: {
        if (_acquired) MediaService.releasePosition();
    }

    MediaCard {
        anchors.fill: parent
        widgetSizeClass: root.sizeClass
        tone: root.tone
        transparent: !root.showBackground
        interactive: !root.editMode && !root.isPreview
        animatePlayback: root.activeVisible && !root.fullscreenCovered && !root.isPreview
        openOnBody: true
    }
}
