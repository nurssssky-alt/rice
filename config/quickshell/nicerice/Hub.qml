pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire

Singleton {
    id: hub
    property string page: ""
    property string output: ""
    property bool quiet: false
    property var banner: null
    readonly property var pages: ["controls", "search", "calendar", "network", "bluetooth", "wallpapers", "music", "sound"]
    readonly property var monitor: Quickshell.screens.find(s => s.name === output) ?? Quickshell.screens[0]
    readonly property var activeScreen: ToplevelManager.activeToplevel?.screens[0] ?? monitor
    // Waybar starts the playerctld proxy even when there is no actual player.
    readonly property var players: Mpris.players.values.filter(p => p.dbusName !== "org.mpris.MediaPlayer2.playerctld")
    readonly property var player: players.find(p => p.isPlaying) ?? players.find(p => p.trackTitle) ?? players[0] ?? null
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var notices: messages.trackedNotifications.values.slice().reverse()
    readonly property bool wallpaperBusy: apply.running
    property string wallpaperPending: ""
    property string wallpaperError: ""

    function close() { page = "" }
    function toggle(name, screenName) {
        if (!pages.includes(name)) return
        if (page === name && output === screenName) {
            close()
            return
        }
        output = screenName
        banner = null
        page = name
    }
    function launch(args, directory = "") {
        // execDetached leaves the child in the shell's systemd cgroup.
        // A scope inherits the Wayland session but has its own lifetime.
        const command = Quickshell.env("INVOCATION_ID")
            ? ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--expand-environment=no", "--", ...args]
            : args
        close()
        Quickshell.execDetached({ command: command, workingDirectory: directory })
    }
    function launchEntry(entry) {
        const args = entry.runInTerminal ? ["kitty", "-e", ...entry.command] : [...entry.command]
        launch(args, entry.workingDirectory)
    }
    function setWallpaper(path, x, y) {
        if (apply.running) return
        wallpaperError = ""
        wallpaperPending = path
        apply.exec([Theme.command, "wallpaper", path, String(x), String(y)])
    }
    function wallpaperReady() {
        if (page === "wallpapers" && wallpaperPending) close()
        wallpaperPending = ""
    }
    function activate(n) {
        const action = n?.actions.find(a => a.identifier === "default")
        if (action) {
            close()
            action.invoke()
        } else {
            page = "calendar"
        }
        banner = null
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(v => !!v)
    }
    Process {
        id: apply
        stdout: SplitParser {
            onRead: line => { if (line === "applied") hub.wallpaperReady() }
        }
        onExited: code => {
            if (code === 0) {
                hub.wallpaperReady()
            } else {
                hub.wallpaperPending = ""
                hub.wallpaperError = "Не удалось применить обои. Проверь файл и повтори."
            }
        }
    }

    NotificationServer {
        id: messages
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true
            if (hub.notices.length > 50) hub.notices[hub.notices.length - 1].expire()
            if (!hub.quiet && !hub.page) {
                hub.banner = n
                lifetime.interval = n.expireTimeout > 0 ? Math.max(1000, n.expireTimeout) : 5000
                lifetime.restart()
            } else if (n.transient) {
                n.expire()
            }
        }
    }
    Timer {
        id: lifetime
        onTriggered: {
            if (hub.banner?.transient) hub.banner.expire()
            hub.banner = null
        }
    }
    onQuietChanged: if (quiet) banner = null
    onPageChanged: {
        if (page) banner = null
        if (page !== "wallpapers") wallpaperPending = ""
    }
}
