pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string distroName: "CachyOS Linux"
    property string kernelVersion: ""
    property string cpuModel: ""
    property string memTotal: ""
    property string hostname: ""
    property string uptimeText: ""
    property int cpuPercent: 0
    property int ramPercent: 0
    property real memUsedGb: 0
    property real memTotalGb: 0
    property int tempC: 0
    property int gpuFreqMhz: 0
    property int subscriberCount: 0
    property bool pillWantsTelemetry: false
    property bool panelWantsTelemetry: false
    readonly property bool telemetryActive: pillWantsTelemetry || panelWantsTelemetry || subscriberCount > 0

    function acquireTelemetry() {
        subscriberCount += 1;
        if (subscriberCount === 1) refreshTelemetry();
    }

    function releaseTelemetry() {
        if (subscriberCount > 0) subscriberCount -= 1;
    }
    signal lockRequested()
    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0

    onTelemetryActiveChanged: {
        if (telemetryActive) refreshTelemetry();
    }

    Component.onCompleted: refreshStatic()

    function refreshStatic() {
        infoProc.running = false;
        infoProc.running = true;
    }

    function refreshUptime() {
        uptimeProc.running = false;
        uptimeProc.running = true;
    }

    Process {
        id: infoProc
        command: [
            "sh", "-c",
            "PRETTY=$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '\"'); " +
            "KERN=$(uname -r 2>/dev/null); " +
            "HOST=$(cat /etc/hostname 2>/dev/null || uname -n 2>/dev/null); " +
            "CPU=$(awk -F: '/model name/{gsub(/^[ \\t]+/,\"\",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null); " +
            "MEM=$(awk '/MemTotal/{printf \"%.1f GB\", $2/1048576; exit}' /proc/meminfo 2>/dev/null); " +
            "printf '%s\\n%s\\n%s\\n%s\\n%s\\n' \"$PRETTY\" \"$KERN\" \"$HOST\" \"$CPU\" \"$MEM\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                if (lines[0] && lines[0].trim()) root.distroName = lines[0].trim();
                if (lines[1] && lines[1].trim()) root.kernelVersion = lines[1].trim();
                if (lines[2] && lines[2].trim()) root.hostname = lines[2].trim();
                if (lines[3] && lines[3].trim()) root.cpuModel = lines[3].trim();
                if (lines[4] && lines[4].trim()) root.memTotal = lines[4].trim();
                console.log("QS_DEBUG [SystemInfo]", "distro=" + root.distroName, "kernel=" + root.kernelVersion);
            }
        }
    }

    function refreshTelemetry() {
        telemetryProc.running = false;
        telemetryProc.running = true;
    }

    function openSystemMonitor() {
        Quickshell.execDetached(["sh", "-c", "command -v btop >/dev/null && exec kitty -e btop || exec kitty -e top"]);
    }

    Timer {
        id: telemetryTimer
        interval: 2000
        repeat: true
        running: root.telemetryActive
        onTriggered: root.refreshTelemetry()
    }

    Process {
        id: telemetryProc
        command: [
            "sh", "-c",
            "awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; id=$5+$6; printf \"%d %d\\n\", t, id; exit}' /proc/stat 2>/dev/null; " +
            "awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{if(t>0) printf \"%d %.1f %.1f\\n\", ((t-a)*100)/t, (t-a)/1048576, t/1048576; else print \"0 0 0\"}' /proc/meminfo 2>/dev/null; " +
            "(for z in /sys/class/thermal/thermal_zone*; do " +
            "  [ -r \"$z/type\" ] && [ -r \"$z/temp\" ] || continue; " +
            "  tp=$(cat \"$z/type\"); case \"$tp\" in x86_pkg_temp|TCPU*|acpitz) cat \"$z/temp\"; exit;; esac; " +
            "done; cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0); " +
            "found=0; for g in /sys/class/drm/card*/device/tile0/gt0/freq0/cur_freq /sys/class/drm/card*/gt_cur_freq_mhz; do [ -r \"$g\" ] && cat \"$g\" && found=1 && break; done; [ \"$found\" = 0 ] && echo 0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length >= 1) {
                    const parts = lines[0].trim().split(/\s+/);
                    const total = parseFloat(parts[0]) || 0;
                    const idle = parseFloat(parts[1]) || 0;
                    if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                        const dt = total - root._prevCpuTotal;
                        const di = idle - root._prevCpuIdle;
                        root.cpuPercent = Math.max(0, Math.min(100, Math.round(((dt - di) * 100) / dt)));
                    }
                    root._prevCpuTotal = total;
                    root._prevCpuIdle = idle;
                }
                if (lines.length >= 2) {
                    const mp = lines[1].trim().split(/\s+/);
                    root.ramPercent = Math.max(0, Math.min(100, parseInt(mp[0]) || 0));
                    if (mp.length >= 3) {
                        root.memUsedGb = parseFloat(mp[1]) || 0;
                        root.memTotalGb = parseFloat(mp[2]) || 0;
                    }
                }
                if (lines.length >= 3) {
                    const rawT = parseInt(lines[2]) || 0;
                    root.tempC = rawT > 1000 ? Math.round(rawT / 1000) : rawT;
                }
                if (lines.length >= 4) {
                    root.gpuFreqMhz = Math.max(0, parseInt(lines[3]) || 0);
                }
            }
        }
    }

    Process {
        id: uptimeProc
        command: ["uptime", "-p"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim().replace(/^up\s+/, "");
                if (t) root.uptimeText = t;
            }
        }
    }

    function lockScreen() {
        console.log("QS_DEBUG [SystemInfo]", "action=lock");
        lockRequested();
    }

    function sleepSystem() {
        console.log("QS_DEBUG [SystemInfo]", "action=sleep");
        lockRequested();
        Quickshell.execDetached(["sh", "-c", "sleep 0.25; systemctl suspend"]);
    }

    function restartSystem() {
        console.log("QS_DEBUG [SystemInfo]", "action=reboot");
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function shutdownSystem() {
        console.log("QS_DEBUG [SystemInfo]", "action=poweroff");
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    function logoutSession() {
        console.log("QS_DEBUG [SystemInfo]", "action=logout");
        Quickshell.execDetached(["sh", "-c", "loginctl terminate-user \"$USER\""]);
    }

    function openShellConfig() {
        console.log("QS_DEBUG [SystemInfo]", "action=openConfig");
        Quickshell.execDetached(["sh", "-c", "command -v systemsettings >/dev/null && systemsettings || xdg-open \"$1\"", "_", ConfigService.configPath]);
    }
}
