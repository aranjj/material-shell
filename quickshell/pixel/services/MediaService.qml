pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    property string preferredIdentity: ""
    property bool positionPollingActive: false
    property int positionSubscriberCount: 0
    property real _lastSeekTarget: -1
    property double _lastSeekAt: 0
    property var _lastSeekPlayer: null

    function acquirePosition() { positionSubscriberCount += 1; }
    function releasePosition() { if (positionSubscriberCount > 0) positionSubscriberCount -= 1; }

    readonly property var players: Mpris.players.values || []

    // Adapted scoring algorithm from legacy Bar.qml / DynamicIsland.qml
    readonly property var activePlayer: {
        if (!players || players.length === 0) return null;

        let best = null;
        let bestScore = -99999;

        for (let i = 0; i < players.length; i++) {
            const p = players[i];
            if (!p) continue;

            let score = 0;
            if (preferredIdentity && p.identity === preferredIdentity) score += 50000;

            if (p.playbackState === MprisPlaybackState.Playing) score += 10000;
            else if (p.playbackState === MprisPlaybackState.Paused) score += 5000;
            else score += 1000;

            const artUrlStr = p.trackArtUrl ? ("" + p.trackArtUrl).trim() : "";
            if (artUrlStr.length > 0) score += 3000;

            const artistStr = p.trackArtist ? ("" + p.trackArtist).trim() : "";
            if (artistStr.length > 0) score += 500;

            const titleStr = p.trackTitle ? ("" + p.trackTitle).trim() : "";
            if (titleStr.length > 0) score += 300;

            const id = ((p.identity || "") + " " + (p.dbusName || "")).toLowerCase();
            if (id.includes("plasma-browser-integration")) score += 1500;
            else if (id.includes("spotify") || id.includes("cider") || id.includes("rhythmbox") || id.includes("amberol")) score += 1000;
            else if ((id.includes("firefox") || id.includes("chromium")) && artUrlStr.length === 0) score -= 2000;

            if (score > bestScore) {
                bestScore = score;
                best = p;
            }
        }
        return best;
    }

    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool playing: activePlayer ? activePlayer.playbackState === MprisPlaybackState.Playing : false
    readonly property string identity: activePlayer ? (activePlayer.identity || "") : ""
    readonly property string title: activePlayer ? (activePlayer.trackTitle || "") : ""
    readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""
    readonly property string album: activePlayer ? (activePlayer.trackAlbum || "") : ""
    readonly property string artUrl: {
        if (!activePlayer || !activePlayer.trackArtUrl) return "";
        const raw = ("" + activePlayer.trackArtUrl).trim();
        return raw.startsWith("/") ? ("file://" + raw) : raw;
    }
    function sourceUrl(player) {
        const metadata = player ? player.metadata : null;
        return metadata && metadata["xesam:url"] ? String(metadata["xesam:url"]) : "";
    }
    // Firefox can publish the page title first, then the media session title.
    // Ignore browser branding and never pair two generic tab titles.
    function trackName(player) {
        return String(player?.trackTitle || "").replace(/\s+[|–-]\s+YouTube Music$/i, "")
            .trim().toLowerCase().replace(/^youtube music$/, "");
    }

    function videoId(url) {
        const match = url.match(/[?&]v=([^&#]+)/);
        return match ? match[1] : "";
    }

    // Plasma exposes artwork and controls, but its position and length may
    // span several songs. A position difference is not a change of source.
    readonly property var timelinePlayer: {
        const selected = activePlayer;
        if (!selected || !String(selected.dbusName).includes("plasma-browser-integration"))
            return selected || null;
        const url = sourceUrl(selected);
        const video = videoId(url);
        const name = trackName(selected);
        const music = /^https?:\/\/music\.youtube\.com\//i.test(url);
        // Do not use a browser page title as a song identifier.
        if (music && !name) return null;
        let match = null;
        let waiting = false;
        for (const candidate of players) {
            if (!candidate || !/firefox|chromium|chrome|brave/i.test(candidate.dbusName)) continue;
            const other = sourceUrl(candidate);
            const sameSite = music && /^https?:\/\/music\.youtube\.com\//i.test(other);
            if (!url || (url !== other && !sameSite && !(video && video === videoId(other)))) continue;
            if (sameSite && video && videoId(other) && video !== videoId(other)) {
                waiting = true;
                continue;
            }
            const otherName = trackName(candidate);
            if (music && name !== otherName) {
                waiting = true;
                continue;
            }
            if (!music && name && otherName && name !== otherName && !video) continue;
            if (!candidate.lengthSupported || !candidate.positionSupported || !(candidate.length > 0)) {
                waiting = true;
                continue;
            }
            if (!match || (match.playbackState !== selected.playbackState
                    && candidate.playbackState === selected.playbackState)) match = candidate;
        }
        return match || (waiting ? null : selected);
    }

    // Some players reuse their MPRIS track path. Include the title so the
    // seek guard and refresh follow the actual song, even on those players.
    readonly property string timelineKey: {
        const player = timelinePlayer;
        if (!player) return "";
        const url = sourceUrl(player);
        return JSON.stringify([player.dbusName, player.metadata?.["mpris:trackid"],
                               videoId(url) || url, trackName(player)]);
    }
    readonly property real position: {
        const player = timelinePlayer;
        if (!player?.positionSupported) return 0;
        const current = Math.max(0, Number(player.position) || 0);
        return length > 0 ? Math.min(current, length) : current;
    }
    readonly property real length: timelinePlayer?.lengthSupported
        ? Math.max(0, Number(timelinePlayer.length) || 0) : 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0
    readonly property bool canGoNext: activePlayer ? activePlayer.canGoNext : false
    readonly property bool canGoPrevious: activePlayer ? activePlayer.canGoPrevious : false
    readonly property bool canSeek: !!timelinePlayer?.canSeek && !!timelinePlayer?.positionSupported && length > 0
    readonly property bool canTogglePlaying: activePlayer ? activePlayer.canTogglePlaying : false

    onTimelineKeyChanged: {
        _lastSeekTarget = -1;
        _lastSeekPlayer = null;
        Qt.callLater(refreshPosition);
    }

    function refreshPosition() {
        if (timelinePlayer?.positionSupported) timelinePlayer.positionChanged();
    }

    Connections {
        target: root.timelinePlayer
        function onPostTrackChanged() { Qt.callLater(root.refreshPosition); }
    }

    // Updates position strictly when a media card is visible and playback is active
    Timer {
        interval: 1000
        running: (root.positionPollingActive || root.positionSubscriberCount > 0) && root.playing && root.hasPlayer
        repeat: true
        onTriggered: root.refreshPosition()
    }

    onHasPlayerChanged: console.log("QS_DEBUG [Media]", "hasPlayer=" + hasPlayer, "identity=" + identity)
    onPlayingChanged: console.log("QS_DEBUG [Media]", "playing=" + playing, "title=" + title)
    onTitleChanged: if (title !== "") console.log("QS_DEBUG [Media]", "track=" + title, "artist=" + artist)

    function togglePlaying() {
        if (!activePlayer) return;
        activePlayer.togglePlaying();
        console.log("QS_DEBUG [Media]", "togglePlaying");
    }

    function play() {
        if (!activePlayer) return;
        activePlayer.play();
    }

    function pause() {
        if (!activePlayer) return;
        activePlayer.pause();
    }

    function next() {
        if (!activePlayer || !activePlayer.canGoNext) return;
        activePlayer.next();
        console.log("QS_DEBUG [Media]", "next");
    }

    function previous() {
        if (!activePlayer || !activePlayer.canGoPrevious) return;
        activePlayer.previous();
        console.log("QS_DEBUG [Media]", "previous");
    }

    function seekRatio(ratio, force) {
        if (!activePlayer || !canSeek) return;
        const target = Math.max(0, Math.min(1, ratio)) * length;
        const now = Date.now();
        if (!force && _lastSeekPlayer === timelinePlayer && Math.abs(target - _lastSeekTarget) < 0.25 && now - _lastSeekAt < 60) return;
        _lastSeekPlayer = timelinePlayer;
        _lastSeekTarget = target;
        _lastSeekAt = now;
        timelinePlayer.position = target;
        console.log("QS_DEBUG [Media]", "seek=" + Math.round(target) + "s");
    }

    function selectPlayer(id) {
        preferredIdentity = id || "";
        console.log("QS_DEBUG [Media]", "preferredIdentity=" + preferredIdentity);
    }
}
