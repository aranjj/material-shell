import QtQuick
import "../../theme"

Item {
    id: root

    property var instanceData: ({})
    property bool editMode: false
    property bool fullscreenCovered: false
    property bool activeVisible: true

    readonly property var spec: WidgetRegistry.specFor(instanceData ? instanceData.type : "")

    Loader {
        id: widgetLoader
        anchors.fill: parent
        active: root.activeVisible && Boolean(root.spec) && root.spec.componentUrl !== ""
        source: root.spec ? root.spec.componentUrl : ""

        Binding { target: widgetLoader.item; property: "instanceId"; value: (root.instanceData && root.instanceData.id) ? root.instanceData.id : ""; when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "size"; value: (root.instanceData && root.instanceData.size) ? root.instanceData.size : [2, 1]; when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "tone"; value: (root.instanceData && root.instanceData.tone) ? root.instanceData.tone : "neutral"; when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "config"; value: (root.instanceData && root.instanceData.config) ? root.instanceData.config : ({}); when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "editMode"; value: root.editMode; when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "fullscreenCovered"; value: root.fullscreenCovered; when: Boolean(widgetLoader.item) }
        Binding { target: widgetLoader.item; property: "activeVisible"; value: root.activeVisible; when: Boolean(widgetLoader.item) }

        Connections {
            target: widgetLoader.item
            ignoreUnknownSignals: true

            function onConfigUpdated(key, value) {
                if (root.instanceData && root.instanceData.id) {
                    WidgetsService.setConfig(root.instanceData.id, key, value);
                }
            }
        }
    }
}
