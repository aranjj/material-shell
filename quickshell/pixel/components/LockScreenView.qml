pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Widgets
import Quickshell.Io
import "../modules/widgets"
import "../theme"
import "../primitives"
import "../services"

Item {
    id: root
    clip: true
    property string currentUser: "user"
    property bool authenticating: false
    property bool exitRequested: false
    property bool mediaAvailable: false
    property string errorMessage: ""
    property bool revealed: false
    property bool clockRevealed: false
    property bool mediaRevealed: false
    property bool unlockRevealed: false
    property bool showPassword: false
    property bool pointerBaseline: false
    property real pointerX: 0
    property real pointerY: 0
    readonly property bool compact: width < Theme.dp(850) || height < Theme.dp(690)
    readonly property real contentWidth: Math.min(width - Theme.spaceXl * 2, Theme.dp(720))
    property var look: ConfigService.lockLook
    property bool editing: false
    property bool confirmSleep: false
    function returnToClock() {
        editing = false;
        confirmSleep = false;
        unlockRevealed = false;
        passwordField.clear();
        showPassword = false;
        forceActiveFocus();
    }
    Component.onCompleted: WeatherService.acquire()
    Component.onDestruction: WeatherService.release()
    readonly property bool centered: look.position === "Center"
    readonly property bool stacked: look.style === "Stacked"
    readonly property bool dark: Theme.wallpaperIsDark || wallpaper.status !== Image.Ready || look.dim >= 0.4
    readonly property color ink: dark ? "#faf7ff" : "#18151f"
    readonly property color tint: {
        if (look.accent === "Neutral") return ink;
        const c = look.accent === "Secondary" ? Theme.onSecondaryContainer : look.accent === "Tertiary" ? Theme.onTertiaryContainer : Theme.primary;
        return dark === Theme.isDark ? c : Qt.tint(c, Qt.rgba(ink.r, ink.g, ink.b, 0.64));
    }
    readonly property real marginX: width * 0.07
    readonly property bool showMedia: mediaAvailable && MediaService.hasPlayer && (!unlockRevealed || sideMedia)
    readonly property int unread: NotificationService.unreadCount
    readonly property string latestApp: NotificationService.history[0]?.appName || ""
    readonly property bool hasAlerts: unread > 0 && !NotificationService.dnd && ConfigService.lockLook.notifications !== "Hidden"
    readonly property real clockSize: Math.min(width * look.size, glance.width / (stacked ? 1.45 : 3.25), height * (stacked ? 0.23 : 0.29),
        Math.max(32, (height * 0.72 - (unlockRevealed ? unlockArea.height : showMedia && !sideMedia ? mediaCard.height + 18 : 0) - details.height - 26) / (stacked ? 2.1 : 1.25)))
    readonly property bool sideMedia: !centered && width > Theme.dp(1020)
    signal passwordSubmitted(string password)

    focus: true
    function revealUnlock(initialText) {
        if (exitRequested || authenticating || editing || confirmSleep || unlockRevealed) return;
        unlockRevealed = true;
        passwordField.forceActiveFocus();
        if (initialText) passwordField.text += initialText;
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape && !root.authenticating) {
            root.returnToClock();
            event.accepted = true;
            return;
        }
        if (root.unlockRevealed || root.editing || root.confirmSleep) return;
        const printable = event.text && event.text.charCodeAt(0) >= 32 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
        root.revealUnlock(printable ? event.text : "");
        event.accepted = true;
    }

    onExitRequestedChanged: if (exitRequested) {
        unlockRevealed = false;
        mediaRevealed = false;
        clockRevealed = false;
        revealed = false;
    }
    Timer { interval: 20; running: true; repeat: false; onTriggered: if (!root.exitRequested) root.revealed = true }
    Timer { interval: 80; running: root.revealed && !root.clockRevealed; repeat: false; onTriggered: root.clockRevealed = true }
    Timer { interval: 170; running: root.clockRevealed && !root.mediaRevealed; repeat: false; onTriggered: root.mediaRevealed = true }

    readonly property string depthSource: look.depth ? WallpaperService.currentWallpaper : ""
    property string foregroundUrl: ""
    onDepthSourceChanged: {
        foregroundUrl = "";
        depthDelay.restart();
    }
    Timer {
        id: depthDelay
        interval: 100
        onTriggered: {
            if (!root.depthSource) return;
            if (depthJob.running) { restart(); return; }
            depthJob.command = ["python3", Qt.resolvedUrl("../scripts/wallpaper-depth.py").toString().replace(/^file:\/\//, ""), root.depthSource];
            depthJob.running = true;
        }
    }
    Process {
        id: depthJob
        stdout: StdioCollector {
            onStreamFinished: if (depthJob.command[2] === root.depthSource) root.foregroundUrl = text.trim()
        }
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: WallpaperService.currentWallpaper ? "file://" + WallpaperService.currentWallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        visible: source !== "" && status === Image.Ready
        scale: root.revealed ? 1 : 1.055
        Behavior on scale { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 280 : 850 } }
    }
    Image {
        id: frostSource
        readonly property real ratio: 0.25
        width: Math.max(1, root.width * ratio)
        height: Math.max(1, root.height * ratio)
        source: Theme.glassIntensity > 0 && WallpaperService.currentWallpaper ? "file://" + WallpaperService.currentWallpaper : ""
        sourceSize.width: Math.ceil(width)
        sourceSize.height: Math.ceil(height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        clip: true
        layer.enabled: status === Image.Ready
    }
    MultiEffect {
        id: frost
        anchors.fill: frostSource
        visible: false
        source: frostSource
        autoPaddingEnabled: false
        blurEnabled: frostSource.status === Image.Ready && Theme.glassIntensity > 0
        blurMax: 16
        blur: Theme.glassIntensity * 0.8
        layer.enabled: blurEnabled
    }
    Rectangle {
        anchors.fill: parent
        opacity: root.revealed ? 1 : 0
        color: Qt.rgba(0, 0, 0, root.look.dim)
    }
    Rectangle {
        anchors.fill: parent
        opacity: root.revealed ? 1 : 0
        readonly property color wash: root.dark ? "black" : "white"
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(veil.wash.r, veil.wash.g, veil.wash.b, 0.26) }
            GradientStop { position: root.centered ? 0.5 : 0.58; color: Qt.rgba(veil.wash.r, veil.wash.g, veil.wash.b, root.centered ? 0.25 : 0) }
            GradientStop { position: 1; color: "transparent" }
        }
        id: veil
        Behavior on opacity { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 260 : 510 } }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: !root.showMedia || root.sideMedia
        onEntered: root.pointerBaseline = false
        onPositionChanged: mouse => {
            if (!root.pointerBaseline) {
                root.pointerX = mouse.x;
                root.pointerY = mouse.y;
                root.pointerBaseline = true;
            } else if (Math.hypot(mouse.x - root.pointerX, mouse.y - root.pointerY) > Theme.dp(12)) {
                root.revealUnlock("");
            }
        }
        onClicked: {
            if (root.editing || root.confirmSleep) root.returnToClock();
            else root.revealUnlock("");
        }
    }

    Row {
        x: root.width * 0.03
        y: root.height * 0.04
        spacing: Theme.spaceSm
        Icon { name: "account_circle"; iconColor: root.ink; size: Theme.iconMd }
        Text { anchors.verticalCenter: parent.verticalCenter; text: root.currentUser; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody; color: root.ink }
    }
    Icon { anchors.horizontalCenter: parent.horizontalCenter; y: root.height * 0.04; name: "lock"; size: Theme.iconMd; iconColor: root.ink }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: root.width * 0.03
        y: root.height * 0.04
        spacing: Theme.spaceSm
        Icon { name: NetworkService.ethernetConnected ? "lan" : NetworkService.connected ? "wifi" : "wifi_off"; iconColor: root.ink }
        Icon { visible: BluetoothService.enabled; name: "bluetooth"; iconColor: root.ink }
        Icon { visible: BatteryService.present; name: BatteryService.charging ? "battery_charging_full" : "battery_full"; iconColor: root.ink }
        Text { visible: BatteryService.present; anchors.verticalCenter: parent.verticalCenter; text: BatteryService.percentage + "%"; color: root.ink; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody }
    }

    Column {
        id: glance
        width: root.editing ? Math.max(0, root.width * 0.88 - editor.width) : root.width * (root.sideMedia ? 0.48 : 0.86)
        x: root.centered ? (parent.width - width - (root.editing ? editor.width : 0)) / 2 : root.marginX
        readonly property real below: root.showMedia && !root.sideMedia ? mediaCard.height + Theme.spaceLg : 0
        y: Math.max(root.height * 0.11, (root.height * 0.93 - height - below - (root.unlockRevealed ? unlockArea.height : 0)) / 2)
        spacing: Theme.dp(root.compact ? 4 : 10)
        opacity: root.clockRevealed ? 1 : 0
        transform: Translate {
            y: root.clockRevealed ? 0 : Theme.dp(28)
            Behavior on y { PanelMotion { opening: !root.exitRequested; duration: 560 } }
        }
        Behavior on y { PanelMotion { opening: !root.exitRequested; duration: 420 } }
        Behavior on opacity { NumberAnimation { duration: 320 } }
        Text {
            width: parent.width
            horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
            text: ClockService.fullDateText
            color: root.ink
            font.family: Theme.fontUi
            font.pixelSize: Math.max(16, Math.min(root.width * 0.0165, root.height * 0.034))
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            id: digits
            readonly property date now: ClockService.currentDate
            textFormat: Text.RichText
            text: "<font color='" + root.tint.toString() + "'>" + (now.getHours() % 12 || 12) + (root.stacked ? "</font><br>" : ":</font>") + Qt.formatTime(now, "mm")
            color: root.ink
            horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
            font.family: Theme.fontUi
            font.pixelSize: Math.round(root.clockSize)
            font.weight: root.look.style === "Light" ? Font.Light : Font.DemiBold
            font.letterSpacing: -root.clockSize * 0.045
            font.features: ({ "tnum": 1 })
            lineHeight: root.stacked ? 0.85 : 1

            // Restrict overlap to the digits. Keep all other lock controls clear.
            Item {
                anchors.fill: parent
                clip: true
                visible: root.foregroundUrl !== ""
                Image {
                    width: root.width
                    height: root.height
                    x: -glance.x - digits.x
                    y: -glance.y - digits.y
                    source: root.foregroundUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    scale: wallpaper.scale
                    opacity: status === Image.Ready && !root.unlockRevealed ? 0.72 * (1 - root.look.dim) : 0
                    Behavior on opacity { NumberAnimation { duration: 320 } }
                }
            }

        }
        Column {
            id: details
            width: parent.width
            spacing: Theme.spaceLg
            Row {
                visible: WeatherService.available
                x: root.centered ? (parent.width - width) / 2 : 0
                spacing: Theme.spaceSm
                Icon { name: WeatherService.iconName; size: Theme.iconMd; iconColor: root.tint }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, details.width - Theme.iconMd - Theme.spaceSm)
                    text: WeatherService.tempC + " · " + WeatherService.condition + (WeatherService.highTempC && WeatherService.lowTempC ? "   ↑ " + WeatherService.highTempC + "   ↓ " + WeatherService.lowTempC : "")
                    textFormat: Text.PlainText
                    color: root.ink
                    font.family: Theme.fontUi
                    font.pixelSize: root.compact ? Theme.fontBody : Theme.dp(17)
                    elide: Text.ElideRight
                }
            }
            Rectangle {
                id: alertPill
                visible: root.hasAlerts && !root.unlockRevealed
                x: root.centered ? (parent.width - width) / 2 : 0
                width: Math.min(details.width, alertRow.implicitWidth + Theme.spaceLg * 2)
                height: Theme.dp(40)
                radius: height / 2
                color: Theme.colorTransparent
                GlassSurface {
                    radius: alertPill.radius
                    sampleX: glance.x + details.x + alertPill.x
                    sampleY: glance.y + details.y + alertPill.y
                }
                Row {
                    id: alertRow
                    anchors.centerIn: parent
                    spacing: Theme.spaceSm
                    Icon { name: "notifications"; filled: true; size: Theme.iconSm; iconColor: Theme.primary }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ConfigService.lockLook.notifications === "App + count" && root.latestApp !== ""
                        width: Math.min(implicitWidth, Math.max(0, details.width - Theme.dp(195)), Theme.dp(145))
                        text: root.latestApp
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                        color: Theme.onSurface
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.unread + " unread"
                        color: Theme.onSurfaceVariant
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontLabel
                    }
                }
            }
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height * 0.04
        opacity: root.editing || root.confirmSleep || root.unlockRevealed || !root.revealed ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "keyboard_arrow_up"; iconColor: root.ink }
        Text { text: "Press any key to continue"; color: root.ink; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody }
    }

    Rectangle {
        id: mediaCard
        visible: root.showMedia && !root.editing
        width: Math.min(root.contentWidth, Theme.widgetCellWidth * 4 + Theme.widgetCellGap * 3)
        height: Theme.widgetCellHeight * 2 + Theme.widgetCellGap
        radius: Theme.dp(28)
        color: Theme.colorTransparent
        GlassSurface {
            radius: mediaCard.radius
            sampleX: mediaCard.x
            sampleY: mediaCard.y
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.dp(18)
            spacing: Theme.spaceMd
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceLg
                Rectangle {
                    id: artFrame
                    visible: mediaCard.width >= Theme.dp(320)
                    Layout.preferredWidth: Theme.dp(84)
                    Layout.preferredHeight: Theme.dp(84)
                    radius: Theme.dp(18)
                    color: Theme.primaryContainer
                    ClippingRectangle {
                        id: artMask
                        anchors.fill: parent
                        radius: artFrame.radius
                        visible: GraphicsInfo.api !== GraphicsInfo.Software
                    }
                    Image {
                        id: cover
                        parent: artMask.visible ? artMask.contentItem : artFrame
                        sourceSize: Qt.size(180, 180)
                        clip: true
                        anchors.fill: parent
                        source: mediaCard.visible ? MediaService.artUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Icon {
                        visible: cover.status !== Image.Ready
                        anchors.centerIn: parent
                        name: "music_note"
                        iconColor: Theme.onPrimaryContainer
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Theme.dp(4)
                    Text {
                        Layout.fillWidth: true
                        text: MediaService.title || MediaService.identity
                        textFormat: Text.PlainText
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.dp(18)
                        font.weight: Font.Medium
                        color: Theme.onSurface
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: MediaService.artist || MediaService.album
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        font.family: Theme.fontUi
                        font.pixelSize: Theme.fontBody
                        color: Theme.onSurfaceVariant
                        elide: Text.ElideRight
                    }
                }
                MediaControl {
                    iconName: MediaService.playing ? "pause" : "play_arrow"
                    implicitWidth: Theme.dp(44)
                    implicitHeight: implicitWidth
                    emphasized: true
                    usable: MediaService.canTogglePlaying
                    onActivated: MediaService.togglePlaying()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm
                MediaControl {
                    visible: mediaCard.width >= Theme.dp(285)
                    iconName: "skip_previous"
                    color: Theme.islandInset
                    usable: MediaService.canGoPrevious
                    onActivated: MediaService.previous()
                }
                MediaSeekBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.dp(24)
                    opacity: MediaService.length > 0 ? 1 : 0.3
                    seekEnabled: MediaService.canSeek
                    trackColor: Theme.onSurfaceVariant
                    trackOpacity: 0.35
                }
                MediaControl {
                    iconName: "skip_next"
                    color: Theme.islandInset
                    usable: MediaService.canGoNext
                    onActivated: MediaService.next()
                }
            }
        }
        x: root.sideMedia ? parent.width - root.marginX - width : (parent.width - width) / 2
        y: root.sideMedia ? (parent.height - height) / 2 : glance.y + glance.height + Theme.spaceLg
        opacity: root.mediaRevealed ? 1 : 0
        scale: root.mediaRevealed ? 1 : 0.94
        transform: Translate {
            y: root.mediaRevealed ? 0 : Theme.dp(22)
            Behavior on y { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 210 : 550 } }
        }
        Behavior on opacity { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 210 : 480 } }
        Behavior on scale { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 250 : 560 } }
    }

    Column {
        id: unlockArea
        enabled: root.unlockRevealed
        width: Math.min(root.contentWidth, Theme.dp(344))
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.height * 0.06
        spacing: Theme.spaceMd
        opacity: root.unlockRevealed ? 1 : 0
        scale: root.unlockRevealed ? 1 : 0.95
        transform: Translate {
            y: root.unlockRevealed ? 0 : Theme.dp(34)
            Behavior on y { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 200 : 620 } }
        }
        Behavior on opacity { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 200 : 480 } }
        Behavior on scale { PanelMotion { opening: !root.exitRequested; duration: root.exitRequested ? 240 : 600 } }
        Rectangle {
            visible: root.errorMessage !== ""
            width: parent.width
            height: errorText.implicitHeight + Theme.spaceSm * 2
            radius: height / 2
            color: Theme.errorContainer
            Text { id: errorText; anchors.centerIn: parent; width: parent.width - Theme.spaceLg * 2; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; text: root.errorMessage; color: Theme.onErrorContainer; font.family: Theme.fontUi; font.pixelSize: Theme.fontBody }
        }
        Rectangle {
            id: passwordBox
            width: parent.width
            height: Theme.dp(52)
            radius: height / 2
            color: Theme.colorTransparent
            GlassSurface {
                radius: passwordBox.radius
                sampleX: unlockArea.x + passwordBox.x
                sampleY: unlockArea.y + passwordBox.y
                edgeColor: passwordField.activeFocus ? Theme.primary : Theme.islandEdge
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceSm
                spacing: Theme.spaceXs
                Icon {
                    Layout.leftMargin: Theme.spaceXs
                    Layout.rightMargin: Theme.spaceSm
                    name: "lock"
                    size: Theme.iconSm
                    iconColor: Theme.onSurfaceVariant
                }
                TextInput {
                    cursorDelegate: AccentCaret {}
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    id: passwordField
                    clip: true
                    verticalAlignment: TextInput.AlignVCenter
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.dp(22)
                    enabled: !root.authenticating && !root.exitRequested
                    color: Theme.onSurface
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.fontBody
                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                    Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !passwordField.text; text: root.authenticating ? "Unlocking…" : "Enter password"; color: Theme.onSurfaceVariant; font: passwordField.font }
                    Keys.onReturnPressed: event => { event.accepted = true; root.passwordSubmitted(passwordField.text); passwordField.text = ""; }
                }
                MediaControl { iconName: root.showPassword ? "visibility_off" : "visibility"; onActivated: root.showPassword = !root.showPassword }
                MediaControl {
                    iconName: "arrow_forward"
                    emphasized: true
                    usable: !root.authenticating && !root.exitRequested
                    onActivated: { root.passwordSubmitted(passwordField.text); passwordField.text = ""; }
                }
            }
        }
    }

    Row {
        id: tuneRow
        anchors.left: parent.left
        anchors.leftMargin: parent.width * 0.03
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.04
        visible: !root.authenticating && !root.exitRequested && (!root.unlockRevealed || root.width > unlockArea.width + Theme.dp(190))
        MediaControl {
            id: tuneBtn
            iconName: "tune"
            implicitWidth: Theme.dp(54)
            implicitHeight: implicitWidth
            color: Theme.colorTransparent
            GlassSurface {
                radius: tuneBtn.radius
                sampleX: tuneRow.x + tuneBtn.x
                sampleY: tuneRow.y + tuneBtn.y
            }
            onActivated: {
                const open = !root.editing;
                root.returnToClock();
                root.editing = open;
            }
        }
    }
    MediaControl {
        id: powerBtn
        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.03
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.04
        visible: !root.editing && !root.authenticating && !root.exitRequested && (!root.unlockRevealed || root.width > unlockArea.width + Theme.dp(190))
        implicitWidth: Theme.dp(54)
        implicitHeight: implicitWidth
        color: Theme.colorTransparent
        GlassSurface {
            radius: powerBtn.radius
            sampleX: powerBtn.x
            sampleY: powerBtn.y
        }
        iconName: "power_settings_new"
        onActivated: {
            const open = !root.confirmSleep;
            root.returnToClock();
            root.confirmSleep = open;
        }
    }
    Pill {
        id: suspendPill
        visible: root.confirmSleep
        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.03
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.04 + Theme.dp(68)
        fillColor: Theme.colorTransparent
        contentColor: Theme.onSurface
        GlassSurface {
            radius: suspendPill.radius
            sampleX: suspendPill.x
            sampleY: suspendPill.y
        }
        label: "Suspend"
        icon: "bedtime"
        onClicked: { root.returnToClock(); SystemInfoService.sleepSystem(); }
    }
    Flickable {
        visible: root.editing
        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.04
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.92, Theme.dp(394))
        height: Math.min(parent.height * 0.8, editor.height)
        contentHeight: editor.height
        clip: true
        LockOptions {
            id: editor
            width: parent.width
            temporary: true
            look: root.look
            onChanged: (key, value) => root.look = Object.assign({}, root.look, { [key]: value })
            onDone: root.returnToClock()
        }
    }

    component GlassSurface: Item {
        id: gs
        property real radius: 0
        property real sampleX: 0
        property real sampleY: 0
        property color fillColor: Theme.islandFill
        property color edgeColor: Theme.islandEdge
        property int edgeWidth: Theme.borderOutline
        anchors.fill: parent
        z: -1

        ClippingRectangle {
            anchors.fill: parent
            radius: gs.radius
            color: Theme.colorTransparent
            visible: frost.blurEnabled
            ShaderEffectSource {
                anchors.fill: parent
                sourceItem: frost
                smooth: true
                sourceRect: Qt.rect(
                    Math.max(0, gs.sampleX) * frostSource.ratio,
                    Math.max(0, gs.sampleY) * frostSource.ratio,
                    gs.width * frostSource.ratio,
                    gs.height * frostSource.ratio
                )
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: gs.radius
            color: gs.fillColor
            border.width: gs.edgeWidth
            border.color: gs.edgeColor
        }
    }

    component MediaControl: Rectangle {
        id: control
        property string iconName: ""
        property bool usable: true
        property bool emphasized: false
        signal activated()
        implicitWidth: Theme.dp(38)
        implicitHeight: Theme.dp(38)
        radius: height / 2
        color: emphasized ? Theme.primary : Theme.colorTransparent
        opacity: usable ? 1 : Theme.alphaDisabled
        Icon { anchors.centerIn: parent; name: control.iconName; size: Theme.iconSm; iconColor: control.emphasized ? Theme.onPrimary : Theme.onSurface }
        MouseArea { anchors.fill: parent; enabled: control.usable; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: control.activated() }
    }
}
