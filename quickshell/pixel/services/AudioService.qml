pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property real volume: (defaultSink && defaultSink.audio) ? Math.max(0, Math.min(1, defaultSink.audio.volume)) : 0.0
    readonly property int volumePercent: Math.round(volume * 100)
    readonly property bool muted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property string sinkName: defaultSink ? (defaultSink.description || defaultSink.nickname || defaultSink.name || "Output") : "No Output"

    readonly property var defaultSource: Pipewire.defaultAudioSource
    readonly property real micVolume: (defaultSource && defaultSource.audio) ? Math.max(0, Math.min(1, defaultSource.audio.volume)) : 0.0
    readonly property int micVolumePercent: Math.round(micVolume * 100)
    readonly property bool micMuted: (defaultSource && defaultSource.audio) ? defaultSource.audio.muted : false
    readonly property string micName: defaultSource ? (defaultSource.description || defaultSource.nickname || defaultSource.name || "Microphone") : "No Input"

    readonly property var sinks: {
        const list = Pipewire.nodes.values || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (n && n.isSink && !n.isStream && n.audio) out.push(n);
        }
        return out;
    }

    readonly property var sources: {
        const list = Pipewire.nodes.values || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            const nm = (n && n.name) ? String(n.name) : "";
            if (n && !n.isSink && !n.isStream && n.audio && !nm.endsWith(".monitor")) out.push(n);
        }
        return out;
    }

    readonly property var appStreams: {
        const list = Pipewire.nodes.values || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (n && n.isSink && n.isStream && n.audio) out.push(n);
        }
        return out;
    }

    readonly property var _trackedNodes: {
        const list = [defaultSink, defaultSource];
        for (let i = 0; i < sinks.length; i++) list.push(sinks[i]);
        for (let i = 0; i < sources.length; i++) list.push(sources[i]);
        for (let i = 0; i < appStreams.length; i++) list.push(appStreams[i]);
        return list;
    }

    PwObjectTracker {
        objects: root._trackedNodes
    }

    onVolumePercentChanged: console.log("QS_DEBUG [Audio]", "volume=" + volumePercent + "%", "muted=" + muted, "sink=" + sinkName)
    onMutedChanged: console.log("QS_DEBUG [Audio]", "muted=" + muted, "volume=" + volumePercent + "%")
    onDefaultSinkChanged: if (defaultSink) console.log("QS_DEBUG [Audio]", "defaultSink=" + sinkName)

    function setVolume(val) {
        if (!defaultSink || !defaultSink.audio) return;
        const clamped = Math.max(0, Math.min(1, val));
        defaultSink.audio.volume = clamped;
        if (defaultSink.audio.muted && clamped > 0) {
            defaultSink.audio.muted = false;
        }
    }

    function stepVolume(delta) {
        setVolume(volume + delta);
    }

    function toggleMute() {
        if (!defaultSink || !defaultSink.audio) return;
        defaultSink.audio.muted = !defaultSink.audio.muted;
    }

    function setMuted(state) {
        if (!defaultSink || !defaultSink.audio) return;
        defaultSink.audio.muted = !!state;
    }

    function setDefaultSink(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
        console.log("QS_DEBUG [Audio]", "setDefaultSink=" + (node.description || node.name));
    }

    function setStreamVolume(node, val) {
        if (!node || !node.audio) return;
        const clamped = Math.max(0, Math.min(1, val));
        node.audio.volume = clamped;
        if (node.audio.muted && clamped > 0) node.audio.muted = false;
    }

    function toggleStreamMute(node) {
        if (!node || !node.audio) return;
        node.audio.muted = !node.audio.muted;
    }

    function setMicVolume(val) {
        if (!defaultSource || !defaultSource.audio) return;
        const clamped = Math.max(0, Math.min(1, val));
        defaultSource.audio.volume = clamped;
        if (defaultSource.audio.muted && clamped > 0) {
            defaultSource.audio.muted = false;
        }
    }

    function toggleMicMute() {
        if (!defaultSource || !defaultSource.audio) return;
        defaultSource.audio.muted = !defaultSource.audio.muted;
        console.log("QS_DEBUG [Audio]", "micMuted=" + defaultSource.audio.muted);
    }

    function setDefaultSource(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
        console.log("QS_DEBUG [Audio]", "setDefaultSource=" + (node.description || node.name));
    }
}
