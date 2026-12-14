import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../primitives"
import "../services"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "assistant"
    property bool panelShown: false
    property bool animOpen: false

    IpcHandler {
        target: "assistant"
        function toggle(): void { ShellState.toggleAssistant(); }
        function open(): void { ShellState.openAssistant(); }
        function connections(): void { ShellState.openAssistant(); AssistantService.settingsOpen = true; }
        function close(): void {
            if (root.isOpen) ShellState.closePanel();
        }
        function ask(prompt: string): void {
            ShellState.openAssistant();
            if (prompt && prompt.trim() !== "") {
                AssistantService.sendPrompt(prompt);
            }
        }
    }

    function submitPrompt() {
        const txt = promptInput.text.trim();
        if (!txt) return;
        promptInput.text = "";
        AssistantService.sendPrompt(txt);
    }

    Timer {
        id: hideTimer
        interval: Theme.durationPanel
        repeat: false
        onTriggered: {
            if (!root.isOpen) root.panelShown = false;
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            hideTimer.stop();
            panelShown = true;
            animOpen = true;
            Qt.callLater(() => promptInput.forceActiveFocus());
        } else {
            animOpen = false;
            hideTimer.restart();
        }
    }

    screen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        const targetName = ShellState.targetScreenName || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        if (targetName) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === targetName) return screens[i];
            }
        }
        return screens[0];
    }

    visible: panelShown && Quickshell.screens.length > 0
    color: Theme.colorTransparent
    WlrLayershell.namespace: "pixel-assistant"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Outside-click dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closePanel()
    }

    // Outer scale container (1 NumberAnimation: scale)
    Item {
        id: scaleBox
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.topMargin: Theme.qsTopMargin
        anchors.bottomMargin: Theme.assistantBottomMargin
        anchors.rightMargin: Theme.barOuterMargin
        width: Math.min(Theme.assistantPanelWidth, Math.max(Theme.launcherPillMinWidth, parent.width - Theme.barOuterMargin * 2))
        transformOrigin: Item.BottomRight
        scale: root.animOpen ? 1.0 : Theme.panelEnterScale

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durationPanel
                easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
            }
        }

        // Inner panel card (1 NumberAnimation: opacity)
        Rectangle {
            id: panelCard
            anchors.fill: parent
            radius: Theme.radiusWindow
            color: Theme.glassSurfaceContainer
            border.width: Theme.borderOutline
            border.color: Theme.glassBorder
            opacity: root.animOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durationPanel
                    easing.type: root.animOpen ? Theme.easingEnter : Theme.easingExit
                }
            }

            // Absorb clicks inside panel
            MouseArea {
                anchors.fill: parent
            }

            FocusScope {
                id: contentScope
                anchors.fill: parent
                focus: root.isOpen

                Keys.onEscapePressed: event => {
                    event.accepted = true;
                    ShellState.closePanel();
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.spaceLg
                    spacing: Theme.spaceMd

                    // ── Header ────────────────────────────────────────────────
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceMd

                        Rectangle {
                            width: Theme.assistantBadgeSize
                            height: Theme.assistantBadgeSize
                            radius: height / 2
                            color: Theme.primaryContainer

                            Icon {
                                anchors.centerIn: parent
                                name: "auto_awesome"
                                filled: true
                                size: Theme.iconMd
                                iconColor: Theme.onPrimaryContainer
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: "Assistant"
                                color: Theme.onSurface
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontTitle
                                font.weight: Theme.weightMedium
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: AssistantService.modeLabel
                                color: Theme.onSurfaceVariant
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fontCaption
                                font.weight: Theme.weightRegular
                                elide: Text.ElideRight
                            }
                        }

                        // Clear conversation button
                        Rectangle {
                            id: clearBtn
                            visible: AssistantService.messages.length > 0
                            width: Theme.smallBtnSize
                            height: Theme.smallBtnSize
                            radius: height / 2
                            color: Theme.surfaceContainerHighest
                            activeFocusOnTab: visible

                            Keys.onReturnPressed: event => { event.accepted = true; AssistantService.clearConversation(); }
                            Keys.onSpacePressed: event => { event.accepted = true; AssistantService.clearConversation(); }

                            StateLayer {
                                radius: clearBtn.radius
                                hovered: clearMouse.containsMouse
                                pressed: clearMouse.pressed
                                focused: clearBtn.activeFocus
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "delete_sweep"
                                size: Theme.iconMd
                                iconColor: Theme.onSurfaceVariant
                            }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AssistantService.clearConversation()
                            }
                        }

                        // Close button
                        Rectangle {
                            id: closeBtn
                            width: Theme.smallBtnSize
                            height: Theme.smallBtnSize
                            radius: height / 2
                            color: Theme.surfaceContainerHighest
                            activeFocusOnTab: true

                            Keys.onReturnPressed: event => { event.accepted = true; ShellState.closePanel(); }
                            Keys.onSpacePressed: event => { event.accepted = true; ShellState.closePanel(); }

                            StateLayer {
                                radius: closeBtn.radius
                                hovered: closeMouse.containsMouse
                                pressed: closeMouse.pressed
                                focused: closeBtn.activeFocus
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Theme.iconMd
                                iconColor: Theme.onSurfaceVariant
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellState.closePanel()
                            }
                        }
                    }

                    // ── Agent selector & status strip ─────────────────────────
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        Chip {
                            icon: "smart_toy"
                            label: AssistantService.activeAgent
                            selected: true
                            onClicked: AssistantService.cycleAgent()
                        }

                        Text {
                            Layout.fillWidth: true
                            text: AssistantService.connectionStatus
                            color: AssistantService.backendConnected ? Theme.primary : Theme.onSurfaceVariant
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    AgentConnectionSettings {
                        visible: AssistantService.settingsOpen
                        Layout.fillWidth: true
                    }

                    // ── Conversation or Welcome Body ──────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Welcome / Quick Prompt Cards
                        ColumnLayout {
                            anchors.fill: parent
                            visible: AssistantService.messages.length === 0
                            spacing: Theme.spaceLg

                            Item { Layout.fillHeight: true }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Text {
                                    Layout.fillWidth: true
                                    text: "Hi, how can I help?"
                                    color: Theme.onSurface
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontDisplay
                                    font.weight: Theme.weightRegular
                                    wrapMode: Text.WordWrap
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Ask a question or control your desktop. Choose a connection above, and attach window or clipboard context when useful."
                                    color: Theme.onSurfaceVariant
                                    font.family: Theme.fontUi
                                    font.pixelSize: Theme.fontBody
                                    font.weight: Theme.weightRegular
                                    wrapMode: Text.WordWrap
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: Theme.spaceSm
                                rowSpacing: Theme.spaceSm

                                Repeater {
                                    model: AssistantService.quickPrompts
                                    delegate: Rectangle {
                                        id: quickCard
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: Theme.tileHeight
                                        radius: Theme.radiusCard
                                        color: Theme.surfaceContainerHigh
                                        activeFocusOnTab: true

                                        Keys.onReturnPressed: event => { event.accepted = true; AssistantService.sendPrompt(quickCard.modelData.prompt); }
                                        Keys.onSpacePressed: event => { event.accepted = true; AssistantService.sendPrompt(quickCard.modelData.prompt); }

                                        StateLayer {
                                            radius: quickCard.radius
                                            hovered: quickMouse.containsMouse
                                            pressed: quickMouse.pressed
                                            focused: quickCard.activeFocus
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: Theme.spaceMd
                                            spacing: Theme.spaceSm

                                            Icon {
                                                name: quickCard.modelData.icon
                                                size: Theme.iconMd
                                                iconColor: Theme.primary
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: quickCard.modelData.label
                                                color: Theme.onSurface
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontLabel
                                                font.weight: Theme.weightMedium
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: quickMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: AssistantService.sendPrompt(quickCard.modelData.prompt)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }

                        // Scrolling Message Stream
                        ListView {
                            id: msgList
                            anchors.fill: parent
                            visible: AssistantService.messages.length > 0
                            clip: true
                            spacing: Theme.spaceMd
                            boundsBehavior: Flickable.StopAtBounds
                            model: AssistantService.messages

                            onCountChanged: Qt.callLater(() => msgList.positionViewAtEnd())
                            onContentHeightChanged: if (AssistantService.isThinking) Qt.callLater(() => msgList.positionViewAtEnd())

                            footer: Item {
                                width: msgList.width
                                height: AssistantService.isThinking ? (thinkingCard.height + Theme.spaceMd) : 0
                                visible: AssistantService.isThinking

                                Rectangle {
                                    id: thinkingCard
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    width: Math.min(Theme.assistantMessageMaxWidth, parent.width)
                                    height: thinkingRow.implicitHeight + Theme.spaceMd * 2
                                    radius: Theme.radiusCard
                                    color: Theme.surfaceContainerHigh

                                    RowLayout {
                                        id: thinkingRow
                                        anchors.fill: parent
                                        anchors.margins: Theme.spaceMd
                                        spacing: Theme.spaceSm

                                        Icon {
                                            name: "auto_awesome"
                                            filled: true
                                            size: Theme.iconMd
                                            iconColor: Theme.primary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: AssistantService.progressText
                                            color: Theme.onSurfaceVariant
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontBody
                                            font.weight: Theme.weightRegular
                                            elide: Text.ElideRight
                                        }

                                        Chip {
                                            icon: "stop"
                                            label: "Stop"
                                            onClicked: AssistantService.stopGeneration()
                                        }
                                    }
                                }
                            }

                            delegate: Item {
                                id: msgWrap
                                required property var modelData
                                readonly property bool isUser: modelData.role === "user"
                                readonly property var chips: modelData.toolChips || []
                                readonly property var actions: modelData.actions || []

                                width: msgList.width
                                height: bubble.height

                                Rectangle {
                                    id: bubble
                                    anchors.right: msgWrap.isUser ? parent.right : undefined
                                    anchors.left: msgWrap.isUser ? undefined : parent.left
                                    width: msgWrap.isUser
                                           ? Math.min(Theme.assistantMessageMaxWidth, Math.max(Theme.launcherPillMinWidth / 2, bubbleCol.implicitWidth + Theme.spaceMd * 2))
                                           : Math.min(Theme.assistantMessageMaxWidth, parent.width)
                                    height: bubbleCol.implicitHeight + Theme.spaceMd * 2
                                    radius: Theme.radiusCard
                                    color: msgWrap.isUser ? Theme.primaryContainer : Theme.surfaceContainerHigh

                                    ColumnLayout {
                                        id: bubbleCol
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.margins: Theme.spaceMd
                                        spacing: Theme.spaceSm

                                        // Assistant badge header
                                        RowLayout {
                                            visible: !msgWrap.isUser
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceXs

                                            Icon {
                                                name: "auto_awesome"
                                                filled: true
                                                size: Theme.iconSm
                                                iconColor: Theme.primary
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: msgWrap.modelData.agent || AssistantService.activeAgent
                                                color: Theme.primary
                                                font.family: Theme.fontUi
                                                font.pixelSize: Theme.fontCaption
                                                font.weight: Theme.weightMedium
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Message text
                                        Text {
                                            Layout.fillWidth: true
                                            text: msgWrap.modelData.text || ""
                                            textFormat: Text.PlainText
                                            color: msgWrap.isUser ? Theme.onPrimaryContainer : Theme.onSurface
                                            font.family: Theme.fontUi
                                            font.pixelSize: Theme.fontBody
                                            font.weight: Theme.weightRegular
                                            wrapMode: Text.WordWrap
                                        }

                                        // Tool / Context tags
                                        Flow {
                                            visible: msgWrap.chips.length > 0
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceXs

                                            Repeater {
                                                model: msgWrap.chips
                                                delegate: Rectangle {
                                                    required property string modelData
                                                    implicitWidth: Math.min(bubbleCol.width, chipTxt.implicitWidth + Theme.spaceSm * 2)
                                                    implicitHeight: Theme.toastBadgeHeight
                                                    radius: Theme.radiusChip
                                                    color: msgWrap.isUser ? Theme.surfaceContainerHighest : Theme.secondaryContainer

                                                    Text {
                                                        id: chipTxt
                                                        anchors.centerIn: parent
                                                        width: Math.min(implicitWidth, parent.width - Theme.spaceSm * 2)
                                                        text: modelData
                                                        color: msgWrap.isUser ? Theme.onSurfaceVariant : Theme.onSecondaryContainer
                                                        font.family: Theme.fontUi
                                                        font.pixelSize: Theme.fontCaption
                                                        font.weight: Theme.weightMedium
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }

                                        // Actionable OS buttons attached by agent response
                                        Flow {
                                            visible: !msgWrap.isUser && msgWrap.actions.length > 0
                                            Layout.fillWidth: true
                                            spacing: Theme.spaceSm

                                            Repeater {
                                                model: msgWrap.actions
                                                delegate: Chip {
                                                    required property var modelData
                                                    icon: modelData.icon || "bolt"
                                                    label: modelData.label || "Run"
                                                    onClicked: AssistantService.runAction(modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── Bottom Composer Card ──────────────────────────────────
                    Rectangle {
                        id: composerCard
                        Layout.fillWidth: true
                        implicitHeight: composerCol.implicitHeight + Theme.spaceMd * 2
                        radius: Theme.radiusCard
                        color: Theme.surfaceContainerHighest

                        ColumnLayout {
                            id: composerCol
                            anchors.fill: parent
                            anchors.margins: Theme.spaceMd
                            spacing: Theme.spaceSm

                            // Context attachment toggles
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Chip {
                                    icon: "window"
                                    label: AssistantService.shortWindowLabel
                                    selected: AssistantService.attachWindowContext
                                    onClicked: AssistantService.toggleWindowContext()
                                }

                                Chip {
                                    icon: "content_paste"
                                    label: "Clipboard"
                                    selected: AssistantService.attachClipboard
                                    onClicked: AssistantService.toggleClipboardContext()
                                }

                                Item { Layout.fillWidth: true }
                            }

                            // Input + Send / Stop button
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                Flickable {
                                    id: inputFlick
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.max(Theme.assistantComposerMinHeight - Theme.spaceMd, Math.min(Theme.assistantComposerMaxHeight, promptInput.contentHeight + Theme.spaceXs * 2))
                                    contentWidth: width
                                    contentHeight: promptInput.contentHeight + Theme.spaceXs * 2
                                    clip: true

                                    TextEdit {
                                        id: promptInput
                                        width: inputFlick.width
                                        y: Theme.spaceXs
                                        color: Theme.onSurface
                                        selectionColor: Theme.primaryContainer
                                        selectedTextColor: Theme.onPrimaryContainer
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightRegular
                                        wrapMode: TextEdit.Wrap
                                        activeFocusOnTab: true

                                        Keys.onReturnPressed: event => {
                                            if (event.modifiers & Qt.ShiftModifier) {
                                                event.accepted = false;
                                            } else {
                                                event.accepted = true;
                                                root.submitPrompt();
                                            }
                                        }
                                    }

                                    Text {
                                        visible: promptInput.text.length === 0
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        y: Theme.spaceXs
                                        text: "Ask " + AssistantService.activeAgent + "..."
                                        color: Theme.onSurfaceVariant
                                        font.family: Theme.fontUi
                                        font.pixelSize: Theme.fontBody
                                        font.weight: Theme.weightRegular
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    id: sendBtn
                                    readonly property bool canSend: promptInput.text.trim().length > 0
                                    readonly property bool activeBtn: AssistantService.isThinking || canSend

                                    Layout.alignment: Qt.AlignBottom
                                    width: Theme.assistantSendSize
                                    height: Theme.assistantSendSize
                                    radius: height / 2
                                    color: activeBtn ? Theme.primary : Theme.secondaryContainer
                                    opacity: activeBtn ? 1.0 : Theme.alphaDisabled
                                    activeFocusOnTab: activeBtn

                                    Keys.onReturnPressed: event => {
                                        event.accepted = true;
                                        if (AssistantService.isThinking) AssistantService.stopGeneration();
                                        else root.submitPrompt();
                                    }
                                    Keys.onSpacePressed: event => {
                                        event.accepted = true;
                                        if (AssistantService.isThinking) AssistantService.stopGeneration();
                                        else root.submitPrompt();
                                    }

                                    StateLayer {
                                        radius: sendBtn.radius
                                        hovered: sendMouse.containsMouse
                                        pressed: sendMouse.pressed
                                        focused: sendBtn.activeFocus
                                        enabled: sendBtn.activeBtn
                                        layerColor: sendBtn.activeBtn ? Theme.onPrimary : Theme.onSecondaryContainer
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: AssistantService.isThinking ? "stop" : "arrow_upward"
                                        size: Theme.iconMd
                                        iconColor: sendBtn.activeBtn ? Theme.onPrimary : Theme.onSecondaryContainer
                                    }

                                    MouseArea {
                                        id: sendMouse
                                        anchors.fill: parent
                                        enabled: sendBtn.activeBtn
                                        hoverEnabled: sendBtn.activeBtn
                                        cursorShape: sendBtn.activeBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (AssistantService.isThinking) AssistantService.stopGeneration();
                                            else root.submitPrompt();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
