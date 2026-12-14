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
        console.log("QS_DEBUG [Launcher]", "launch=" + app.id, "count=" + next[app.id].count);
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
        return (qi === q.length) ? score : -1;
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
                results.push({ app: app, score: freq });
            } else {
                const nameScore = fuzzyScore(q, app.name || "");
                const genScore = fuzzyScore(q, app.genericName || "") * 0.6;
                const idScore = fuzzyScore(q, app.id || "") * 0.7;
                const best = Math.max(nameScore, genScore, idScore);
                if (best > 0) {
                    results.push({ app: app, score: best + freq * 15 });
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
        command: ["sh", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                root.calcPending = false;
                root.calcResult = text.trim();
                console.log("QS_DEBUG [Launcher]", "qalc=" + root.calcQuery, "result=" + root.calcResult);
            }
        }
        onExited: (code, status) => {
            root.calcPending = false;
            if (code !== 0 && root.calcResult === "") {
                root.calcResult = "Invalid expression";
            }
        }
    }

    Timer {
        id: calcDebounce
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.calcQuery) {
                root.calcResult = "";
                root.calcPending = false;
                return;
            }
            qalcProc.running = false;
            qalcProc.command = ["qalc", "-t", root.calcQuery];
            qalcProc.running = true;
        }
    }

    function evaluateCalc(expr) {
        const clean = (expr || "").trim();
        calcQuery = clean;
        if (!clean) {
            calcDebounce.stop();
            calcResult = "";
            calcPending = false;
            return;
        }
        calcPending = true;
        calcDebounce.restart();
    }

    function copyCalcResult() {
        if (!calcResult) return;
        Quickshell.execDetached(["wl-copy", calcResult]);
        console.log("QS_DEBUG [Launcher]", "copiedCalc=" + calcResult);
    }

    function looksLikeMath(raw) {
        const s = (raw || "").trim();
        if (!s) return false;
        if (s.startsWith("=")) return true;
        if (/^[\d(\-.].*[+\-*/^%]/.test(s)) return true;
        if (/^(sqrt|sin|cos|tan|abs|log|ln|pi)\s*\(/i.test(s)) return true;
        if (/^\d+(\.\d+)?\s*[a-zA-Z]+\s+(to|in)\s+[a-zA-Z]+$/i.test(s)) return true;
        return false;
    }

    function runShellCommand(cmd, inTerminal) {
        const clean = (cmd || "").trim();
        if (!clean) return;
        if (inTerminal) {
            Quickshell.execDetached(["kitty", "-e", "sh", "-c", clean + "; echo; printf 'Press Enter to close...'; read -r _"]);
        } else {
            Quickshell.execDetached(["sh", "-c", clean]);
        }
        console.log("QS_DEBUG [Launcher]", "exec=" + clean, "term=" + (!!inTerminal));
    }

    function searchWeb(queryText) {
        const q = (queryText || "").trim();
        if (!q) return;
        const url = "https://www.google.com/search?q=" + encodeURIComponent(q);
        Quickshell.execDetached(["xdg-open", url]);
        console.log("QS_DEBUG [Launcher]", "web=" + q);
    }

    Process {
        id: fileProc
        command: ["sh", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].trim();
                    if (!p) continue;
                    const parts = p.split("/");
                    list.push({ path: p, name: parts[parts.length - 1] || p });
                }
                root.fileResults = list;
            }
        }
    }

    Timer {
        id: fileDebounce
        interval: 120
        repeat: false
        onTriggered: {
            const raw = root.fileQuery.trim();
            if (!raw) {
                root.fileResults = [];
                return;
            }
            const expanded = raw.startsWith("~") ? (root.homeDir + raw.substring(1)) : raw;
            const lastSlash = expanded.lastIndexOf("/");
            const baseDir = lastSlash >= 0 ? (expanded.substring(0, lastSlash) || "/") : root.homeDir;
            const prefix = lastSlash >= 0 ? expanded.substring(lastSlash + 1) : expanded;
            fileProc.running = false;
            fileProc.command = [
                "sh", "-c",
                "DIR=\"$1\"; PAT=\"$2\"; [ -d \"$DIR\" ] && find \"$DIR\" -maxdepth 1 -iname \"*${PAT}*\" 2>/dev/null | sort | head -n 6 || true",
                "_", baseDir, prefix
            ];
            fileProc.running = true;
        }
    }

    function searchFiles(queryText) {
        const q = (queryText || "").trim();
        fileQuery = q;
        if (!q || (!q.startsWith("/") && !q.startsWith("~"))) {
            fileDebounce.stop();
            fileResults = [];
            return;
        }
        fileDebounce.restart();
    }

    function openFile(path) {
        if (!path) return;
        Quickshell.execDetached(["xdg-open", path]);
        console.log("QS_DEBUG [Launcher]", "openFile=" + path);
    }
}
