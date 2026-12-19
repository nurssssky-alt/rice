pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme
    readonly property string home: Quickshell.env("HOME")
    readonly property string command: home + "/.local/bin/nicerice"
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"
    readonly property string iconFont: symbols.name
    property var icons: ({})
    readonly property var glyphs: icons.glyphs ?? ({})
    readonly property var fonts: Qt.fontFamilies()
    readonly property string family: palette.font && (fonts.includes(palette.font) || palette.font === "Sans Serif")
                                     ? palette.font : fonts.includes("Onest") ? "Onest"
                                     : fonts.includes("Adwaita Sans") ? "Adwaita Sans" : "Sans Serif"
    readonly property string rounded: !palette.font && fonts.includes("SF Pro Rounded") ? "SF Pro Rounded" : family
    readonly property int menuWidth: 320
    readonly property int padding: 12
    readonly property int edge: 8
    readonly property int rowHeight: 36
    readonly property int detailHeight: 44
    property var palette: ({})
    readonly property var colors: palette.colors ?? ({})
    readonly property color ink: colors.on_surface ?? "#e1e2e8"
    readonly property color muted: colors.on_surface_variant ?? "#c3c6cf"
    readonly property color accent: colors.primary ?? "#a0cafd"
    readonly property color onAccent: colors.on_primary ?? "#003258"
    readonly property color surface: colors.surface_container_low ?? "#191c20"
    readonly property color panel: Qt.alpha(surface, 0.81)
    readonly property color fill: Qt.alpha(ink, 0.075)
    readonly property color hover: Qt.alpha(ink, 0.13)
    readonly property color line: Qt.alpha(ink, 0.135)
    readonly property color rose: colors.error ?? "#ffb4ab"
    readonly property bool reduce: palette.reduceMotion === true || Quickshell.env("NICERICE_REDUCE_MOTION") === "1"
    readonly property real pace: 100 / Math.max(50, Math.min(180, palette.speed ?? 100))
    readonly property int tap: reduce ? 85 : Math.round(110 * pace)
    readonly property int fade: reduce ? 120 : Math.round(160 * pace)
    readonly property int enter: reduce ? 120 : Math.round(240 * pace)
    readonly property int leave: reduce ? 120 : Math.round(170 * pace)
    readonly property int shift: reduce ? 120 : Math.round(200 * pace)
    readonly property var unfold: [0.32, 0.72, 0, 1, 1, 1]
    readonly property var arrive: [0.28, 0.56, 0.12, 1.045, 1, 1]
    readonly property var settle: [0.23, 1, 0.32, 1, 1, 1]
    readonly property var fold: unfold

    FontLoader {
        id: symbols
        source: theme.icons.font ? "file://" + theme.dataHome + "/fonts/nicerice/" + theme.icons.font : ""
    }
    FileView {
        path: theme.config + "/nicerice/icons.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: theme.icons = JSON.parse(text())
    }
    IpcHandler {
        target: "icons"
        function style(): string {
            return symbols.status === FontLoader.Ready ? theme.icons.style : ""
        }
    }
    FileView {
        path: theme.config + "/nicerice/palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: theme.palette = JSON.parse(text())
    }
}
