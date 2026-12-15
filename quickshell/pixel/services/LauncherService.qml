pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string dataDir: homeDir + "/.local/share/hyprquickshell"
    readonly property string frecencyPath: dataDir + "/frecency.json"

    property var frecencyMap: ({}) // { appId: { count: int, lastUsed: ms } }
    property string calcQuery: ""
    property string calcResult: ""
    property bool calcPending: false
    property var fileResults: [] // [{ path, name, isDir }]
    property bool filePending: false
    property string fileQuery: ""
    property string _pendingSaveText: ""

    readonly property var allApplications: DesktopEntries.applications.values || []

    FileView {
        id: frecencyFile
        path: root.frecencyPath
        printErrors: false
        preload: true
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") {
                    root.frecencyMap = parsed;
                }
            } catch (e) {}
        }
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.dataDir]
        onExited: (code, status) => {
            if (code === 0 && root._pendingSaveText !== "") {
                frecencyFile.setText(root._pendingSaveText);
                root._pendingSaveText = "";
            }
        }
    }

    function _saveFrecency() {
        _pendingSaveText = JSON.stringify(frecencyMap, null, 2);
        mkdirProc.running = true;
    }

    function recordLaunch(app) {
        if (!app || !app.id) return;
        const next = Object.assign({}, frecencyMap);
        const prev = next[app.id] || { count: 0, lastUsed: 0 };
        next[app.id] = {
            count: (prev.count || 0) + 1,
            lastUsed: Date.now()
        };
        frecencyMap = next;
        _saveFrecency();
    }

    function frecencyScore(appId) {
        const entry = frecencyMap[appId];
        if (!entry) return 0;
        const ageHours = Math.max(0, (Date.now() - (entry.lastUsed || 0)) / 3600000);
        let weight = 0.5;
        if (ageHours < 1) weight = 4.0;
        else if (ageHours < 24) weight = 2.0;
        else if (ageHours < 168) weight = 1.0;
        return (entry.count || 0) * weight;
    }

    function fuzzyScore(query, text) {
        if (!query) return 1;
        if (!text) return -1;
        const q = query.toLowerCase();
        const t = text.toLowerCase();

        if (t === q) return 1000;
        if (t.startsWith(q)) return 600 - (t.length - q.length);
        const idx = t.indexOf(q);
        if (idx >= 0) {
            const wordBoundary = (idx === 0 || /[\s\-_.]/.test(t[idx - 1]));
            return (wordBoundary ? 400 : 250) - idx;
        }

        // Subsequence match
        let qi = 0;
        let score = 0;
        let consecutive = 0;
        for (let ti = 0; ti < t.length && qi < q.length; ti++) {
            if (t[ti] === q[qi]) {
                score += 10 + consecutive * 8;
                consecutive++;
                qi++;
            } else {
                consecutive = 0;
            }
        }
        return (qi === q.length) ? Math.min(200, score) : -1;
    }

    function searchApps(query, limit) {
        const q = (query || "").trim();
        const cap = limit || 8;
        const results = [];

        for (let i = 0; i < allApplications.length; i++) {
            const app = allApplications[i];
            if (!app || app.noDisplay) continue;

            const freq = frecencyScore(app.id);
            if (!q) {
                results.push({ app: app, score: Math.log1p(freq) + (ConfigService.isPinned(app) ? 1 : 0) });
            } else {
                const nameScore = fuzzyScore(q, app.name || "");
                const genScore = fuzzyScore(q, app.genericName || "") * 0.6;
                const idScore = fuzzyScore(q, app.id || "") * 0.7;
                const initials = (app.name || "").split(/[\s._-]+/).map(word => word.charAt(0)).join("");
                const acronym = q.length > 1 && initials.toLowerCase() === q.toLowerCase() ? 550 : 0;
                const keyword = (app.keywords || []).some(k => k.toLowerCase().startsWith(q.toLowerCase())) ? 220 : 0;
                const best = Math.max(nameScore, genScore, idScore, acronym, keyword);
                if (best > 0) {
                    results.push({ app: app, score: best + Math.min(100, Math.log1p(freq) * 18) });
                }
            }
        }

        results.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return (a.app.name || "").localeCompare(b.app.name || "");
        });

        const out = [];
        for (let i = 0; i < Math.min(cap, results.length); i++) {
            out.push(results[i].app);
        }
        return out;
    }

    function findApp(idOrName) {
        if (!idOrName) return null;
        const target = idOrName.toLowerCase().replace(/\.desktop$/, "");
        for (let i = 0; i < allApplications.length; i++) {
            const app = allApplications[i];
            if (!app) continue;
            const appId = (app.id || "").toLowerCase().replace(/\.desktop$/, "");
            const startup = (app.startupClass || "").toLowerCase();
            const appName = (app.name || "").toLowerCase();
            if (appId === target || (startup && startup === target) || appName === target) return app;
        }
        for (let i = 0; i < allApplications.length; i++) {
            const app = allApplications[i];
            if (!app) continue;
            const appId = (app.id || "").toLowerCase();
            if (appId.includes(target)) return app;
        }
        return null;
    }

    function launchApp(app) {
        if (!app) return;
        recordLaunch(app);
        app.execute();
    }

    // ── Calculator Mode ("=" prefix via qalc) ────────────────────────────────
    Process {
        id: qalcProc
        property string request: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (qalcProc.request !== root.calcQuery) return;
                const result = text.trim();
                root.calcResult = /^(error:|warning:)/i.test(result) ? "" : result;
                root.calcPending = false;
            }
        }
    }
    Timer {
        id: calcDebounce
        interval: 95
        onTriggered: {
            if (qalcProc.running) { restart(); return; }
            qalcProc.request = root.calcQuery;
            const expr = root.calcQuery.replace(/\s+(to|in)\s+([a-zA-Z]+)$/i, " to -$2");
            qalcProc.command = ["qalc", "-t", "-m", "650", "--", expr];
            qalcProc.running = true;
        }
    }
    function evaluateCalc(expr) {
        calcQuery = expr.trim();
        calcDebounce.stop();
        calcResult = "";
        calcPending = !!calcQuery;
        if (calcPending) calcDebounce.restart();
    }
    function copyText(value) {
        if (value) Quickshell.execDetached(["wl-copy", "--", value]);
    }

    function looksLikeMath(raw) {
        const s = (raw || "").trim();
        if (!s) return false;
        if (s.startsWith("=")) return true;
        if (/^[\d(.-][\d\s().+*/^%,-]*[+*/^%-][\d\s().+*/^%,-]*$/.test(s)) return true;
        if (/^(sqrt|sin|cos|tan|abs|log|ln|pi)\s*\(/i.test(s)) return true;
        if (/^\d+(\.\d+)?\s*[a-zA-Z]+\s+(to|in)\s+[a-zA-Z]+$/i.test(s)) return true;
        return false;
    }

    // Cache executable names only. Never evaluate the search text during lookup.
    property var commands: new Set()
    Process {
        running: true
        command: ["python3", "-c", `import json, os
names = set()
for directory in os.get_exec_path():
    if not os.path.isabs(directory):
        continue
    try:
        with os.scandir(directory) as entries:
            for entry in entries:
                if entry.is_file() and os.access(entry.path, os.X_OK):
                    names.add(entry.name)
    except OSError:
        continue
print(json.dumps(list(names)))`]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim()) root.commands = new Set(JSON.parse(text))
        }
    }
    function commandRows(cmd, explicit) {
        const first = cmd.split(/\s+/, 1)[0];
        if (!explicit && (!commands.has(first) || /^(reboot|poweroff|shutdown|halt|suspend|lock|restart|sleep)$/i.test(cmd)))
            return [];
        const terminal = {kind:"shell", cmd, inTerminal:true, title:"Run in terminal", subtitle:cmd, iconName:"terminal"};
        const background = {kind:"shell", cmd, inTerminal:false, title:"Run in background", subtitle:cmd, iconName:"play_arrow"};
        return explicit ? [background, terminal] : [terminal, background];
    }

    function runShellCommand(cmd, inTerminal) {
        const clean = (cmd || "").trim();
        if (!clean) return;
        const args = ["sh", "-c", clean];
        Quickshell.execDetached(inTerminal ? ["kitty", "--hold", ...args] : args);
    }

    // Infer a browser destination only for HTTP(S), hostnames and local servers.
    function browserUrl(raw) {
        const text = raw.trim();
        if (!text || /[\s\\\u0000-\u001f]/.test(text)) return "";
        const explicit = /^https?:\/\//i.test(text);
        const authority = text.replace(/^https?:\/\//i, "").split(/[/?#]/)[0];
        const parts = authority.match(/^(\[[0-9a-f:.]+\]|[^:]+)(?::(\d{1,5}))?$/i);
        if (!parts || (parts[2] && Number(parts[2]) > 65535)) return "";
        const host = parts[1].toLowerCase();
        const local = host === "localhost" || host.endsWith(".localhost") || host.endsWith(".local");
        const ipv6 = host.startsWith("[") && host.includes(":");
        const ipv4 = /^\d+(\.\d+){3}$/.test(host) && host.split(".").every(part => Number(part) < 256);
        if (!ipv4 && !ipv6) {
            const labels = host.split(".");
            if (labels.some(l => !/^[a-z0-9\u00c0-\uffff]([a-z0-9\u00c0-\uffff-]{0,61}[a-z0-9\u00c0-\uffff])?$/i.test(l))) return "";
            if (!explicit && !local) {
                const suffix = labels[labels.length-1];
                if (labels.length < 2 || !/^([a-z\u00c0-\uffff]{2,63}|xn--[a-z0-9-]+)$/i.test(suffix)) return "";
                if (!host.startsWith("www.") && !/[/?#]/.test(text) && !parts[2] &&
                    /^(pdf|docx?|xlsx?|pptx?|odt|ods|txt|md|csv|json|qml|js|py|html?|css|xml|sh|lua|conf|ini|yaml|yml|toml|zip|tar|gz|xz|rar|jpe?g|png|gif|webp|svg|mp[34]|mkv|wav|flac|desktop|log)$/i.test(suffix)) return "";
            }
        }
        if (explicit) return text;
        return (local || ipv4 || ipv6 ? "http://" : "https://") + text;
    }

    function searchWeb(queryText) {
        const q = (queryText || "").trim();
        if (!q) return;
        const url = "https://www.google.com/search?q=" + encodeURIComponent(q);
        Quickshell.execDetached(["xdg-open", url]);
    }

    Process {
        id: fileProc
        property string request: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (fileProc.request !== root.fileQuery) return;
                root.fileResults = text.trim() ? JSON.parse(text) : [];
                root.filePending = false;
            }
        }
    }
    Timer {
        id: fileDebounce
        interval: 150
        onTriggered: {
            if (fileProc.running) { restart(); return; }
            fileProc.request = root.fileQuery;
            fileProc.command = ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/launcher-files.py").toString().slice(7)), root.fileQuery];
            fileProc.running = true;
        }
    }
    function searchFiles(queryText) {
        fileDebounce.stop();
        fileQuery = queryText.trim();
        fileResults = [];
        filePending = !!fileQuery;
        if (filePending) fileDebounce.restart();
    }

    function openFile(path) {
        if (!path) return;
        Quickshell.execDetached(["xdg-open", path]);
    }
}
