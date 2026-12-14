pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string statePath: homeDir + "/.local/share/hyprquickshell/timers.json"

    // Countdown timer state
    property int timerDurationSec: 300
    property int timerRemainingSec: 300
    property bool timerRunning: false
    property double timerEndMs: 0

    // Stopwatch state
    property real stopwatchElapsedMs: 0
    property bool stopwatchRunning: false
    property double stopwatchStartMs: 0

    property string _lastWritten: ""
    property string _pendingPayload: ""
    property bool _writeQueued: false

    function formatClock(totalSeconds) {
        const s = Math.max(0, Math.floor(totalSeconds));
        const hrs = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = s % 60;
        const pad = n => (n < 10 ? "0" : "") + n;
        if (hrs > 0) return hrs + ":" + pad(mins) + ":" + pad(secs);
        return pad(mins) + ":" + pad(secs);
    }

    function formatStopwatch(ms) {
        const totalSec = Math.max(0, Math.floor(ms / 1000));
        const tenths = Math.floor((Math.max(0, ms) % 1000) / 100);
        return formatClock(totalSec) + "." + tenths;
    }

    function setTimerDuration(sec) {
        const clean = Math.max(10, Math.min(86400, Math.round(sec)));
        timerRunning = false;
        timerEndMs = 0;
        timerDurationSec = clean;
        timerRemainingSec = clean;
        _saveNow();
    }

    function startTimer() {
        if (timerRemainingSec <= 0) timerRemainingSec = timerDurationSec;
        timerEndMs = Date.now() + timerRemainingSec * 1000;
        timerRunning = true;
        _saveNow();
        console.log("QS_DEBUG [Timer]", "started sec=" + timerRemainingSec, "endMs=" + timerEndMs);
    }

    function pauseTimer() {
        if (!timerRunning) return;
        const rem = Math.max(0, Math.ceil((timerEndMs - Date.now()) / 1000));
        timerRemainingSec = rem;
        timerRunning = false;
        timerEndMs = 0;
        _saveNow();
        console.log("QS_DEBUG [Timer]", "paused rem=" + rem);
    }

    function toggleTimer() {
        if (timerRunning) pauseTimer();
        else startTimer();
    }

    function resetTimer() {
        timerRunning = false;
        timerEndMs = 0;
        timerRemainingSec = timerDurationSec;
        _saveNow();
    }

    function startStopwatch() {
        stopwatchStartMs = Date.now() - stopwatchElapsedMs;
        stopwatchRunning = true;
        _saveNow();
    }

    function pauseStopwatch() {
        if (!stopwatchRunning) return;
        stopwatchElapsedMs = Math.max(0, Date.now() - stopwatchStartMs);
        stopwatchRunning = false;
        stopwatchStartMs = 0;
        _saveNow();
    }

    function toggleStopwatch() {
        if (stopwatchRunning) pauseStopwatch();
        else startStopwatch();
    }

    function resetStopwatch() {
        stopwatchRunning = false;
        stopwatchStartMs = 0;
        stopwatchElapsedMs = 0;
        _saveNow();
    }

    function _fireDoneNotification() {
        console.log("QS_DEBUG [Timer]", "completed");
        notifyProc.running = false;
        notifyProc.running = true;
    }

    function _tick() {
        const now = Date.now();
        if (timerRunning) {
            const remMs = timerEndMs - now;
            if (remMs <= 0) {
                timerRunning = false;
                timerEndMs = 0;
                timerRemainingSec = 0;
                _saveNow();
                _fireDoneNotification();
            } else {
                timerRemainingSec = Math.ceil(remMs / 1000);
            }
        }
        if (stopwatchRunning) {
            stopwatchElapsedMs = Math.max(0, now - stopwatchStartMs);
        }
    }

    function _saveNow() {
        _pendingPayload = JSON.stringify({
            version: 1,
            timer: {
                durationSec: timerDurationSec,
                remainingSec: timerRemainingSec,
                running: timerRunning,
                endTimeMs: timerEndMs
            },
            stopwatch: {
                elapsedMs: stopwatchElapsedMs,
                running: stopwatchRunning,
                startTimeMs: stopwatchStartMs
            }
        }, null, 2) + "\n";
        saveDebounce.restart();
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
            root.statePath,
            payload
        ];
        writeProc.running = true;
    }

    Timer {
        interval: root.stopwatchRunning ? 100 : 500
        repeat: true
        running: root.timerRunning || root.stopwatchRunning
        onTriggered: root._tick()
    }

    Timer {
        id: saveDebounce
        interval: 150
        repeat: false
        onTriggered: root._performWrite()
    }

    Process {
        id: notifyProc
        command: ["notify-send", "-u", "normal", "-a", "Widgets", "-i", "alarm", "Timer Finished", "Your countdown timer has completed."]
    }

    Process {
        id: writeProc
        command: ["true"]
        onExited: (code, status) => {
            if (root._writeQueued) root._performWrite();
        }
    }

    FileView {
        id: stateFile
        path: root.statePath
        preload: true
        printErrors: false
        onLoaded: {
            const raw = text();
            if (!raw || raw.trim() === "" || raw === root._lastWritten) return;
            try {
                const doc = JSON.parse(raw);
                const now = Date.now();
                if (doc.timer) {
                    root.timerDurationSec = Math.max(10, parseInt(doc.timer.durationSec) || 300);
                    if (doc.timer.running && doc.timer.endTimeMs > 0) {
                        const rem = Math.ceil((doc.timer.endTimeMs - now) / 1000);
                        if (rem > 0) {
                            root.timerEndMs = doc.timer.endTimeMs;
                            root.timerRemainingSec = rem;
                            root.timerRunning = true;
                            console.log("QS_DEBUG [Timer]", "restored active rem=" + rem);
                        } else {
                            root.timerRunning = false;
                            root.timerEndMs = 0;
                            root.timerRemainingSec = 0;
                            root._saveNow();
                            root._fireDoneNotification();
                        }
                    } else {
                        root.timerRunning = false;
                        root.timerRemainingSec = Math.max(0, parseInt(doc.timer.remainingSec));
                    }
                }
                if (doc.stopwatch) {
                    if (doc.stopwatch.running && doc.stopwatch.startTimeMs > 0) {
                        root.stopwatchStartMs = doc.stopwatch.startTimeMs;
                        root.stopwatchElapsedMs = Math.max(0, now - root.stopwatchStartMs);
                        root.stopwatchRunning = true;
                    } else {
                        root.stopwatchRunning = false;
                        root.stopwatchElapsedMs = Math.max(0, parseFloat(doc.stopwatch.elapsedMs) || 0);
                    }
                }
            } catch (e) {
                console.warn("[TimerService] Parse error:", e);
            }
        }
    }
}
