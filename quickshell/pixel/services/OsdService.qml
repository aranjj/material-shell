pragma Singleton

import QtQuick
import Quickshell
import "../theme"

Singleton {
    id: root

    property bool active: false
    property string powerProfile: ""
    property string icon: "volume_up"
    property string label: ""
    property real value: 0.0
    property bool muted: false
    property bool suppress: false
    property bool _ready: false

    Timer {
        id: readyTimer
        interval: 900
        running: true
        repeat: false
        onTriggered: root._ready = true
    }

    Timer {
        id: hideTimer
        interval: Theme.durationOsd
        repeat: false
        onTriggered: {
            root.active = false;
            console.log("QS_DEBUG [OSD]", "hidden");
        }
    }

    function show(iconName, titleLabel, normValue, isMuted) {
        powerProfile = "";
        icon = iconName;
        label = titleLabel;
        value = Math.max(0, Math.min(1, normValue));
        muted = !!isMuted;
        active = true;
        hideTimer.restart();
        console.log("QS_DEBUG [OSD]", "icon=" + icon, "label=" + label, "value=" + Math.round(value * 100) + "%");
    }

    Connections {
        target: AudioService
        function onVolumePercentChanged() {
            if (!root._ready || root.suppress) return;
            const v = AudioService.volume;
            const m = AudioService.muted;
            const ic = m || AudioService.volumePercent === 0 ? "volume_off" : (AudioService.volumePercent < 40 ? "volume_down" : "volume_up");
            root.show(ic, m ? "Muted" : AudioService.volumePercent + "%", m ? 0 : v, m);
        }
        function onMutedChanged() {
            if (!root._ready || root.suppress) return;
            const m = AudioService.muted;
            const ic = m || AudioService.volumePercent === 0 ? "volume_off" : (AudioService.volumePercent < 40 ? "volume_down" : "volume_up");
            root.show(ic, m ? "Muted" : AudioService.volumePercent + "%", m ? 0 : AudioService.volume, m);
        }
        function onMicVolumePercentChanged() {
            if (!root._ready || root.suppress || !AudioService.defaultSource) return;
            const m = AudioService.micMuted;
            root.show(m ? "mic_off" : "mic", m ? "Mic muted" : AudioService.micVolumePercent + "%", m ? 0 : AudioService.micVolume, m);
        }
        function onMicMutedChanged() {
            if (!root._ready || root.suppress || !AudioService.defaultSource) return;
            const m = AudioService.micMuted;
            root.show(m ? "mic_off" : "mic", m ? "Mic muted" : AudioService.micVolumePercent + "%", m ? 0 : AudioService.micVolume, m);
        }
    }

    Connections {
        target: BrightnessService
        function onPercentChanged() {
            if (!root._ready || root.suppress || !BrightnessService.available) return;
            root.show("light_mode", BrightnessService.percent + "%", BrightnessService.percent / 100.0, false);
        }
    }

    Connections {
        target: PowerProfileService
        function onProfileChanged() {
            if (!root._ready || root.suppress || !PowerProfileService.available) return;
            root.showPowerProfile(PowerProfileService.profile);
        }
    }

    function showPowerProfile(profile) {
        powerProfile = profile;
        active = true;
        hideTimer.restart();
    }
}
