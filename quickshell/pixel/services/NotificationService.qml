pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../theme"

Singleton {
    id: root

    property bool dnd: false
    property bool toastPaused: false
    property var toastQueue: [] // [{ id, summary, body, appName, appIcon, timeStr, notif }]
    property var history: []    // [{ id, summary, body, appName, appIcon, timeStr, notif }]

    readonly property var currentToast: toastQueue.length > 0 ? toastQueue[0] : null
    readonly property int stackedCount: Math.max(0, toastQueue.length - 1)
    property int unreadCount: 0

    onDndChanged: {
        console.log("QS_DEBUG [Notification]", "dnd=" + dnd);
        if (dnd) toastQueue = [];
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            notif.tracked = true;
            const entry = {
                id: notif.id,
                summary: (notif.summary && notif.summary.trim() !== "") ? notif.summary : (notif.appName || "Notification"),
                body: notif.body || "",
                appName: notif.appName || "System",
                appIcon: notif.appIcon || "",
                timeStr: Qt.formatTime(new Date(), "HH:mm"),
                notif: notif
            };

            const isNew = !root.history.some(h => h.id === notif.id);
            root.history = [entry].concat(root.history.filter(h => h.id !== notif.id));
            if (isNew && !ShellState.notificationsOpen) {
                root.unreadCount += 1;
            }
            console.log("QS_DEBUG [Notification]", "received id=" + notif.id, "summary=" + entry.summary);

            if (!root.dnd) {
                root.toastQueue = [entry].concat(root.toastQueue.filter(t => t.id !== notif.id));
                toastTimer.restart();
            }

            notif.closed.connect(() => {
                root.removeById(notif.id);
            });
        }
    }

    Timer {
        id: toastTimer
        interval: Theme.durationToast
        repeat: false
        running: root.toastQueue.length > 0 && !root.toastPaused && !OsdService.active
        onTriggered: {
            if (root.toastQueue.length > 0) {
                root.toastQueue = root.toastQueue.slice(1);
                if (root.toastQueue.length > 0) restart();
            }
        }
    }

    function markRead() {
        if (unreadCount !== 0) {
            unreadCount = 0;
            console.log("QS_DEBUG [Notification]", "markRead");
        }
    }

    function toggleDnd() {
        dnd = !dnd;
    }

    function dismissToast(id) {
        toastQueue = toastQueue.filter(t => t.id !== id);
        console.log("QS_DEBUG [Notification]", "dismissToast id=" + id);
    }

    function removeById(id) {
        toastQueue = toastQueue.filter(t => t.id !== id);
        history = history.filter(h => h.id !== id);
        if (unreadCount > history.length) unreadCount = history.length;
    }

    function dismissNotification(entry) {
        if (!entry) return;
        removeById(entry.id);
        try {
            if (entry.notif) entry.notif.dismiss();
        } catch (e) {}
        console.log("QS_DEBUG [Notification]", "dismissed id=" + entry.id);
    }

    function clearAll() {
        const list = history.slice();
        for (let i = 0; i < list.length; i++) {
            try {
                if (list[i].notif) list[i].notif.dismiss();
            } catch (e) {}
        }
        history = [];
        toastQueue = [];
        unreadCount = 0;
        console.log("QS_DEBUG [Notification]", "clearAll");
    }
}
