pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string cachePath: homeDir + "/.cache/hyprquickshell/weather.json"
    readonly property double cacheTtlMs: 30 * 60 * 1000

    property string location: ""
    property bool available: false
    property string tempC: ""
    property string feelsLikeC: ""
    property string condition: ""
    property string iconName: "partly_cloudy_day"
    property string areaName: ""
    property string highTempC: ""
    property string lowTempC: ""
    property var hourly6: [] // [{ time, tempC, iconName, upcoming }]
    property var daily: []   // [{ day, iconName, highC, lowC }]
    property int subscriberCount: 0
    property double lastUpdatedMs: 0
    property bool loading: false

    onAvailableChanged: console.log("QS_DEBUG [Weather]", "available=" + available, "tempC=" + tempC, "condition=" + condition)
    onTempCChanged: if (available) console.log("QS_DEBUG [Weather]", "temp=" + tempC + "C", "condition=" + condition, "area=" + areaName)
    onLocationChanged: if (lastUpdatedMs > 0) refresh(true)

    function _mapWeatherIcon(code) {
        const c = parseInt(code);
        if (isNaN(c)) return "partly_cloudy_day";
        if (c === 113) return "sunny";
        if (c === 116) return "partly_cloudy_day";
        if (c === 119 || c === 122) return "cloud";
        if (c === 143 || c === 248 || c === 260) return "foggy";
        if ((c >= 200 && c <= 202) || c >= 386) return "thunderstorm";
        if ((c >= 227 && c <= 230) || (c >= 323 && c <= 338) || (c >= 368 && c <= 377)) return "weather_snowy";
        if (c >= 176 && c <= 365) return "rainy";
        return "partly_cloudy_day";
    }

    function _applyParsed(data) {
        try {
            const cur = data.current_condition && data.current_condition[0];
            if (!cur) return false;
            root.tempC = (cur.temp_C || "") + "°";
            root.feelsLikeC = /^-?\d+$/.test(String(cur.FeelsLikeC)) ? cur.FeelsLikeC + "°" : "";
            root.condition = (cur.weatherDesc && cur.weatherDesc[0] && cur.weatherDesc[0].value) ? cur.weatherDesc[0].value : "";
            root.iconName = _mapWeatherIcon(cur.weatherCode);
            const area = data.nearest_area && data.nearest_area[0];
            root.areaName = (area && area.areaName && area.areaName[0]) ? area.areaName[0].value : "";
            const todayW = data.weather && data.weather[0];
            root.highTempC = (todayW && todayW.maxtempC !== undefined) ? (todayW.maxtempC + "°") : "";
            root.lowTempC = (todayW && todayW.mintempC !== undefined) ? (todayW.mintempC + "°") : "";

            // Build 6-entry hourly forecast strip starting from current hour
            const strip = [];
            const nowHour = new Date().getHours();
            const days = data.weather || [];
            for (let d = 0; d < Math.min(2, days.length) && strip.length < 6; d++) {
                const hrs = (days[d] && days[d].hourly) ? days[d].hourly : [];
                for (let h = 0; h < hrs.length && strip.length < 6; h++) {
                    const slot = hrs[h];
                    const tVal = parseInt(slot.time || "0");
                    const slotHour = Math.floor(tVal / 100);
                    if (d === 0 && slotHour < nowHour - 2) continue;
                    const hh = (slotHour < 10 ? "0" : "") + slotHour + ":00";
                    strip.push({
                        time: hh,
                        upcoming: d > 0 || slotHour > nowHour,
                        tempC: (slot.tempC !== undefined ? slot.tempC : "") + "°",
                        iconName: _mapWeatherIcon(slot.weatherCode)
                    });
                }
            }
            root.hourly6 = strip;
            const dOut = [];
            for (let d = 0; d < Math.min(4, days.length); d++) {
                const dayObj = days[d];
                if (!dayObj) continue;
                let dayLabel = d === 0 ? "Today" : "";
                if (!dayLabel && dayObj.date) {
                    const parsed = Date.fromLocaleDateString(Qt.locale("C"), dayObj.date, "yyyy-MM-dd");
                    dayLabel = isNaN(parsed.getTime()) ? dayObj.date : Qt.formatDate(parsed, "ddd");
                }
                const midSlot = (dayObj.hourly && dayObj.hourly.length > 4) ? dayObj.hourly[4] : ((dayObj.hourly && dayObj.hourly[0]) ? dayObj.hourly[0] : null);
                dOut.push({
                    day: dayLabel || ("D" + (d + 1)),
                    iconName: _mapWeatherIcon(midSlot ? midSlot.weatherCode : "116"),
                    highC: (dayObj.maxtempC !== undefined ? dayObj.maxtempC : "") + "°",
                    lowC: (dayObj.mintempC !== undefined ? dayObj.mintempC : "") + "°"
                });
            }
            root.daily = dOut;
            root.available = root.tempC !== "°" && root.tempC !== "";
            return root.available;
        } catch (e) {
            return false;
        }
    }

    FileView {
        id: cacheFile
        path: root.cachePath
        printErrors: false
        preload: true
        onLoaded: {
            try {
                const cached = JSON.parse(text());
                if (cached && cached.timestamp && cached.payload) {
                    const age = Date.now() - cached.timestamp;
                    if (_applyParsed(cached.payload)) {
                        root.lastUpdatedMs = cached.timestamp;
                    }
                    if (age >= root.cacheTtlMs || cached.location !== root.location) {
                        root.refresh(true);
                    }
                    return;
                }
            } catch (e) {}
            root.refresh(true);
        }
        onLoadFailed: err => {
            root.refresh(true);
        }
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.homeDir + "/.cache/hyprquickshell"]
        onExited: (code, status) => {
            if (code === 0 && root._pendingCacheText !== "") {
                cacheFile.setText(root._pendingCacheText);
                root._pendingCacheText = "";
            }
        }
    }
    property string _pendingCacheText: ""

    function refresh(force) {
        if (loading) return;
        const now = Date.now();
        if (!force && lastUpdatedMs > 0 && (now - lastUpdatedMs) < cacheTtlMs) {
            return;
        }
        loading = true;
        const loc = encodeURIComponent((location || "").trim());
        const url = "https://wttr.in/" + loc + "?format=j1";
        const xhr = new XMLHttpRequest();
        xhr.timeout = 8000;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            root.loading = false;
            if (xhr.status === 200 && xhr.responseText) {
                try {
                    const payload = JSON.parse(xhr.responseText);
                    if (root._applyParsed(payload)) {
                        root.lastUpdatedMs = Date.now();
                        root._pendingCacheText = JSON.stringify({
                            timestamp: root.lastUpdatedMs,
                            location: root.location,
                            payload: payload
                        });
                        mkdirProc.running = true;
                        return;
                    }
                } catch (e) {}
            }
            // Fail silently to date-only when offline or malformed
            if (root.lastUpdatedMs === 0) {
                root.available = false;
            }
            console.log("QS_DEBUG [Weather]", "fetch failed silently status=" + xhr.status);
        };
        xhr.open("GET", url);
        xhr.send();
    }

    function acquire() {
        subscriberCount += 1;
        if (subscriberCount === 1) refresh(false);
    }

    function release() {
        if (subscriberCount > 0) subscriberCount -= 1;
    }

    // Check 30-minute TTL without running unnecessarily when no active subscriber
    Timer {
        interval: root.cacheTtlMs
        running: root.subscriberCount > 0
        repeat: true
        onTriggered: root.refresh(true)
    }
}
