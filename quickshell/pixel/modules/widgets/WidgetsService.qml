pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "WidgetSizing.js" as Sizing

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string configDir: homeDir + "/.config/hyprquickshell"
    readonly property string widgetsPath: configDir + "/widgets.json"
    readonly property string backupBadPath: configDir + "/widgets.json.bad"

    property bool desktopItemsReady: false
    property var instances: []       // Known, valid instances for UI rendering
    property var pillPages: []       // Ordered list of instanceIds
    property string lastRecoveredNote: ""

    property var _rawRootExtras: ({})
    property var _rawInstances: []   // Includes both known and unknown types/fields for round-trip preservation
    property var _warnedUnknownTypes: ({})
    property var _warnedUnknownFields: ({})
    property string _lastWrittenText: ""
    property string _pendingSaveText: ""
    property bool _recoveringBadFile: false
    property bool _writeQueued: false
    property bool _retriedEmptyOnce: false
    property int screensRevision: 0

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.syncDesktopItems()
    }

    function syncDesktopItems() {
        if (!desktopItemsReady) return;
        if (!ConfigService.desktopIconsEnabled) {
            const filtered = instances.filter(item => item.type !== "desktopentry");
            if (filtered.length !== instances.length) {
                instances = filtered;
                _scheduleSave();
            }
            return;
        }
        if (!DesktopItemsService.ready) return;
        const entries = DesktopItemsService.entries;
        const paths = entries.map(entry => entry.path);
        let next = instances.filter(item => item.type !== "desktopentry" || paths.includes(item.config.path));
        let changed = next.length !== instances.length;
        // Remove missing/hidden entries before allocating new cells.
        if (changed) instances = next;
        for (const entry of entries) {
            const existing = instances.find(item => item.type === "desktopentry" && item.config.path === entry.path);
            if (existing) {
                if (existing.config.name !== entry.name || existing.config.icon !== entry.icon || existing.config.kind !== entry.kind) {
                    instances = instances.map(item => item.id === existing.id ? Object.assign({}, item, {config: Object.assign({}, item.config, entry)}) : item);
                    changed = true;
                }
                continue;
            }
            const mon = primaryMonitorName();
            const sc = (Quickshell.screens || []).find(screen => screen.name === mon);
            const metrics = desktopGridMetrics(sc);
            const cell = findFirstFreeCell(mon, 1, 1, metrics.cols, metrics.rows, "");
            if (!cell) {
                DesktopItemsService.message = "Desktop grid is full. Items remain available in ~/Desktop.";
                break;
            }
            instances = instances.concat([{
                id: _generateId(), type: "desktopentry", size: [1, 1], where: "desktop",
                monitor: mon, cell: cell, order: 0, tone: "neutral",
                config: Object.assign({background: false}, entry)
            }]);
            changed = true;
        }
        if (changed) _scheduleSave();
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.screensRevision += 1;
            console.log("QS_DEBUG [Widgets]", "screensChanged count=" + (Quickshell.screens ? Quickshell.screens.length : 0));
        }
    }

    readonly property var tabInstances: {
        const list = (instances || []).filter(it => it && it.where === "tab" && WidgetRegistry.layoutSize(it)).map(it => layoutInstance(it));
        list.sort((a, b) => (a.order || 0) - (b.order || 0));
        return list;
    }

    readonly property var pillEntries: {
        const out = [];
        const pIds = pillPages || [];
        for (let i = 0; i < pIds.length; i++) {
            const inst = findInstance(pIds[i]);
            if (inst) {
                const sp = WidgetRegistry.specFor(inst.type);
                if (sp && sp.hasPillSummary) out.push(inst);
            }
        }
        return out;
    }

    WidgetSpec {
        id: specHelper
    }

    function layoutInstance(instance) {
        const result = _cloneObj(instance);
        result.size = WidgetRegistry.layoutSize(instance) || instance.size;
        return result;
    }

    function primaryMonitorName() {
        const screens = Quickshell.screens || [];
        if (screens.length > 0 && screens[0] && screens[0].name) return screens[0].name;
        return "eDP-1";
    }

    function monitorExists(name) {
        if (!name) return false;
        const screens = Quickshell.screens || [];
        for (let i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name === name) return true;
        }
        return false;
    }

    function _generateId() {
        const chars = "abcdefghijklmnopqrstuvwxyz0123456789";
        let out = "w_";
        for (let i = 0; i < 6; i++) {
            out += chars.charAt(Math.floor(Math.random() * chars.length));
        }
        return findInstance(out) ? _generateId() : out;
    }

    function _cloneObj(obj) {
        try {
            return JSON.parse(JSON.stringify(obj || {}));
        } catch (e) {
            return ({});
        }
    }

    function _warnOnce(bucket, key, message) {
        if (!key || bucket[key]) return;
        bucket[key] = true;
        console.warn("[WidgetsService]", message, key);
    }

    function findInstance(id) {
        if (!id) return null;
        const list = instances || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === id) return list[i];
        }
        return null;
    }

    function hasDesktopType(typeId) {
        const list = instances || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].where === "desktop" && list[i].type === typeId) return true;
        }
        return false;
    }

    readonly property int desktopCellWidth: Theme.widgetCellWidth
    readonly property int desktopCellHeight: Theme.widgetCellHeight
    readonly property int desktopGap: Theme.widgetCellGap

    function desktopColumnsFor(screenWidth) {
        const usableW = Math.max(desktopCellWidth * 2, (screenWidth || 1920) - Theme.spaceLg * 2);
        return Math.max(2, Math.floor((usableW + desktopGap) / (desktopCellWidth + desktopGap)));
    }

    function desktopRowsFor(screenHeight) {
        const topReserved = Theme.barIslandHeight + Theme.barOuterMargin + Theme.spaceMd;
        const bottomReserved = Theme.dockTotalHeight + Theme.spaceMd * 2;
        const usableH = Math.max(desktopCellHeight * 2, (screenHeight || 1080) - topReserved - bottomReserved);
        return Math.max(2, Math.floor((usableH + desktopGap) / (desktopCellHeight + desktopGap)));
    }

    function desktopGridMetrics(screen) {
        const sw = (screen && screen.width) ? screen.width : 1920;
        const sh = (screen && screen.height) ? screen.height : 1080;
        return {
            cols: desktopColumnsFor(sw),
            rows: desktopRowsFor(sh)
        };
    }

    function desktopWorkArea(screen) {
        const sw = (screen && screen.width) ? screen.width : 1920;
        const sh = (screen && screen.height) ? screen.height : 1080;
        
        const gap = desktopGap;
        const cols = desktopColumnsFor(sw);
        const rows = desktopRowsFor(sh);
        const gridW = cols * desktopCellWidth + Math.max(0, cols - 1) * gap;
        const topReserved = Theme.barIslandHeight + Theme.barOuterMargin + Theme.spaceMd;
        const bottomReserved = Theme.dockTotalHeight + Theme.spaceMd * 2;
        const availH = Math.max(desktopCellHeight, sh - topReserved - bottomReserved);
        const gridH = rows * desktopCellHeight + Math.max(0, rows - 1) * gap;
        const originX = Math.max(Theme.spaceLg, Math.round((sw - gridW) / 2));
        const originY = topReserved + Math.max(0, Math.round((availH - gridH) / 2));
        return {
            originX: originX,
            originY: originY,
            cols: cols,
            rows: rows,
            cellWidth: desktopCellWidth,
            cellHeight: desktopCellHeight,
            gap: gap,
            topReserved: topReserved,
            bottomReserved: bottomReserved
        };
    }

    function desktopInstancesFor(screenName) {
        const _rev = screensRevision;
        const primary = primaryMonitorName();
        const target = screenName || primary;
        const list = (instances || []).map(it => layoutInstance(it));

        if (target !== primary) {
            const out = [];
            for (let i = 0; i < list.length; i++) {
                const it = list[i];
                if (it && it.where === "desktop" && (it.monitor || primary) === target) {
                    out.push(it);
                }
            }
            return out;
        }

        // On primary monitor: keep native widgets at saved cells, then re-pack orphans from disconnected monitors row-by-row from top-left
        const nativeOut = [];
        const orphans = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it || it.where !== "desktop") continue;
            const mon = it.monitor || primary;
            if (mon === primary) {
                nativeOut.push(it);
            } else if (!monitorExists(mon)) {
                orphans.push(it);
            }
        }
        if (orphans.length === 0) return nativeOut;

        const sc = (Quickshell.screens || []).find(s => s && s.name === primary) || (Quickshell.screens ? Quickshell.screens[0] : null);
        const m = desktopGridMetrics(sc);
        const occ = {};

        function markOcc(col, row, w, h) {
            for (let dc = 0; dc < w; dc++) {
                for (let dr = 0; dr < h; dr++) {
                    occ[(col + dc) + "," + (row + dr)] = true;
                }
            }
        }

        function fitsOcc(col, row, w, h, maxC, maxR) {
            if (col < 0 || row < 0 || (col + w) > maxC || (row + h) > maxR) return false;
            for (let dc = 0; dc < w; dc++) {
                for (let dr = 0; dr < h; dr++) {
                    if (occ[(col + dc) + "," + (row + dr)]) return false;
                }
            }
            return true;
        }

        for (let i = 0; i < nativeOut.length; i++) {
            const n = nativeOut[i];
            const nc = n.cell ? (n.cell[0] || 0) : 0;
            const nr = n.cell ? (n.cell[1] || 0) : 0;
            const nw = n.size ? (n.size[0] || 1) : 1;
            const nh = n.size ? (n.size[1] || 1) : 1;
            markOcc(nc, nr, nw, nh);
        }

        orphans.sort((a, b) => {
            const ma = a.monitor || "";
            const mb = b.monitor || "";
            if (ma !== mb) return ma < mb ? -1 : 1;
            const ra = a.cell ? (a.cell[1] || 0) : 0;
            const rb = b.cell ? (b.cell[1] || 0) : 0;
            if (ra !== rb) return ra - rb;
            const ca = a.cell ? (a.cell[0] || 0) : 0;
            const cb = b.cell ? (b.cell[0] || 0) : 0;
            return ca - cb;
        });

        const result = nativeOut.slice();
        for (let i = 0; i < orphans.length; i++) {
            const orph = _cloneObj(orphans[i]);
            const ow = orph.size ? (orph.size[0] || 1) : 1;
            const oh = orph.size ? (orph.size[1] || 1) : 1;
            let placed = false;
            for (let r = 0; !placed && r <= Math.max(0, m.rows + 6 - oh); r++) {
                for (let c = 0; c <= Math.max(0, m.cols - ow); c++) {
                    if (fitsOcc(c, r, ow, oh, m.cols, m.rows + 8)) {
                        markOcc(c, r, ow, oh);
                        orph.cell = [c, r];
                        placed = true;
                        break;
                    }
                }
            }
            result.push(orph);
        }
        return result;
    }

    function tabLayout(innerWidth, cols, overrideList) {
        const gap = Theme.widgetCellGap;
        const cellW = Theme.widgetCellWidth;
        cols = Theme.widgetTabColumns;
        const cellH = Theme.widgetCellHeight;
        const list = overrideList || tabInstances || [];
        const occupied = {}; // "c,r" -> true
        const placed = [];
        let maxBottom = 0;

        function fitsAt(c, r, w, h) {
            if (c + w > cols) return false;
            for (let dc = 0; dc < w; dc++) {
                for (let dr = 0; dr < h; dr++) {
                    if (occupied[(c + dc) + "," + (r + dr)]) return false;
                }
            }
            return true;
        }

        function markUsed(c, r, w, h) {
            for (let dc = 0; dc < w; dc++) {
                for (let dr = 0; dr < h; dr++) {
                    occupied[(c + dc) + "," + (r + dr)] = true;
                }
            }
        }

        for (let i = 0; i < list.length; i++) {
            const inst = layoutInstance(list[i]);
            const rawW = (inst.size && inst.size[0]) ? inst.size[0] : 2;
            const rawH = (inst.size && inst.size[1]) ? inst.size[1] : 1;
            const w = Math.max(1, Math.min(cols, rawW));
            const h = Math.max(1, Math.min(4, rawH));
            let placedCol = 0;
            let placedRow = 0;
            let found = false;
            const startRow = 0;
            for (let r = startRow; !found && r < 200; r++) {
                if (w === cols) {
                    // Full-width widget always starts on a fresh empty row
                    if (fitsAt(0, r, cols, h)) {
                        placedCol = 0;
                        placedRow = r;
                        found = true;
                        break;
                    }
                } else {
                    for (let c = 0; c <= cols - w; c++) {
                        if (fitsAt(c, r, w, h)) {
                            placedCol = c;
                            placedRow = r;
                            found = true;
                            break;
                        }
                    }
                }
            }
            markUsed(placedCol, placedRow, w, h);
            const pxX = placedCol * (cellW + gap);
            const pxY = placedRow * (cellH + gap);
            const pxW = w * cellW + (w - 1) * gap;
            const pxH = h * cellH + (h - 1) * gap;
            if (pxY + pxH > maxBottom) maxBottom = pxY + pxH;
            placed.push({
                instance: inst,
                index: i,
                col: placedCol,
                row: placedRow,
                x: pxX,
                y: pxY,
                w: w,
                h: h,
                width: pxW,
                height: pxH
            });
        }

        return {
            items: placed,
            cellW: cellW,
            cellH: cellH,
            contentHeight: maxBottom
        };
    }

    function isAreaFree(monitorName, col, row, w, h, ignoreId, maxCols, maxRows) {
        if (col < 0 || row < 0 || w < 1 || h < 1) return false;
        if (maxCols > 0 && (col + w) > maxCols) return false;
        if (maxRows > 0 && (row + h) > maxRows) return false;
        const list = desktopInstancesFor(monitorName);
        for (let i = 0; i < list.length; i++) {
            const o = list[i];
            if (ignoreId && o.id === ignoreId) continue;
            const oc = o.cell ? (o.cell[0] || 0) : 0;
            const orow = o.cell ? (o.cell[1] || 0) : 0;
            const ow = o.size ? (o.size[0] || 1) : 1;
            const oh = o.size ? (o.size[1] || 1) : 1;
            const overlapX = col < (oc + ow) && (col + w) > oc;
            const overlapY = row < (orow + oh) && (row + h) > orow;
            if (overlapX && overlapY) return false;
        }
        return true;
    }

    function findFirstFreeCell(monitorName, w, h, maxCols, maxRows, ignoreId) {
        const cols = maxCols > 0 ? maxCols : 12;
        const rows = maxRows > 0 ? maxRows : 6;
        for (let r = 0; r <= Math.max(0, rows - h); r++) {
            for (let c = 0; c <= Math.max(0, cols - w); c++) {
                if (isAreaFree(monitorName, c, r, w, h, ignoreId, cols, rows)) {
                    return [c, r];
                }
            }
        }
        return null;
    }

    function _defaultInstances() {
        return [
            {
                id: "w_glance01",
                type: "ataglance",
                size: [2, 1],
                where: "desktop",
                monitor: primaryMonitorName(),
                cell: [0, 0],
                tone: "neutral",
                config: {}
            },
            {
                id: "w_weather01",
                type: "weather",
                size: [4, 2],
                where: "tab",
                order: 0,
                tone: "neutral",
                config: {}
            },
            {
                id: "w_clock01",
                type: "clock",
                size: [2, 1],
                where: "tab",
                order: 1,
                tone: "neutral",
                config: { style: "digital" }
            },
            {
                id: "w_power01",
                type: "batterypower",
                size: [2, 1],
                where: "tab",
                order: 2,
                tone: "neutral",
                config: {}
            }
        ];
    }

    function _knownKeys() {
        return { id: true, type: true, size: true, where: true, order: true, monitor: true, cell: true, tone: true, config: true };
    }

    function _validateAndBuild(rawObj) {
        const knownTop = { version: true, instances: true, pillPages: true };
        const topExtras = {};
        for (const k in rawObj) {
            if (!knownTop[k]) topExtras[k] = rawObj[k];
        }
        _rawRootExtras = topExtras;

        const rawList = rawObj.instances;
        const validKnown = [];
        const preservedRaw = [];
        const knownKeys = _knownKeys();

        for (let i = 0; i < rawList.length; i++) {
            const rawItem = rawList[i];
            if (!rawItem || typeof rawItem !== "object" || typeof rawItem.id !== "string" || typeof rawItem.type !== "string") {
                _warnOnce(_warnedUnknownFields, "malformed_" + i, "Skipping malformed widget entry at index " + i);
                continue;
            }
            const cloned = _cloneObj(rawItem);
            preservedRaw.push(cloned);

            const sp = WidgetRegistry.specFor(cloned.type);
            if (!sp) {
                _warnOnce(_warnedUnknownTypes, cloned.type, "Skipping unknown widget type (preserved on write):");
                continue;
            }

            // Warn once per unknown instance field (preserved in _rawInstances)
            for (const fk in cloned) {
                if (!knownKeys[fk]) {
                    _warnOnce(_warnedUnknownFields, fk, "Preserving unknown instance field:");
                }
            }

            const where = (cloned.where === "desktop") ? "desktop" : "tab";
            const size = Array.isArray(cloned.size) ? cloned.size.slice() : sp.defaultSize.slice();
            const tone = (cloned.tone === "secondary" || cloned.tone === "primary" || cloned.tone === "tertiary") ? cloned.tone : "neutral";
            const cfg = (cloned.config && typeof cloned.config === "object") ? _cloneObj(cloned.config) : ({});
            // Apply schema defaults without clobbering user values
            const schema = sp.configSchema || [];
            for (let s = 0; s < schema.length; s++) {
                if (cfg[schema[s].key] === undefined && schema[s].default !== undefined) {
                    cfg[schema[s].key] = schema[s].default;
                }
            }

            const clean = {
                id: cloned.id,
                type: cloned.type,
                size: size,
                where: where,
                order: typeof cloned.order === "number" ? cloned.order : i,
                monitor: typeof cloned.monitor === "string" ? cloned.monitor : root.primaryMonitorName(),
                cell: (Array.isArray(cloned.cell) && cloned.cell.length >= 2) ? [parseInt(cloned.cell[0]) || 0, parseInt(cloned.cell[1]) || 0] : [0, 0],
                tone: tone,
                config: cfg
            };
            validKnown.push(clean);
        }

        desktopItemsReady = true;
        _rawInstances = preservedRaw;
        instances = validKnown;
        pillPages = Array.isArray(rawObj.pillPages) ? rawObj.pillPages.map(x => "" + x) : [];
        console.log("QS_DEBUG [Widgets]", "loaded known=" + validKnown.length, "raw=" + preservedRaw.length, "pillPages=" + pillPages.length);
    }

    function _syncRawFromKnown(updatedKnown) {
        const byId = ({});
        for (let i = 0; i < updatedKnown.length; i++) {
            byId[updatedKnown[i].id] = updatedKnown[i];
        }
        const nextRaw = [];
        const seen = ({});

        for (let i = 0; i < _rawInstances.length; i++) {
            const r = _rawInstances[i];
            if (!r || !r.id) continue;
            if (!WidgetRegistry.hasType(r.type)) {
                // Unknown types stay untouched
                nextRaw.push(r);
                seen[r.id] = true;
                continue;
            }
            const k = byId[r.id];
            if (k) {
                const merged = _cloneObj(r);
                merged.id = k.id;
                merged.type = k.type;
                merged.size = WidgetRegistry.layoutSize(k) || k.size;
                merged.where = k.where;
                merged.order = k.order;
                merged.monitor = k.monitor;
                merged.cell = k.cell;
                merged.tone = k.tone;
                merged.config = k.config;
                nextRaw.push(merged);
                seen[r.id] = true;
            }
        }
        for (let i = 0; i < updatedKnown.length; i++) {
            const k = updatedKnown[i];
            if (!seen[k.id]) {
                nextRaw.push(_cloneObj(k));
            }
        }
        _rawInstances = nextRaw;
    }

    property var layouts: []
    property bool layoutsReady: false
    FileView {
        id: layoutsFile
        path: root.configDir + "/desktop-layouts.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const items = JSON.parse(text());
                if (!Array.isArray(items) || items.some(l => !l || typeof l.name !== "string" || !Array.isArray(l.instances))) return;
                root.layouts = items;
                root.layoutsReady = true;
            } catch (e) { console.warn("Unable to read desktop layouts", e); }
        }
        onLoadFailed: error => root.layoutsReady = error === FileViewError.FileNotFound
        onSaveFailed: error => console.warn("Unable to save desktop layouts", error)
    }

    function storeLayouts(items) {
        if (!layoutsReady) return;
        layouts = items;
        layoutsFile.setText(JSON.stringify(items, null, 2));
    }

    property var undoLayout: null

    function snapshot(name) {
        _syncRawFromKnown(instances);
        return { name: name, wallpaper: WallpaperService.currentWallpaper,
                 instances: _cloneObj(_rawInstances), pillPages: pillPages.slice() };
    }

    function saveLayout(name) {
        const label = name.trim();
        if (!desktopItemsReady || !label || layouts.some(l => l.name === label)) return;
        storeLayouts(layouts.concat([snapshot(label)]));
    }

    function removeLayout(index) {
        storeLayouts(layouts.filter((l,i) => i !== index));
    }

    function applyLayout(layout) {
        if (!desktopItemsReady || !layout || !Array.isArray(layout.instances)) return;
        undoLayout = snapshot("Previous");
        _validateAndBuild(Object.assign({}, _rawRootExtras, {
            instances: layout.instances, pillPages: layout.pillPages
        }));
        syncDesktopItems();
        _scheduleSave();
        if (layout.wallpaper && layout.wallpaper !== WallpaperService.currentWallpaper)
            WallpaperService.select(layout.wallpaper);
    }

    function _scheduleSave() {
        _syncRawFromKnown(instances);
        const doc = _cloneObj(_rawRootExtras);
        doc.version = 1;
        doc.instances = _rawInstances;
        doc.pillPages = pillPages || [];
        _pendingSaveText = JSON.stringify(doc, null, 2) + "\n";
        saveTimer.restart();
    }

    function _applyJson(rawText) {
        if (!rawText || rawText.trim() === "") {
            if (!_retriedEmptyOnce) {
                _retriedEmptyOnce = true;
                emptyRetryTimer.restart();
                return;
            }
            _retriedEmptyOnce = false;
            _recoverCorrupt("Empty widgets.json");
            return;
        }
        emptyRetryTimer.stop();
        _retriedEmptyOnce = false;
        if (rawText === _lastWrittenText) {
            return;
        }
        try {
            const parsed = JSON.parse(rawText);
            if (!parsed || typeof parsed !== "object" || !Array.isArray(parsed.instances)) {
                _recoverCorrupt("Invalid widgets.json schema");
                return;
            }
            _validateAndBuild(parsed);
        } catch (e) {
            _recoverCorrupt("JSON parse failure: " + e);
        }
    }

    function _recoverCorrupt(reason) {
        if (_recoveringBadFile) return;
        _recoveringBadFile = true;
        console.warn("[WidgetsService] Corrupt widgets.json, backing up to widgets.json.bad:", reason);
        lastRecoveredNote = "Recovered corrupt widgets.json (" + reason + ")";
        recoverProc.running = false;
        recoverProc.running = true;
    }

    function _writeDefaultFile() {
        const def = {
            version: 1,
            instances: _defaultInstances(),
            pillPages: []
        };
        _validateAndBuild(def);
        _pendingSaveText = JSON.stringify(def, null, 2) + "\n";
        saveTimer.stop();
        _performAtomicWrite();
    }

    function _performAtomicWrite() {
        if (_pendingSaveText === "") return;
        if (atomicWriteProc.running) {
            _writeQueued = true;
            return;
        }
        _writeQueued = false;
        const payload = _pendingSaveText;
        _lastWrittenText = payload;
        atomicWriteProc.command = [
            "python3", "-c",
            "import os,sys; d=os.path.dirname(sys.argv[1]); os.makedirs(d,exist_ok=True); t=sys.argv[1]+'.tmp'; open(t,'w',encoding='utf-8').write(sys.argv[2]); os.replace(t,sys.argv[1])",
            root.widgetsPath,
            payload
        ];
        atomicWriteProc.running = true;
    }

    // ── CRUD Operations ──────────────────────────────────────────────────────
    function addInstance(typeId, where, requestedSize, monitorName, requestedCell, requestedTone, requestedBackground) {
        const sp = WidgetRegistry.specFor(typeId);
        if (!sp) return "";
        const targetWhere = (where === "desktop") ? "desktop" : "tab";
        const finalSize = specHelper.clampSize(requestedSize || sp.defaultSize, WidgetRegistry.sizesFor(sp, targetWhere));
        if (!finalSize) return "";
        const finalTone = (requestedTone === "secondary" || requestedTone === "primary" || requestedTone === "tertiary") ? requestedTone : "neutral";
        const cfg = ({});
        cfg.background = requestedBackground !== false;
        const schema = sp.configSchema || [];
        for (let i = 0; i < schema.length; i++) {
            if (schema[i].default !== undefined) cfg[schema[i].key] = schema[i].default;
        }

        const mon = monitorName || primaryMonitorName();
        let cell = [0, 0];
        let order = 0;
        if (targetWhere === "tab") {
            order = tabInstances.length;
        } else {
            const sc = (Quickshell.screens || []).find(s => s && s.name === mon) || (Quickshell.screens ? Quickshell.screens[0] : null);
            const m = desktopGridMetrics(sc);
            if (Array.isArray(requestedCell) && requestedCell.length >= 2 && isAreaFree(mon, requestedCell[0], requestedCell[1], finalSize[0], finalSize[1], "", m.cols, m.rows)) {
                cell = [requestedCell[0], requestedCell[1]];
            } else {
                cell = findFirstFreeCell(mon, finalSize[0], finalSize[1], m.cols, m.rows, "");
            }
        }

        if (!cell) return "";
        const inst = {
            id: _generateId(),
            type: sp.id,
            size: finalSize,
            where: targetWhere,
            order: order,
            monitor: mon,
            cell: cell,
            tone: finalTone,
            config: cfg
        };
        const next = instances.slice();
        next.push(inst);
        instances = next;
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "added=" + inst.id, "type=" + inst.type, "where=" + inst.where);
        return inst.id;
    }

    function removeInstance(id) {
        if (!id) return false;
        const entry = findInstance(id);
        if (entry && entry.type === "desktopentry") {
            DesktopItemsService.hide(entry.config.path);
            return true;
        }
        const prevLen = instances.length;
        const next = instances.filter(it => it.id !== id);
        if (next.length === prevLen) return false;
        instances = next;
        _normalizeTabOrder();
        if (hasPillPage(id)) {
            pillPages = pillPages.filter(p => p !== id);
        }
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "removed=" + id);
        return true;
    }

    function moveInstance(id, targetWhere, monitorName, cell) {
        const next = instances.map(it => _cloneObj(it));
        let found = null;
        for (let i = 0; i < next.length; i++) {
            if (next[i].id === id) { found = next[i]; break; }
        }
        if (!found) return false;

        const sp = WidgetRegistry.specFor(found.type);
        const dest = (targetWhere === "desktop") ? "desktop" : "tab";
        const sourceSize = WidgetRegistry.layoutSize(found) || found.size;
        const destinationSize = Sizing.nearest(sourceSize, WidgetRegistry.sizesFor(sp, dest), true);
        if (!destinationSize) return false;
        found.size = destinationSize;

        found.where = dest;
        if (dest === "tab") {
            const tabCount = next.filter(it => it.where === "tab" && it.id !== id).length;
            found.order = tabCount;
        } else {
            const mon = monitorName || found.monitor || primaryMonitorName();
            const sc = (Quickshell.screens || []).find(s => s && s.name === mon) || (Quickshell.screens ? Quickshell.screens[0] : null);
            const m = desktopGridMetrics(sc);
            found.monitor = mon;
            if (Array.isArray(cell) && cell.length >= 2 && isAreaFree(mon, cell[0], cell[1], found.size[0], found.size[1], id, m.cols, m.rows)) {
                found.cell = [cell[0], cell[1]];
            } else {
                found.cell = findFirstFreeCell(mon, found.size[0], found.size[1], m.cols, m.rows, id);
            }
        }
        if (dest === "desktop" && !found.cell) return false;
        instances = next;
        _normalizeTabOrder();
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "moved=" + id, "where=" + dest);
        return true;
    }

    function moveDesktopCell(id, monitorName, col, row) {
        const next = instances.map(it => _cloneObj(it));
        let found = null;
        for (let i = 0; i < next.length; i++) {
            if (next[i].id === id) { found = next[i]; break; }
        }
        if (!found || found.where !== "desktop") return false;
        const mon = monitorName || found.monitor || primaryMonitorName();
        const sc = (Quickshell.screens || []).find(s => s && s.name === mon) || (Quickshell.screens ? Quickshell.screens[0] : null);
        const m = desktopGridMetrics(sc);
        const effectiveSize = WidgetRegistry.layoutSize(found) || found.size;
        if (!isAreaFree(mon, col, row, effectiveSize[0], effectiveSize[1], id, m.cols, m.rows)) {
            return false;
        }
        found.monitor = mon;
        found.cell = [col, row];
        instances = next;
        _scheduleSave();
        return true;
    }

    function moveDesktopCells(moves, monitorName) {
        if (!moves || moves.length === 0) return false;
        const mon = monitorName || primaryMonitorName();
        const sc = (Quickshell.screens || []).find(s => s && s.name === mon) || (Quickshell.screens ? Quickshell.screens[0] : null);
        const m = desktopGridMetrics(sc);
        const movingIds = {};
        for (let i = 0; i < moves.length; i++) movingIds[moves[i].id] = true;
        const others = desktopInstancesFor(mon).filter(o => !movingIds[o.id]);
        const next = instances.map(it => _cloneObj(it));
        for (let i = 0; i < moves.length; i++) {
            const mv = moves[i];
            const found = next.find(it => it.id === mv.id);
            if (!found || found.where !== "desktop") return false;
            const sz = WidgetRegistry.layoutSize(found) || found.size || [1, 1];
            const w = sz[0] || 1, h = sz[1] || 1;
            if (mv.col < 0 || mv.row < 0 || mv.col + w > m.cols || mv.row + h > m.rows) return false;
            for (let j = 0; j < others.length; j++) {
                const o = others[j];
                const oc = o.cell ? (o.cell[0] || 0) : 0;
                const orow = o.cell ? (o.cell[1] || 0) : 0;
                const osz = WidgetRegistry.layoutSize(o) || o.size || [1, 1];
                const ow = osz[0] || 1, oh = osz[1] || 1;
                if (mv.col < oc + ow && mv.col + w > oc && mv.row < orow + oh && mv.row + h > orow) return false;
            }
            found.monitor = mon;
            found.cell = [mv.col, mv.row];
        }
        instances = next;
        _scheduleSave();
        return true;
    }

    function canResizeInstance(id, newSize) {
        const found = findInstance(id);
        if (!found) return false;
        const allowed = WidgetRegistry.sizesFor(WidgetRegistry.specFor(found.type), found.where);
        if (!Array.isArray(newSize) || !allowed.some(sz => sz[0] === newSize[0] && sz[1] === newSize[1])) return false;
        if (found.where === "desktop") {
            const mon = found.monitor || primaryMonitorName();
            const sc = (Quickshell.screens || []).find(screen => screen && screen.name === mon);
            const metrics = desktopGridMetrics(sc);
            return isAreaFree(mon, found.cell[0], found.cell[1], newSize[0], newSize[1], id, metrics.cols, metrics.rows);
        }
        const before = tabLayout(0, Theme.widgetTabColumns).items;
        const after = tabLayout(0, Theme.widgetTabColumns, tabInstances.map(instance => {
            if (instance.id !== id) return instance;
            const copy = _cloneObj(instance);
            copy.size = newSize;
            return copy;
        })).items;
        return before.every(item => {
            if (item.instance.id === id) return true;
            const next = after.find(other => other.instance.id === item.instance.id);
            return next && next.col === item.col && next.row === item.row;
        });
    }

    function resizeInstance(id, newSize) {
        if (!canResizeInstance(id, newSize)) return false;
        const next = instances.map(it => _cloneObj(it));
        let found = null;
        for (let i = 0; i < next.length; i++) {
            if (next[i].id === id) { found = next[i]; break; }
        }
        if (!found) return false;
        const sp = WidgetRegistry.specFor(found.type);
        const allowed = WidgetRegistry.sizesFor(sp, found.where);
        if (!Array.isArray(newSize) || !allowed.some(sz => sz[0] === newSize[0] && sz[1] === newSize[1])) return false;
        const clamped = newSize.slice();
        if (found.where === "desktop") {
            const mon = found.monitor || primaryMonitorName();
            const sc = (Quickshell.screens || []).find(s => s && s.name === mon) || (Quickshell.screens ? Quickshell.screens[0] : null);
            const m = desktopGridMetrics(sc);
            const c = found.cell ? found.cell[0] : 0;
            const r = found.cell ? found.cell[1] : 0;
            if (!isAreaFree(mon, c, r, clamped[0], clamped[1], id, m.cols, m.rows)) {
                return false;
            }
        }
        found.size = clamped;
        instances = next;
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "resized=" + id, "size=" + clamped[0] + "x" + clamped[1]);
        return true;
    }

    function setTone(id, tone) {
        if (tone !== "secondary" && tone !== "neutral" && tone !== "primary" && tone !== "tertiary") return false;
        const next = instances.map(it => {
            const c = _cloneObj(it);
            if (c.id === id) c.tone = tone;
            return c;
        });
        instances = next;
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "tone=" + id, tone);
        return true;
    }

    function setConfig(id, key, value) {
        if (!id || !key) return;
        const next = instances.map(it => {
            const c = _cloneObj(it);
            if (c.id === id) {
                if (!c.config || typeof c.config !== "object") c.config = ({});
                c.config[key] = value;
            }
            return c;
        });
        instances = next;
        _scheduleSave();
    }

    function reorderTab(fromIdx, toIdx) {
        const tabs = tabInstances.map(it => _cloneObj(it));
        if (fromIdx < 0 || fromIdx >= tabs.length || toIdx < 0 || toIdx >= tabs.length || fromIdx === toIdx) return false;
        const moved = tabs.splice(fromIdx, 1)[0];
        tabs.splice(toIdx, 0, moved);
        const orderMap = ({});
        for (let i = 0; i < tabs.length; i++) {
            orderMap[tabs[i].id] = i;
        }
        const next = instances.map(it => {
            const c = _cloneObj(it);
            if (c.where === "tab" && orderMap[c.id] !== undefined) {
                c.order = orderMap[c.id];
            }
            return c;
        });
        instances = next;
        _scheduleSave();
        return true;
    }

    function _normalizeTabOrder() {
        const tabs = (instances || []).filter(it => it && it.where === "tab");
        tabs.sort((a, b) => (a.order || 0) - (b.order || 0));
        const orderMap = ({});
        for (let i = 0; i < tabs.length; i++) orderMap[tabs[i].id] = i;
        for (let i = 0; i < instances.length; i++) {
            if (instances[i].where === "tab" && orderMap[instances[i].id] !== undefined) {
                instances[i].order = orderMap[instances[i].id];
            }
        }
    }

    function hasPillPage(id) {
        return (pillPages || []).indexOf(id) !== -1;
    }

    function togglePillPage(id) {
        const inst = findInstance(id);
        if (!inst) return false;
        const sp = WidgetRegistry.specFor(inst.type);
        if (!sp || !sp.hasPillSummary) return false;
        const cur = (pillPages || []).slice();
        const idx = cur.indexOf(id);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.push(id);
        pillPages = cur;
        _scheduleSave();
        console.log("QS_DEBUG [Widgets]", "pillPages=" + JSON.stringify(pillPages));
        return true;
    }

    // ── Processes & FileView ─────────────────────────────────────────────────
    Timer {
        id: emptyRetryTimer
        interval: Theme.durationState
        repeat: false
        onTriggered: widgetsFile.reload()
    }

    Timer {
        id: saveTimer
        interval: Theme.widgetSaveDebounce
        repeat: false
        onTriggered: root._performAtomicWrite()
    }

    Process {
        id: atomicWriteProc
        command: ["true"]
        onExited: (code, status) => {
            if (code !== 0) {
                console.warn("[WidgetsService] Atomic write failed with code:", code);
            }
            if (root._writeQueued) {
                root._performAtomicWrite();
            }
        }
    }

    Process {
        id: recoverProc
        command: ["sh", "-c", "mkdir -p \"$1\" && mv -f \"$2\" \"$3\" 2>/dev/null || true", "_", root.configDir, root.widgetsPath, root.backupBadPath]
        onExited: (code, status) => {
            root._recoveringBadFile = false;
            root._writeDefaultFile();
        }
    }

    FileView {
        id: widgetsFile
        path: root.widgetsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._applyJson(text())
        onLoadFailed: err => {
            root._writeDefaultFile();
        }
    }
}
