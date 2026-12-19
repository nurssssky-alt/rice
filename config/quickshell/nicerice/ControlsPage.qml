import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Widgets

ColumnLayout {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connected: adapter?.devices.values.find(d => d.connected)
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected)
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi && d.connected)
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Tile {
                Layout.fillWidth: true
                text: root.wired ? "Ethernet" : "Сеть"
                glyph: root.wired ? "wired" : "wifi"
                active: !!root.wired || !!root.wifi
                detail: root.wired ? "Подключено" : root.wifi?.networks.values.find(n => n.connected)?.name ?? "Нет сети"
                onClicked: Hub.page = "network"
            }
            Tile {
                Layout.fillWidth: true
                text: "Bluetooth"
                glyph: "bluetooth"
                active: root.adapter?.enabled ?? false
                detail: root.connected?.name ?? (!root.adapter ? "Недоступен" : active ? "Включён" : "Выключен")
                onClicked: Hub.page = "bluetooth"
            }
        }
        Pressable {
            id: wallpaper
            text: "Обои"
            Layout.preferredWidth: Math.min(108, Math.round(root.width * .37))
            Layout.preferredHeight: 80
            rounding: 10
            onClicked: Hub.page = "wallpapers"
            contentItem: ClippingRectangle {
                anchors.fill: parent
                anchors.margins: wallpaper.visualFocus ? 2 : 0
                radius: wallpaper.rounding
                color: Theme.fill
                Image {
                    id: preview
                    anchors.fill: parent
                    source: Theme.palette.url ?? ""
                    asynchronous: true
                    retainWhileLoading: true
                    sourceSize.width: 288
                    fillMode: Image.PreserveAspectCrop
                    scale: wallpaper.hovered && !Theme.reduce ? 1.035 : 1
                    Behavior on scale { Motion { duration: Theme.shift } }
                }
                Rectangle {
                    anchors.fill: parent
                    visible: preview.status === Image.Ready
                    gradient: Gradient {
                        GradientStop { position: 0.35; color: "transparent" }
                        GradientStop { position: 1; color: Theme.surface }
                    }
                }
                LabelText {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                    text: wallpaper.text
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Glyph {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
                    name: "image"
                    size: 15
                }
            }
        }
    }
    Volume { Layout.fillWidth: true }
    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        implicitHeight: 1
        color: Theme.line
    }
    Player { Layout.fillWidth: true; compact: true }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        RowAction {
            Layout.fillWidth: true
            glyph: "bell"
            text: "Уведомления" + (Hub.notices.length ? "  ·  " + Hub.notices.length : "")
            onClicked: Hub.page = "calendar"
        }
        IconButton {
            text: "Настройки NiceRice"
            glyph: "sliders"
            onClicked: Hub.launch([Theme.command, "settings"])
        }
        IconButton {
            text: Hub.quiet ? "Включить баннеры" : "Без баннеров"
            glyph: "moon"
            ink: Hub.quiet ? Theme.accent : Theme.ink
            base: Hub.quiet ? Qt.alpha(Theme.accent, 0.14) : "transparent"
            rotation: Theme.reduce || !Hub.quiet ? 0 : -20
            Behavior on rotation { Motion { duration: Theme.shift } }
            onClicked: Hub.quiet = !Hub.quiet
        }
        IconButton {
            text: "Заблокировать экран"
            glyph: "lock"
            onClicked: Hub.launch([Theme.command, "lock"])
        }
    }
}
