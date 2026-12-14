pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    function safeSeconds(value) {
        const seconds = Number(value);
        return Number.isFinite(seconds) && seconds > 0 ? Math.round(seconds) : 0;
    }

    readonly property var displayDev: UPower.displayDevice
    readonly property bool present: displayDev ? (displayDev.ready && displayDev.isPresent) : false
    readonly property int percentage: displayDev ? Math.round((displayDev.percentage || 0) * 100) : 0
    readonly property bool charging: displayDev ? displayDev.state === UPowerDeviceState.Charging : false
    readonly property bool fullyCharged: displayDev ? displayDev.state === UPowerDeviceState.FullyCharged : false
    readonly property bool plugged: !UPower.onBattery || charging || fullyCharged || (displayDev ? displayDev.state === UPowerDeviceState.PendingCharge : false)
    readonly property bool low: present && !charging && percentage < 15
    readonly property int timeToEmpty: displayDev ? safeSeconds(displayDev.timeToEmpty) : 0
    readonly property int timeToFull: displayDev ? safeSeconds(displayDev.timeToFull) : 0
    readonly property string stateText: {
        if (!present) return "No Battery";
        if (charging) return "Charging";
        if (fullyCharged) return plugged ? "Full · Plugged in" : "Full";
        if (plugged) return "Plugged in";
        return "Discharging";
    }

    onPresentChanged: if (present) console.log("QS_DEBUG [Battery]", "present=" + present, "percentage=" + percentage + "%")
    onPercentageChanged: if (present) console.log("QS_DEBUG [Battery]", "percentage=" + percentage + "%", "state=" + stateText)
    onStateTextChanged: if (present) console.log("QS_DEBUG [Battery]", "state=" + stateText, "percentage=" + percentage + "%", "plugged=" + plugged)
    onLowChanged: if (present) console.log("QS_DEBUG [Battery]", "low=" + low, "percentage=" + percentage + "%")
}
