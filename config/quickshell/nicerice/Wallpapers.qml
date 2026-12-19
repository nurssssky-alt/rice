pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

ColumnLayout {
    id: root
    spacing: 12
    property var paths: Theme.palette.path ? [Theme.palette] : []
    property string folder: ""
    property bool failed: false
    readonly property int columns: Math.max(1, Math.min(3, paths.length, Math.floor(width / 176)))
    Component.onCompleted: Hub.wallpaperError = ""
    Process {
        running: true
        command: [Theme.command, "directory"]
        stdout: StdioCollector { onStreamFinished: root.folder = text.trim() }
    }
    Process {
        id: listing
        running: true
        command: [Theme.command, "list"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.paths = JSON.parse(text) }
        onExited: code => root.failed = code !== 0
    }
    Heading {
        id: heading
        Layout.fillWidth: true
        title: "Обои"
        back: "controls"
    }
    GridView {
        id: grid
        Layout.fillWidth: true
        readonly property real availableHeight: Math.max(112, Window.height - 2 * (Theme.edge + Theme.padding + root.spacing)
                                                        - heading.implicitHeight - actions.implicitHeight)
        Layout.preferredHeight: Math.min(418, availableHeight, cellHeight * Math.ceil(count / root.columns))
        visible: count > 0
        clip: true
        model: root.paths
        cellWidth: width / root.columns
        cellHeight: Math.min(availableHeight, Math.round((cellWidth - 12) * 9 / 16) + 35)
        delegate: Pressable {
            id: choice
            required property var modelData
            readonly property bool current: Theme.palette.path === modelData.path
            readonly property bool pending: Hub.wallpaperPending === modelData.path
            width: grid.cellWidth
            height: grid.cellHeight
            available: !Hub.wallpaperBusy
            opacity: Hub.wallpaperBusy && !pending ? .72 : 1
            Behavior on opacity { Motion {} }
            text: pending ? "Применяю…" : current && root.paths.length === 1
                ? (Theme.reduce ? "Текущие обои" : "Повторить переход") : (modelData.name ?? "")
            onClicked: {
                const point = mapToItem(null, width / 2, (height - 23) / 2)
                const screen = Hub.monitor
                const bar = screen.height - choice.Window.window.height
                const unit = n => Math.max(0, Math.min(1, n))
                Hub.setWallpaper(modelData.path, unit(point.x / screen.width),
                                 unit((point.y + bar) / screen.height))
            }
            contentItem: Item {
                ClippingRectangle {
                    x: 6
                    y: 6
                    width: parent.width - 12
                    height: parent.height - 35
                    radius: 14
                    color: Theme.fill
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 1000
                        source: choice.modelData.url
                        cache: false
                        scale: Theme.reduce ? 1 : choice.pending ? 1.075 : choice.hovered ? 1.035 : 1
                        Behavior on scale { Motion { duration: Theme.enter; curve: Theme.arrive } }
                    }
                    Rectangle {
                        opacity: choice.current || choice.pending ? 1 : 0
                        Behavior on opacity { Motion {} }
                        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                        width: 28; height: 28; radius: 14
                        color: Theme.accent
                        Glyph {
                            anchors.centerIn: parent
                            name: choice.pending || (choice.current && choice.hovered && !Theme.reduce) ? "reload" : "check"
                            size: 18
                            ink: Theme.onAccent
                            rotation: choice.pending && !Theme.reduce ? 360 : 0
                            Behavior on rotation { Motion { duration: 720; curve: Theme.arrive } }
                        }
                    }
                }
                LabelText {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 18
                    height: 29
                    horizontalAlignment: Text.AlignHCenter
                    text: choice.text
                    color: choice.current ? Theme.accent : Theme.ink
                    font.pixelSize: 13
                }
            }
        }
    }
    LabelText {
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        horizontalAlignment: Text.AlignHCenter
        text: Hub.wallpaperError || (root.failed ? "Папка недоступна" : "Добавь в папку картинки JPG, PNG или WebP")
        visible: !!Hub.wallpaperError || (!listing.running && !grid.count)
        color: Hub.wallpaperError || root.failed ? Theme.rose : Theme.muted
    }
    RowLayout {
        id: actions
        Layout.fillWidth: true
        RowAction {
            Layout.fillWidth: true
            glyph: "folder"
            text: "Открыть папку"
            available: !!root.folder
            onClicked: Hub.launch(["xdg-open", root.folder])
        }
        LabelText {
            visible: root.width >= 420
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: Hub.wallpaperBusy ? "Применяю палитру…" : "Палитра из обоев"
            font.pixelSize: 13
            color: Theme.muted
        }
        Row {
            spacing: 4
            Repeater {
                model: [Theme.accent, Theme.colors.secondary || "#bbc7db", Theme.colors.tertiary || "#d7bee4"]
                Rectangle {
                    required property var modelData
                    width: 13; height: 13; radius: 7
                    color: modelData
                }
            }
        }
        IconButton { glyph: "reload"; text: "Обновить список"; available: !listing.running; onClicked: listing.running = true }
    }
}
