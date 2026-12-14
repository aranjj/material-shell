pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string desktopPath: (Quickshell.env("HOME") || "/home/aran") + "/Desktop"
    readonly property string helper: Qt.resolvedUrl("../scripts/desktop-items.py").toString().replace("file://", "")
    property var entries: []
    property bool ready: false
    property string message: ""
    property var queue: []
    readonly property bool busy: action.running || folderChooser.running

    function scan() { if (!scanner.running) scanner.running = true; }
    function run(actionName, argument, extraArg) {
        const cmd = ["python3", helper, actionName, argument || ""];
        if (extraArg !== undefined && extraArg !== "") cmd.push(extraArg);
        queue = queue.concat([cmd]);
        next();
    }
    function next() {
        if (action.running || queue.length === 0) return;
        action.command = queue[0];
        queue = queue.slice(1);
        action.running = true;
    }
    function pinApp(app) { if (app && app.id) run("pin-app", app.id); }
    function pinFolder() {
        if (folderChooser.running) return;
        ShellState.closePanel();
        folderChooser.running = true;
    }
    function open(path) { run("open", path); }
    function hide(path) { run("hide", path); }
    function trash(path) { run("trash", path); }
    function rename(path, newName) { run("rename", path, newName); }
    function openDesktop() { Quickshell.execDetached(["xdg-open", desktopPath]); }

    Component.onCompleted: if (ConfigService.desktopIconsEnabled) scan()
    Timer { interval: 3000; running: ConfigService.desktopIconsEnabled; repeat: true; onTriggered: root.scan() }
    Process {
        id: scanner
        command: ["python3", root.helper, "scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.entries) {
                        if (JSON.stringify(root.entries) !== JSON.stringify(result.entries)) root.entries = result.entries;
                        root.ready = true;
                    } else if (result.error) root.message = result.error;
                } catch (error) { root.message = "Could not read Desktop"; }
            }
        }
    }
    Process {
        id: action
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.error || result.message) root.message = result.error || result.message;
                } catch (error) { root.message = "Desktop action failed"; }
            }
        }
        onExited: { root.scan(); Qt.callLater(root.next); }
    }
    Process {
        id: folderChooser
        command: ["zenity", "--file-selection", "--directory", "--title=Pin a folder to Desktop"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path) root.run("pin-folder", path);
            }
        }
    }
}
