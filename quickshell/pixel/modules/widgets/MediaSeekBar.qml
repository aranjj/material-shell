import QtQuick
import "../../theme"
import "../../services"

Item {
    id: root

    property bool animatePlayback: true
    property bool seekEnabled: true
    property color trackColor: Theme.outlineVariant
    property real trackOpacity: Theme.alphaOutlineBorder * 1.6
    property bool dragging: false
    property real dragRatio: 0

    readonly property real inset: Math.min(Theme.spaceXs, width / 2)
    readonly property real span: Math.max(0, width - 2 * inset)
    readonly property real effectiveProgress: dragging ? dragRatio : Math.max(0, Math.min(1, MediaService.progress))
    readonly property real played: span * effectiveProgress
    readonly property bool moving: visible && animatePlayback && MediaService.playing && !dragging && played > 0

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

        property real amplitude: root.moving ? Theme.mediaWaveAmplitude : 0
        property real phase: 0

        Behavior on amplitude {
            NumberAnimation { duration: Theme.durationState; easing.type: Theme.easingEnter }
        }

        Timer {
            interval: 32
            repeat: true
            running: root.moving
            onTriggered: waveform.phase = (waveform.phase + 0.144) % (Math.PI * 2)
        }

        onAmplitudeChanged: requestPaint()
        onPhaseChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        Connections {
            target: root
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

            const centerY = height / 2;
            const endX = root.inset + root.played;
            ctx.lineWidth = Theme.mediaProgressHeight;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            if (root.played < root.span) {
                const track = root.trackColor;
                ctx.strokeStyle = Qt.rgba(track.r, track.g, track.b, root.trackOpacity).toString();
                ctx.beginPath();
                ctx.moveTo(endX, centerY);
                ctx.lineTo(root.inset + root.span, centerY);
                ctx.stroke();
            }

            if (root.played <= 0) return;
            ctx.strokeStyle = Theme.primary.toString();
            ctx.beginPath();
            ctx.moveTo(root.inset, centerY);

            if (amplitude > 0) {
                const wavelength = Math.max(8, Theme.mediaWaveLength);
                const taperLength = wavelength / 3;
                // Bring both ends to the centerline so the wave meets the thumb cleanly.
                for (let x = 1; x < root.played; x += 1) {
                    const taper = Math.min(1, x / taperLength, (root.played - x) / taperLength);
                    const y = Math.sin(x / wavelength * Math.PI * 2 - phase) * amplitude * taper;
                    ctx.lineTo(root.inset + x, centerY + y);
                }
            }

            ctx.lineTo(endX, centerY);
            ctx.stroke();
        }
    }

    Rectangle {
        x: root.inset + root.played - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.mediaThumbWidth
        height: Theme.mediaThumbHeight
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
        enabled: root.seekEnabled && MediaService.canSeek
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
