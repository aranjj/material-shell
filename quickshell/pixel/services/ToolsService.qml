pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string videosDir: homeDir + "/Videos"
    property bool recording: false
    property string lastRecordingPath: ""

    function toggleRecord(regionMode) {
        if (recording) {
            stopRecord();
        } else {
            startRecord(regionMode);
        }
    }

    function startRecord(regionMode) {
        if (recording) return;
        const ts = Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss");
        const out = videosDir + "/Recording_" + ts + ".mp4";
        lastRecordingPath = out;
        recording = true;
        console.log("QS_DEBUG [Tools]", "record start=" + out);
        recordProc.command = [
            "sh", "-c",
            regionMode
                ? "mkdir -p \"$1\" && G=$(slurp) && [ -n \"$G\" ] && exec wf-recorder -g \"$G\" -f \"$2\""
                : "mkdir -p \"$1\" && exec wf-recorder -f \"$2\"",
            "_", videosDir, out
        ];
        recordProc.running = true;
    }

    function stopRecord() {
        if (!recording) return;
        Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"]);
        console.log("QS_DEBUG [Tools]", "record stop");
    }

    function runColorPicker() {
        console.log("QS_DEBUG [Tools]", "colorpicker");
        Quickshell.execDetached([
            "sh", "-c",
            "sleep 0.2 && C=$(hyprpicker -a 2>/dev/null) && [ -n \"$C\" ] && notify-send -a 'Pixel Tools' -i color-picker 'Color Copied' \"$C\" || true"
        ]);
    }

    function runOcr() {
        console.log("QS_DEBUG [Tools]", "ocr");
        Quickshell.execDetached([
            "sh", "-c",
            "sleep 0.2 && G=$(slurp 2>/dev/null) && [ -n \"$G\" ] && T=$(grim -g \"$G\" - | tesseract stdin stdout 2>/dev/null | sed '/^$/d') && [ -n \"$T\" ] && printf '%s' \"$T\" | wl-copy && notify-send -a 'Pixel Tools' -i edit-select-all 'OCR Text Copied' \"${T:0:80}\" || notify-send -a 'Pixel Tools' 'OCR' 'No text detected'"
        ]);
    }

    function runQrScan() {
        console.log("QS_DEBUG [Tools]", "qr");
        Quickshell.execDetached([
            "sh", "-c",
            "sleep 0.2 && G=$(slurp 2>/dev/null) && [ -n \"$G\" ] && Q=$(grim -g \"$G\" - | zbarimg --raw -q - 2>/dev/null | head -n1) && [ -n \"$Q\" ] && printf '%s' \"$Q\" | wl-copy && notify-send -a 'Pixel Tools' -i qr-code 'QR Code Copied' \"${Q:0:80}\" || notify-send -a 'Pixel Tools' 'QR Scan' 'No QR code detected'"
        ]);
    }

    Process {
        id: recordProc
        command: ["true"]
        onExited: (code, status) => {
            const wasRecording = root.recording;
            root.recording = false;
            if (wasRecording && code === 0) {
                Quickshell.execDetached(["notify-send", "-a", "Pixel Tools", "-i", "media-record", "Recording Saved", root.lastRecordingPath]);
            }
        }
    }
}
