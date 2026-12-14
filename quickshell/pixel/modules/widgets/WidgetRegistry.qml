pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import "../../services"
import "WidgetSizing.js" as Sizing

Singleton {
    id: root

    // Catalog entries: one file per widget in catalog/<File>.qml, registered here by id.
    readonly property var specs: [
        {
            id: "desktopentry", name: "Desktop item", description: "A file, app, or folder from Desktop.",
            category: "System", icon: "desktop_windows", footprints: ["Tile"], defaultFootprint: "Tile",
            desktopOnly: true, internal: true, configSchema: [], hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/DesktopEntryWidget.qml")
        },
        {
            id: "ataglance",
            name: "At a Glance",
            description: "Transparent date and weather summary on the desktop.",
            category: "Time",
            icon: "today",
            footprints: ["Tile", "Bar", "Card", "Banner"],
            defaultFootprint: "Banner",
            desktopOnly: true,
            configSchema: [],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/AtAGlanceWidget.qml")
        },
        {
            id: "clock",
            name: "Clock",
            description: "Digital or analog clock synced to your system locale.",
            category: "Time",
            icon: "schedule",
            footprints: ["Tile", "Bar", "Card", "Banner"],
            defaultFootprint: "Bar",
            configSchema: [
                { key: "style", label: "Clock face", type: "select", options: ["digital", "analog", "orbit", "index", "bold"], default: "digital" }
            ],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/ClockWidget.qml")
        },
        {
            id: "weather",
            name: "Weather",
            description: "Current conditions, hourly strip, and multi-day forecast.",
            category: "Weather",
            icon: "partly_cloudy_day",
            footprints: ["Tile", "Bar", "Card", "Banner", "Large"],
            defaultFootprint: "Banner",
            configSchema: [],
            hasPillSummary: true,
            componentUrl: Qt.resolvedUrl("catalog/WeatherWidget.qml")
        },
        {
            id: "system",
            name: "System Monitor",
            description: "Live CPU, memory, temperature, GPU clock, and uptime.",
            category: "System",
            icon: "memory",
            footprints: ["Tile", "Bar", "Card", "Banner", "Large"],
            defaultFootprint: "Card",
            configSchema: [],
            hasPillSummary: true,
            componentUrl: Qt.resolvedUrl("catalog/SystemWidget.qml")
        },
        {
            id: "batterypower",
            name: "Batteries",
            description: "Laptop charge and connected accessory batteries.",
            category: "System",
            icon: "battery_charging_full",
            footprints: ["Tile", "Bar", "Card", "Banner"],
            defaultFootprint: "Bar",
            configSchema: [],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/BatteryPowerWidget.qml")
        },
        {
            id: "calendar",
            name: "Calendar",
            description: "Monthly calendar grid with today highlight.",
            category: "Productivity",
            icon: "calendar_month",
            footprints: ["Tile", "Bar", "Card", "Banner", "Large"],
            defaultFootprint: "Card",
            configSchema: [],
            hasPillSummary: true,
            componentUrl: Qt.resolvedUrl("catalog/CalendarWidget.qml")
        },
        {
            id: "tasks",
            name: "Tasks",
            description: "Quick local checklist stored persistently in tasks.json.",
            category: "Productivity",
            icon: "check_circle",
            footprints: ["Tile", "Bar", "Card", "Banner", "Large"],
            defaultFootprint: "Bar",
            configSchema: [],
            hasPillSummary: true,
            componentUrl: Qt.resolvedUrl("catalog/TasksWidget.qml")
        },
        {
            id: "notes",
            name: "Notes",
            description: "Plain-text scratchpad saved automatically to markdown.",
            category: "Productivity",
            icon: "edit_note",
            footprints: ["Tile", "Bar", "Card", "Banner", "Large"],
            defaultFootprint: "Card",
            configSchema: [],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/NotesWidget.qml")
        },
        {
            id: "timer",
            name: "Timer & Stopwatch",
            description: "Persistent countdown timer and stopwatch with completion alerts.",
            category: "Time",
            icon: "timer",
            footprints: ["Tile", "Bar", "Card", "Banner"],
            defaultFootprint: "Card",
            configSchema: [],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/TimerStopwatchWidget.qml")
        },
        {
            id: "worldclock",
            name: "World Clock",
            category: "Time",
            icon: "public",
            description: "Compare up to eight time zones. Tap to see more cities.",
            footprints: ["Card", "Banner", "Large"],
            defaultFootprint: "Banner",
            configSchema: [
                { key: "zones", type: "string", label: "Time zones, separated by commas (up to 8)", default: "Asia/Kolkata, Europe/London, America/New_York, Asia/Tokyo" }
            ],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/WorldClockWidget.qml")
        },
        {
            id: "memories",
            name: "Photo Memories",
            category: "Media",
            icon: "photo_library",
            description: "Rotate photos from a local folder. Tap to advance.",
            footprints: ["Card", "Banner", "Large"],
            defaultFootprint: "Card",
            configSchema: [
                { key: "folder", type: "string", label: "Photo folder", default: "~/Pictures/Wallpapers" },
                { key: "interval", type: "select", label: "Change every", options: ["30 sec", "5 min", "1 hour"], default: "5 min" }
            ],
            hasPillSummary: false,
            componentUrl: Qt.resolvedUrl("catalog/MemoriesWidget.qml")
        },
        {
            id: "media",
            name: "Media Controls",
            description: "MPRIS album art, playback controls, and seekable progress.",
            category: "Media",
            icon: "music_note",
            footprints: ["Tile", "Bar", "Card", "Banner"],
            defaultFootprint: "Bar",
            configSchema: [],
            hasPillSummary: true,
            componentUrl: Qt.resolvedUrl("catalog/MediaWidget.qml")
        }
    ].map(spec => Object.assign({}, spec, {
        supportsBackgroundToggle: spec.id !== "desktopentry",
        sizes: spec.footprints.map(name => Sizing.footprints[name]),
        defaultSize: Sizing.footprints[spec.defaultFootprint]
    }))

    readonly property var categories: ["All", "Time", "Weather", "Productivity", "Media", "System"]

    function specFor(typeId) {
        if (!typeId) return null;
        for (let i = 0; i < specs.length; i++) {
            if (specs[i].id === typeId) return specs[i];
        }
        return null;
    }

    function sizesFor(spec, surface) {
        if (!spec || (surface === "tab" && spec.desktopOnly)) return [];
        return spec.footprints.map(name => Sizing.footprints[name])
            .filter(size => Sizing.fitsSurface(size, surface));
    }

    function sizeName(size) { return Sizing.nameFor(size); }

    function layoutSize(instance) {
        const spec = specFor(instance.type);
        if (!spec) return [1, 1];
        const requested = instance.size || spec.defaultSize;
        const allowed = sizesFor(spec, instance.where);
        return Sizing.nearest(requested, allowed, true) || Sizing.nearest(requested, allowed, false);
    }

    function hasType(typeId) {
        return specFor(typeId) !== null;
    }

    function pillSummaryFor(inst) {
        if (!inst) return null;
        const sp = specFor(inst.type);
        if (!sp || !sp.hasPillSummary) return null;
        const t = inst.type;
        if (t === "weather") {
            return {
                icon: WeatherService.iconName,
                line1: WeatherService.available
                    ? ((WeatherService.tempC ? (WeatherService.tempC + " · ") : "") + (WeatherService.condition || "Weather"))
                    : "Weather",
                line2: WeatherService.available
                    ? ((WeatherService.highTempC && WeatherService.lowTempC)
                       ? ("H:" + WeatherService.highTempC + " L:" + WeatherService.lowTempC + (WeatherService.areaName ? (" · " + WeatherService.areaName) : ""))
                       : (WeatherService.areaName || "Forecast"))
                    : "Tap to expand widgets"
            };
        }
        if (t === "system") {
            return {
                icon: "memory",
                line1: "CPU " + SystemInfoService.cpuPercent + "% · RAM " + SystemInfoService.ramPercent + "%",
                line2: SystemInfoService.tempC + "°C · Xe " + SystemInfoService.gpuFreqMhz + " MHz"
            };
        }
        if (t === "calendar") {
            const ev = CalendarService.nextEvent;
            return {
                icon: "event",
                line1: ev ? ev.summary : ClockService.dateText,
                line2: ev ? (ev.dateKey + " · " + ev.timeLabel) : (CalendarService.hasSources ? "No upcoming events" : "Calendar")
            };
        }
        if (t === "tasks") {
            const n = TasksService.openCount;
            return {
                icon: "check_circle",
                line1: n === 0 ? "All tasks complete" : (n + (n === 1 ? " open task" : " open tasks")),
                line2: (TasksService.tasks.length > 0 && TasksService.tasks[0]) ? TasksService.tasks[0].text : "Tap to open Tasks"
            };
        }
        if (t === "media") {
            return {
                icon: "music_note",
                line1: MediaService.hasPlayer ? (MediaService.title || MediaService.identity || "Playing") : "Media",
                line2: MediaService.hasPlayer ? (MediaService.artist || MediaService.identity || (MediaService.playing ? "Playing" : "Paused")) : "Nothing playing"
            };
        }
        return null;
    }
}
