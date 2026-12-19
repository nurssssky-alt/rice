import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false
    // In Quickshell 0.3.2 the success popup owns a second QML engine.
    // IPC is unavailable for as long as that popup lives.
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onScreensChanged() { restoreWallpaper.restart() }
    }
    Timer {
        id: restoreWallpaper
        interval: 380
        onTriggered: {
            const names = Quickshell.screens.map(s => s.name).filter(Boolean)
            if (names.length) Quickshell.execDetached([Theme.command, "sync-outputs", ...names])
        }
    }
    // Register the exact timeout when the user changes it. Enabling a
    // previously disabled monitor can leave the old Wayland timer running.
    Instantiator {
        readonly property int delay: Theme.palette.autoLock ?? 0
        model: delay > 0 ? [delay] : []
        delegate: IdleMonitor {
            required property int modelData
            timeout: modelData
            respectInhibitors: true
            onIsIdleChanged: if (isIdle) Hub.launch([Theme.command, "lock"])
        }
    }
    IpcHandler {
        target: "shell"
        function toggle(name: string, output: string): void { Hub.toggle(name, output) }
        function close(): void { Hub.close() }
        function reload(): void { Qt.callLater(() => Quickshell.reload(false)) }
        function status(): string { return Hub.page + "@" + Hub.monitor.name }
    }

    PanelWindow {
        id: sheet
        readonly property bool shown: Hub.page !== ""
        screen: Hub.monitor
        anchors { left: true; right: true; top: true; bottom: true }
        color: "transparent"
        exclusiveZone: 0
        exclusionMode: ExclusionMode.Normal
        WlrLayershell.namespace: "nicerice-sheet"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        visible: shown || rightMenu.opacity > 0 || track.opacity > 0 || spotlight.opacity > 0 || gallery.opacity > 0
        mask: shown ? null : passThrough
        Region { id: passThrough }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: Hub.close()
        }
        Flyout {
            id: rightMenu
            preferredWidth: Theme.menuWidth
            views: ({ controls: "ControlsPage", calendar: "CalendarPage", network: "NetworkPage",
                       bluetooth: "BluetoothPage", sound: "SoundPage" })
        }
        Flyout {
            id: track
            preferredWidth: Theme.menuWidth + 24
            underTrack: true
            views: ({ music: "Player" })
        }
        Flyout {
            id: spotlight
            preferredWidth: 612
            centered: true
            views: ({ search: "Search" })
        }
        Flyout {
            id: gallery
            preferredWidth: 576
            centered: true
            views: ({ wallpapers: "Wallpapers" })
        }
    }

    PanelWindow {
        id: toast
        readonly property bool shown: !!Hub.banner
        property var saved: null
        screen: Hub.activeScreen
        visible: shown || popup.opacity > 0
        mask: shown ? null : clearToast
        Region { id: clearToast }
        onVisibleChanged: if (!visible) saved = null
        Connections {
            target: Hub
            function onBannerChanged() {
                const n = Hub.banner
                if (n) toast.saved = { appName: n.appName, summary: n.summary, body: n.body,
                    actions: n.actions.map(a => ({ identifier: a.identifier, text: a.text })) }
            }
        }
        color: "transparent"
        anchors { top: true; right: true }
        margins { right: Theme.edge }
        WlrLayershell.namespace: "nicerice-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        implicitWidth: Math.min(Theme.menuWidth, screen.width - 2 * Theme.edge)
        implicitHeight: notice.implicitHeight + 8 + Theme.edge
        MenuSurface {
            id: popup
            shown: toast.shown
            pivot: 1
            y: Theme.edge
            width: parent.width
            height: parent.height - Theme.edge
            Notice {
                id: notice
                x: 4
                y: 4
                width: parent.width - 8
                message: Hub.banner || toast.saved
                popup: true
            }
        }
    }
}
