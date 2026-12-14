import QtQuick
import "../../theme"
import "../../services"

Item {
    id: root

    property string style: ConfigService.seekbar.style
    property bool preview: false
    readonly property bool shown: visible && !!Window.window && Window.window.visible
    readonly property bool wantsAudio: shown && animatePlayback && style !== "rail" && ConfigService.seekbar.reactive
    property bool subscribed: false
    function updateSubscription() {
        if (subscribed === wantsAudio) return;
        subscribed = wantsAudio;
        MediaService.spectrumUsers += subscribed ? 1 : -1;
    }
    Component.onCompleted: updateSubscription()
    onWantsAudioChanged: updateSubscription()
    Component.onDestruction: if (subscribed) MediaService.spectrumUsers--

    property bool animatePlayback: true
    property bool seekEnabled: true
    property color trackColor: Theme.outlineVariant
    property real trackOpacity: Theme.alphaOutlineBorder * 1.6
    property bool dragging: false
    property real dragRatio: 0

    readonly property real inset: Math.min(Theme.spaceXs, width / 2)
    readonly property real span: Math.max(0, width - 2 * inset)
    readonly property real effectiveProgress: preview ? 0.64 : dragging ? dragRatio : Math.max(0, Math.min(1, MediaService.progress))
    readonly property real played: span * effectiveProgress
    readonly property bool moving: shown && animatePlayback && style !== "rail" && (preview || MediaService.playing) && !dragging && played > 0

    function ratioForX(x) {
        if (span <= 0) return 0;
        return Math.max(0, Math.min(1, (x - inset) / span));
    }

    function seek(x, force) {
        if (span > 0)
            MediaService.seekRatio(ratioForX(x), !!force);
    }

    Canvas {
        id: waveform
        anchors.fill: parent

        property real amplitude: root.moving ? 1 : 0
        property real phase: 0
        readonly property var bands: root.wantsAudio && MediaService.playing ? MediaService.spectrum : []
        readonly property real gain: ConfigService.seekbar.sensitivity * 2
        onBandsChanged: requestPaint()
        onGainChanged: requestPaint()
        Behavior on amplitude {
            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
        }
        NumberAnimation on phase {
            from: 0
            to: 2 * Math.PI
            duration: ConfigService.seekbar.speed === "Slow" ? 3000 : ConfigService.seekbar.speed === "Fast" ? 1100 : 1920
            loops: Animation.Infinite
            running: root.moving && (root.style !== "ticks" || !waveform.bands.length)
        }

        function energy(ratio) {
            if (!bands.length) return 0;
            const pos = Math.min(1, Math.max(0, ratio)) * (bands.length - 1);
            const i = Math.floor(pos);
            const mix = pos - i;
            return Math.min(1, gain * (bands[i] * (1 - mix) + bands[Math.min(i + 1, bands.length - 1)] * mix));
        }

        onAmplitudeChanged: requestPaint()
        onPhaseChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        Connections {
            target: root
            function onStyleChanged() { waveform.requestPaint(); }
            function onPlayedChanged() { waveform.requestPaint(); }
            function onTrackColorChanged() { waveform.requestPaint(); }
            function onTrackOpacityChanged() { waveform.requestPaint(); }
        }

        Connections {
            target: Theme
            function onPrimaryChanged() { waveform.requestPaint(); }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (root.span <= 0) return;

            const y = height / 2;
            const head = root.inset + root.played;
            const gap = Theme.dp(8);
            const length = root.played - gap;
            const rail = root.style === "rail";
            const ticks = root.style === "ticks";
            const fine = root.style === "ripple";
            const stroke = Math.min(height, Theme.mediaProgressHeight);
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.lineWidth = stroke;
            if (root.span - root.played > gap) {
                const track = root.trackColor;
                ctx.strokeStyle = Qt.rgba(track.r, track.g, track.b, root.trackOpacity).toString();
                ctx.beginPath();
                ctx.moveTo(head + gap, y);
                ctx.lineTo(root.inset + root.span, y);
                ctx.stroke();
            }
            if (length <= 0) return;
            ctx.strokeStyle = Theme.primary.toString();
            ctx.lineWidth = rail ? Math.min(height, stroke * 2) : fine ? stroke * 0.8 : stroke;
            ctx.beginPath();
            if (ticks && amplitude > 0.01) {
                // Fixed centers prevent the ticks sliding as the song advances.
                const step = Math.max(2, Theme.dp(6));
                ctx.lineWidth = stroke * 0.85;
                const room = Math.max(0, Math.min(Theme.dp(5), y - ctx.lineWidth / 2 - 1));
                for (let i = 0; i * step <= length; i++) {
                    const x = i * step;
                    const level = bands.length ? energy(x / length) : 0.42 + 0.35 * Math.cos(i * 0.73 - phase);
                    const h = Math.max(0.05, room * (0.18 + 0.82 * level) * amplitude);
                    ctx.moveTo(root.inset + x, y - h);
                    ctx.lineTo(root.inset + x, y + h);
                }
                ctx.stroke();
                ctx.beginPath();
                ctx.globalAlpha = 1 - amplitude;
            }
            ctx.moveTo(root.inset, y);
            if (!rail && !ticks && amplitude > 0) {
                const period = Math.max(4, Theme.dp(fine ? 17 : 28));
                const room = Math.max(0, Math.min(Theme.mediaWaveAmplitude * (fine ? 0.55 : 1.15), y - stroke / 2 - 1));
                for (let x = 1; x < length; x++) {
                    const taper = Math.min(1, x / (period / 3), (length - x) / (period / 3));
                    const level = bands.length ? 0.35 + 0.65 * energy(x / length) : 1;
                    const offset = Math.sin(x * 2 * Math.PI / period - phase) * room * level * amplitude * taper;
                    ctx.lineTo(root.inset + x, y + offset);
                }
            }
            ctx.lineTo(root.inset + length, y);
            ctx.stroke();
            ctx.globalAlpha = 1;
        }
    }

    Rectangle {
        x: root.inset + root.played - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.mediaThumbWidth + (root.dragging ? Theme.dp(2) : 0)
        height: Math.min(parent.height, Theme.mediaThumbHeight + (seekMouse.containsMouse ? Theme.dp(4) : 0))
        Behavior on height { NumberAnimation { duration: Theme.durationState } }
        Behavior on width { NumberAnimation { duration: Theme.durationState } }
        radius: width / 2
        color: Theme.primary
        visible: root.span > 0
    }

    Timer {
        id: dragSeekTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (root.dragging) MediaService.seekRatio(root.dragRatio, true);
        }
    }

    Timer {
        id: settleTimer
        interval: 180
        repeat: false
        onTriggered: root.dragging = false
    }

    MouseArea {
        id: seekMouse
        anchors.fill: parent
        enabled: !root.preview && root.seekEnabled && MediaService.canSeek
        hoverEnabled: true
        preventStealing: true
        cursorShape: enabled ? (pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor) : Qt.ArrowCursor
        onPressed: mouse => {
            settleTimer.stop();
            root.dragging = true;
            root.dragRatio = root.ratioForX(mouse.x);
            MediaService.seekRatio(root.dragRatio, true);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            root.dragRatio = root.ratioForX(mouse.x);
            if (!dragSeekTimer.running) dragSeekTimer.start();
        }
        onReleased: mouse => {
            dragSeekTimer.stop();
            root.dragRatio = root.ratioForX(mouse.x);
            MediaService.seekRatio(root.dragRatio, true);
            settleTimer.restart();
        }
        onCanceled: {
            dragSeekTimer.stop();
            settleTimer.stop();
            root.dragging = false;
        }
    }
}
