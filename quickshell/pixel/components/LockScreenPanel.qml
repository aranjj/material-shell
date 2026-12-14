pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../theme"
import "../services"

Scope {
    id: root
    readonly property string currentUser: Quickshell.env("USER") || "user"
    property bool authenticating: false
    property bool unlockTransition: false
    property bool mediaShownDuringLock: false
    property bool mediaLease: false
    property string errorMessage: ""
    property string pendingPassword: ""

    function syncMediaLease() {
        const needed = sessionLock.locked && mediaShownDuringLock;
        if (needed && !mediaLease) { MediaService.acquirePosition(); mediaLease = true; }
        else if (!needed && mediaLease) { MediaService.releasePosition(); mediaLease = false; }
    }

    function lockSession() {
        if (sessionLock.locked) return;
        ShellState.closePanel();
        errorMessage = "";
        pendingPassword = "";
        authenticating = false;
        unlockTransition = false;
        mediaShownDuringLock = MediaService.playing;
        sessionLock.locked = true;
        syncMediaLease();
        if (!pam.active) pam.start();
        console.log("QS_DEBUG [Lock]", "locked=true");
    }

    function submitPassword(password) {
        if (!password || authenticating || unlockTransition) return;
        authenticating = true;
        errorMessage = "";
        if (pam.responseRequired) pam.respond(password);
        else {
            pendingPassword = password;
            if (!pam.active) pam.start();
        }
    }

    onMediaShownDuringLockChanged: syncMediaLease()
    Component.onDestruction: if (mediaLease) MediaService.releasePosition()

    Connections {
        target: SystemInfoService
        function onLockRequested() { root.lockSession(); }
    }
    Connections {
        target: MediaService
        function onPlayingChanged() {
            if (sessionLock.locked && MediaService.playing) root.mediaShownDuringLock = true;
        }
    }

    Timer {
        id: unlockFinish
        interval: 350
        repeat: false
        onTriggered: {
            sessionLock.locked = false;
            root.mediaShownDuringLock = false;
            root.syncMediaLease();
            root.unlockTransition = false;
            console.log("QS_DEBUG [Lock]", "unlocked=true");
        }
    }

    PamContext {
        id: pam
        user: root.currentUser
        config: "system-auth"
        onResponseRequiredChanged: {
            if (pam.responseRequired && root.pendingPassword) {
                const password = root.pendingPassword;
                root.pendingPassword = "";
                pam.respond(password);
            }
        }
        onCompleted: result => {
            root.authenticating = false;
            if (result === PamResult.Success || result === 0) {
                root.errorMessage = "";
                root.unlockTransition = true;
                unlockFinish.start();
            } else {
                root.errorMessage = "Incorrect password. Try again.";
                pam.start();
            }
        }
        onError: err => {
            root.authenticating = false;
            root.errorMessage = "Authentication error.";
            pam.start();
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: false
        onLockedChanged: root.syncMediaLease()
        surface: Component {
            WlSessionLockSurface {
                color: Theme.surface
                LockScreenView {
                    anchors.fill: parent
                    currentUser: root.currentUser
                    authenticating: root.authenticating
                    errorMessage: root.errorMessage
                    exitRequested: root.unlockTransition
                    mediaAvailable: root.mediaShownDuringLock
                    onPasswordSubmitted: password => root.submitPassword(password)
                }
            }
        }
    }
}
