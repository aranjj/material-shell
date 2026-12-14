import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../primitives"
import "../services"

Rectangle {
    id: root
    property string kind: AssistantService.backend
    implicitHeight: content.implicitHeight + Theme.spaceLg * 2
    radius: Theme.radiusCard
    color: Theme.surfaceContainerHigh
    onVisibleChanged: if (visible) {
        kind = AssistantService.backend;
        url.text = AssistantService.endpoint;
        model.text = AssistantService.modelName;
        secret.text = "";
    }
    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.spaceLg
        spacing: Theme.spaceSm
        Flow {
            Layout.fillWidth: true
            spacing: Theme.spaceXs
            Repeater {
                model: [{id:"codex",label:"Codex account"},{id:"ollama",label:"Ollama"},{id:"local",label:"Local API"},{id:"cloud",label:"Cloud API"}]
                delegate: Chip {
                    required property var modelData
                    label: modelData.label
                    selected: root.kind === modelData.id
                    onClicked: {
                        root.kind = modelData.id;
                        url.text = modelData.id === "ollama" ? "http://localhost:11434" : modelData.id === "local" ? "http://localhost:1234/v1" : modelData.id === "cloud" ? "https://api.openai.com/v1" : "";
                        model.text = "";
                        secret.text = "";
                    }
                }
            }
        }
        TextField {
            id: url
            visible: root.kind !== "codex"
            Layout.fillWidth: true
            placeholderText: "API base URL"
            color: Theme.onSurface
            placeholderTextColor: Theme.onSurfaceVariant
            background: Rectangle { radius: Theme.radiusChip; color: Theme.surfaceContainerHighest }
        }
        TextField {
            id: model
            Layout.fillWidth: true
            placeholderText: root.kind === "codex" ? "Model (blank uses Codex default)" : "Model ID"
            color: Theme.onSurface
            placeholderTextColor: Theme.onSurfaceVariant
            background: Rectangle { radius: Theme.radiusChip; color: Theme.surfaceContainerHighest }
        }
        TextField {
            id: secret
            visible: root.kind !== "codex"
            Layout.fillWidth: true
            echoMode: TextInput.Password
            placeholderText: AssistantService.hasKey ? "Key saved · leave blank to keep" : "API key (optional for local servers)"
            color: Theme.onSurface
            placeholderTextColor: Theme.onSurfaceVariant
            background: Rectangle { radius: Theme.radiusChip; color: Theme.surfaceContainerHighest }
        }
        RowLayout {
            Pill { label: "Save"; icon: "save"; enabled: !AssistantService.isThinking; onClicked: { AssistantService.saveConnection(root.kind, url.text, model.text, secret.text, false); secret.text = ""; } }
            Pill { label: "Save & check"; icon: "link"; enabled: !AssistantService.isThinking; onClicked: AssistantService.saveConnection(root.kind, url.text, model.text, secret.text, false) }
            Pill { visible: AssistantService.hasKey && root.kind !== "codex"; icon: "key_off"; onClicked: AssistantService.saveConnection(root.kind, url.text, model.text, "", true) }
        }
        Text {
            Layout.fillWidth: true
            text: AssistantService.connectionStatus
            wrapMode: Text.Wrap
            color: Theme.onSurfaceVariant
            font.family: Theme.fontUi
            font.pixelSize: Theme.fontCaption
        }
    }
}
