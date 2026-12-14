pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var items: []
    property string decodedPreview: ""
    property string decodedId: ""
    property bool loading: false
    signal thumbReady(string id)

    readonly property string thumbDir: "/tmp/quickshell_clip_thumbs"

    function refresh() {
        loading = true;
        listProc.running = false;
        listProc.running = true;
    }

    function requestPreview(item) {
        if (!item || !item.id) {
            decodedId = "";
            decodedPreview = "";
            return;
        }
        if (item.isImage) {
            decodedId = item.id;
            decodedPreview = "";
            decodeImageProc.ensureImage(item.id);
            return;
        }
        decodedId = item.id;
        decodedPreview = item.preview || "";
        decodeTextProc.targetId = item.id;
        decodeTextProc.running = false;
        decodeTextProc.command = ["sh", "-c", "printf '%s\\t' \"$1\" | cliphist decode", "--", item.id];
        decodeTextProc.running = true;
    }

    function copyItem(item, pasteAfter) {
        if (!item || !item.id) return;
        console.log("QS_DEBUG [Clipboard]", "copy id=" + item.id, "paste=" + !!pasteAfter);
        if (pasteAfter) {
            Quickshell.execDetached([
                "sh", "-c",
                "printf '%s\\t' \"$1\" | cliphist decode | wl-copy; " +
                "sleep 0.15; " +
                "CLS=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty' 2>/dev/null || echo ''); " +
                "case \"$CLS\" in " +
                "  [kK]itty|[aA]lacritty|[fF]oot*|[wW]ezterm*|[gG]hostty*|[kK]onsole*|*Terminal*|*terminal*|[xX]term*|[uU]rxvt*|st|st-256color) " +
                "    wtype -M ctrl -M shift -s 20 -k v -s 20 -m shift -m ctrl 2>/dev/null || wtype -M shift -s 20 -k Insert -s 20 -m shift 2>/dev/null ;; " +
                "  *) wtype -M ctrl -s 20 -k v -s 20 -m ctrl 2>/dev/null ;; " +
                "esac",
                "--", item.id
            ]);
        } else {
            Quickshell.execDetached(["sh", "-c", "printf '%s\\t' \"$1\" | cliphist decode | wl-copy", "--", item.id]);
        }
    }

    function deleteItem(item) {
        if (!item || !item.id) return;
        console.log("QS_DEBUG [Clipboard]", "delete id=" + item.id);
        const targetId = item.id;
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t' \"$1\" | cliphist delete", "--", targetId]);
        items = (items || []).filter(entry => entry.id !== targetId);
        if (decodedId === targetId) {
            decodedId = "";
            decodedPreview = "";
        }
    }

    function wipeAll() {
        console.log("QS_DEBUG [Clipboard]", "wipeAll");
        Quickshell.execDetached(["sh", "-c", "cliphist wipe && rm -rf " + thumbDir]);
        items = [];
        decodedId = "";
        decodedPreview = "";
    }

    Process {
        id: listProc
        command: ["sh", "-c", "mkdir -p /tmp/quickshell_clip_thumbs && cliphist list | head -n 120"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const lines = text.split("\n");
                const parsed = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (!line) continue;
                    const tabIdx = line.indexOf("\t");
                    if (tabIdx <= 0) continue;
                    const id = line.substring(0, tabIdx).trim();
                    const preview = line.substring(tabIdx + 1);
                    const isImg = /^\[\[ binary data .* (png|jpe?g|webp|gif|bmp) .*\]\]$/i.test(preview.trim());
                    parsed.push({
                        id: id,
                        preview: preview,
                        isImage: isImg,
                        thumbSource: isImg ? ("file://" + root.thumbDir + "/" + id + ".png") : ""
                    });
                }
                root.items = parsed;
                console.log("QS_DEBUG [Clipboard]", "loaded count=" + parsed.length);
            }
        }
    }

    Process {
        id: decodeTextProc
        property string targetId: ""
        command: ["sh", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (decodeTextProc.targetId === root.decodedId) {
                    root.decodedPreview = text;
                }
            }
        }
    }

    Process {
        id: decodeImageProc
        property string targetId: ""
        command: ["sh", "-c", ""]
        function ensureImage(id) {
            if (!id) return;
            targetId = id;
            running = false;
            command = ["sh", "-c", "f=\"/tmp/quickshell_clip_thumbs/$1.png\"; if [ ! -s \"$f\" ]; then printf '%s\\t' \"$1\" | cliphist decode > \"$f\"; fi", "--", id];
            running = true;
        }
        onExited: (code, status) => {
            if (code === 0 && targetId) root.thumbReady(targetId);
        }
    }
}
