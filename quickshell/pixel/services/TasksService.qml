pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string tasksPath: homeDir + "/.local/share/hyprquickshell/tasks.json"

    property var tasks: [] // [{ id, text, done, createdAt }]
    property string _lastWritten: ""
    property string _pendingPayload: ""
    property bool _writeQueued: false

    readonly property int openCount: {
        let count = 0;
        const list = tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && !list[i].done) count += 1;
        }
        return count;
    }

    function _makeId() {
        return "t_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000);
    }

    function addTask(text) {
        const clean = (text || "").trim();
        if (clean === "") return "";
        const id = _makeId();
        const next = (tasks || []).slice();
        next.unshift({
            id: id,
            text: clean,
            done: false,
            createdAt: Date.now()
        });
        tasks = next;
        _scheduleSave();
        console.log("QS_DEBUG [Tasks]", "added=" + id, "open=" + openCount);
        return id;
    }

    function toggleTask(id) {
        const next = (tasks || []).map(t => {
            if (!t || t.id !== id) return t;
            return { id: t.id, text: t.text, done: !t.done, createdAt: t.createdAt || 0 };
        });
        tasks = next;
        _scheduleSave();
        console.log("QS_DEBUG [Tasks]", "toggled=" + id, "open=" + openCount);
    }

    function removeTask(id) {
        tasks = (tasks || []).filter(t => t && t.id !== id);
        _scheduleSave();
        console.log("QS_DEBUG [Tasks]", "removed=" + id);
    }

    function moveTask(fromIdx, toIdx) {
        const next = (tasks || []).slice();
        if (fromIdx < 0 || fromIdx >= next.length || toIdx < 0 || toIdx >= next.length || fromIdx === toIdx) return;
        const item = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, item);
        tasks = next;
        _scheduleSave();
    }

    function clearCompleted() {
        tasks = (tasks || []).filter(t => t && !t.done);
        _scheduleSave();
    }

    function _scheduleSave() {
        _pendingPayload = JSON.stringify({ version: 1, tasks: tasks || [] }, null, 2) + "\n";
        saveTimer.restart();
    }

    function _performWrite() {
        if (_pendingPayload === "") return;
        if (writeProc.running) {
            _writeQueued = true;
            return;
        }
        _writeQueued = false;
        const payload = _pendingPayload;
        _lastWritten = payload;
        writeProc.command = [
            "python3", "-c",
            "import os,sys; d=os.path.dirname(sys.argv[1]); os.makedirs(d,exist_ok=True); t=sys.argv[1]+'.tmp'; open(t,'w',encoding='utf-8').write(sys.argv[2]); os.replace(t,sys.argv[1])",
            root.tasksPath,
            payload
        ];
        writeProc.running = true;
    }

    Timer {
        id: saveTimer
        interval: 300
        repeat: false
        onTriggered: root._performWrite()
    }

    Process {
        id: writeProc
        command: ["true"]
        onExited: (code, status) => {
            if (root._writeQueued) root._performWrite();
        }
    }

    FileView {
        id: tasksFile
        path: root.tasksPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const raw = text();
            if (!raw || raw.trim() === "" || raw === root._lastWritten) return;
            try {
                const parsed = JSON.parse(raw);
                if (parsed && Array.isArray(parsed.tasks)) {
                    root.tasks = parsed.tasks;
                    console.log("QS_DEBUG [Tasks]", "loaded count=" + root.tasks.length);
                }
            } catch (e) {
                console.warn("[TasksService] Parse error:", e);
            }
        }
        onLoadFailed: err => {
            root.tasks = [];
            root._scheduleSave();
        }
    }
}
