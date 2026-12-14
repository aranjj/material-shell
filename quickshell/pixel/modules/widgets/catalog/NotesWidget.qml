pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../../../theme"
import "../../../primitives"

WidgetBase {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property bool isPreview: instanceId === "" || instanceId.indexOf("preview_") === 0 || instanceId.indexOf("detail_") === 0
    readonly property string notePath: isPreview ? "" : (homeDir + "/.local/share/hyprquickshell/notes/" + instanceId + ".md")

    property bool dirty: false
    property string _loadedText: ""
    property string _lastWritten: ""
    property bool _suppressSave: true

    onNotePathChanged: {
        _suppressSave = true;
        dirty = false;
        if (!isPreview && notePath !== "") {
            noteFile.path = notePath;
            noteFile.reload();
        } else {
            noteEdit.text = "Scratchpad note saved automatically to markdown.";
        }
    }

    function _saveNote() {
        if (isPreview || notePath === "") return;
        const payload = noteEdit.text;
        _lastWritten = payload;
        writeProc.command = [
            "python3", "-c",
            "import os,sys; d=os.path.dirname(sys.argv[1]); os.makedirs(d,exist_ok=True); t=sys.argv[1]+'.tmp'; open(t,'w',encoding='utf-8').write(sys.argv[2]); os.replace(t,sys.argv[1])",
            root.notePath,
            payload
        ];
        writeProc.running = false;
        writeProc.running = true;
    }

    Timer {
        id: debounceTimer
        interval: Theme.notesSaveDebounce
        repeat: false
        onTriggered: {
            root.dirty = false;
            root._saveNote();
        }
    }

    Process {
        id: writeProc
        command: ["true"]
        onExited: (code, status) => {
            if (code === 0) console.log("QS_DEBUG [Notes]", "saved=" + root.instanceId);
        }
    }

    FileView {
        id: noteFile
        path: root.notePath
        printErrors: false
        preload: true
        onLoaded: {
            const raw = text();
            if (raw === root._lastWritten) return;
            root._suppressSave = true;
            noteEdit.text = raw;
            root._loadedText = raw;
            root.dirty = false;
            root._suppressSave = false;
        }
        onLoadFailed: err => {
            root._suppressSave = false;
        }
    }

    Component.onDestruction: {
        if (dirty && !isPreview) {
            debounceTimer.stop();
            _saveNote();
        }
    }

    WidgetCard {
        id: card
        visible: !root.isShort
        anchors.fill: parent
        transparent: !root.showBackground
        tone: root.tone

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.spaceSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Rectangle {
                    Layout.preferredWidth: Theme.smallBtnSize
                    Layout.preferredHeight: Theme.smallBtnSize
                    radius: Theme.dp(20)
                    color: card.accentBg

                    Icon {
                        anchors.centerIn: parent
                        name: "edit_note"
                        filled: true
                        size: Theme.iconSm
                        iconColor: card.accentFg
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Notes"
                    color: card.fgColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.dp(16)
                    font.weight: Theme.weightMedium
                    elide: Text.ElideRight
                }

                Text {
                    visible: !root.isPreview
                    text: root.dirty ? "Saving..." : "Saved"
                    color: card.fgMutedColor
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontCaption
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.dp(20)
                color: card.subFillColor

                Flickable {
                    id: noteFlick
                    anchors.fill: parent
                    anchors.margins: Theme.spaceMd
                    clip: true
                    contentWidth: width
                    contentHeight: Math.max(height, noteEdit.paintedHeight)
                    boundsBehavior: Flickable.StopAtBounds

                    TextEdit {
                        cursorDelegate: AccentCaret {}
                        id: noteEdit
                        width: noteFlick.width
                        height: Math.max(noteFlick.height, paintedHeight)
                        color: card.fgColor
                        selectionColor: card.accentBg
                        selectedTextColor: card.accentFg
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        wrapMode: TextEdit.Wrap
                        enabled: !root.isPreview && !root.editMode
                        text: root.isPreview ? "Scratchpad note saved automatically to markdown." : ""

                        onTextChanged: {
                            if (root._suppressSave || root.isPreview) return;
                            root.dirty = true;
                            debounceTimer.restart();
                        }

                        Text {
                            visible: noteEdit.text === "" && !root.isPreview
                            anchors.left: parent.left
                            anchors.top: parent.top
                            text: "Write a plain-text note..."
                            color: card.fgMutedColor
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontLabel
                        }
                    }
                }
            }
        }
    }

    WidgetGlanceCard {
        anchors.fill: parent
        visible: root.isShort
        typeId: "notes"
        tile: root.isCompact
        tone: root.tone
        transparent: !root.showBackground
        noteText: noteEdit.text
        editing: root.editMode
    }
}
