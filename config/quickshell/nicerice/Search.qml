pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

FocusScope {
    id: root
    implicitHeight: column.implicitHeight
    // Keep the search field visible when the keyboard moves down a long list.
    readonly property int rowHeight: 48
    readonly property int headerHeight: header.height + divider.height + 2 * column.spacing
    readonly property int maximumHeight: headerHeight + Math.max(54, rowHeight * Math.min(7,
        Math.floor((Window.height - 2 * (Theme.edge + Theme.padding) - headerHeight) / rowHeight)))
    readonly property var shortcuts: [
        { name: "Центр управления", page: "controls", icon: "sliders", tags: "звук сеть controls" },
        { name: "Обои", page: "wallpapers", icon: "image", tags: "wallpaper фон тема" },
        { name: "Календарь и уведомления", page: "calendar", icon: "calendar", tags: "дата calendar" },
        { name: "Музыка", page: "music", icon: "music", tags: "music плеер" },
        { name: "Bluetooth", page: "bluetooth", icon: "bluetooth", tags: "блютуз устройства" },
        { name: "Вывод звука", page: "sound", icon: "sound", tags: "audio наушники" }
    ]
    readonly property var favorites: [
        { id: "nicerice-settings", icon: "sliders", tags: "настройки сочетания экраны мониторы раскладки райс settings" },
        { id: "kitty", icon: "terminal", tags: "терминал консоль китти" }
    ]
    readonly property var entries: DesktopEntries.applications.values.filter(a => !a.noDisplay && a.name)
    readonly property var results: {
        const raw = field.text.trim().toLowerCase()
        const variants = [raw, fromRussian(raw)]
        const matches = []
        for (const app of entries) {
            const n = app.name.toLowerCase()
            const id = app.id.toLowerCase()
            const index = favorites.findIndex(f => id.startsWith(f.id))
            const favorite = favorites[index]
            const words = [app.genericName, ...(app.keywords ?? [])].join(" ").toLowerCase()
            const rank = raw ? Math.min(...variants.map(q => n === q ? 0 : n.startsWith(q) ? 1 :
                         id.startsWith(q) || favorite?.tags.split(" ").some(t => t.startsWith(q)) ? 2 :
                         n.includes(q) ? 3 : id.includes(q) ? 4 : words.includes(q) ? 5 : 10))
                           : index < 0 ? 9 : index
            if (rank < 10) matches.push({name: app.name, app, rank, icon: favorite?.icon})
        }
        if (raw) for (const item of shortcuts) {
            if (item.name.toLowerCase().includes(raw) || item.tags.includes(raw))
                matches.push(Object.assign({rank: 1}, item))
        }
        return matches.sort((a, b) => a.rank - b.rank || a.name.localeCompare(b.name)).slice(0, 60)
    }
    function fromRussian(s) {
        const ru = "йцукенгшщзхъфывапролджэячсмитьбю"
        const en = "qwertyuiop[]asdfghjkl;'zxcvbnm,."
        return [...s].map(c => ru.includes(c) ? en[ru.indexOf(c)] : c).join("")
    }
    function select(i) {
        const item = results[i]
        if (!item) return
        if (item.page) Hub.page = item.page
        else Hub.launchEntry(item.app)
    }
    onResultsChanged: list.currentIndex = results.length ? 0 : -1

    Column {
        id: column
        width: parent.width
        spacing: 10
        RowLayout {
            id: header
            height: 46
            width: parent.width
            spacing: 13
            Glyph { name: "search"; ink: Theme.muted; size: 25; Layout.leftMargin: 7 }
            TextField {
                id: field
                Layout.fillWidth: true
                focus: true
                placeholderText: "Поиск приложений"
                placeholderTextColor: Qt.alpha(Theme.muted, 0.75)
                color: Theme.ink
                selectionColor: Theme.accent
                selectedTextColor: Theme.onAccent
                background: null
                padding: 0
                font.family: Theme.family
                font.pixelSize: 22
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onEscapePressed: Hub.close()
                onAccepted: root.select(list.currentIndex)
            }
            IconButton {
                visible: field.text.length > 0
                glyph: "close"
                text: "Очистить"
                onClicked: { field.clear(); field.forceActiveFocus() }
            }
        }
        Rectangle { id: divider; width: parent.width; height: 1; color: Theme.line }
        ListView {
            id: list
            width: parent.width
            height: Math.max(54, Math.min(root.maximumHeight - root.headerHeight, count * root.rowHeight))
            model: root.results
            clip: true
            keyNavigationWraps: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 100
            delegate: Pressable {
                id: entry
                required property var modelData
                required property int index
                width: list.width
                height: root.rowHeight
                Accessible.name: modelData.name
                base: ListView.isCurrentItem ? Qt.alpha(Theme.accent, 0.18) : "transparent"
                onClicked: root.select(index)
                contentItem: RowLayout {
                    spacing: 13
                    Item {
                        id: appIcon
                        readonly property bool symbolic: !!entry.modelData.icon || !entry.modelData.app?.icon
                                                         || GraphicsInfo.api === GraphicsInfo.Software
                        Layout.leftMargin: 13
                        implicitHeight: 24
                        implicitWidth: 24
                        IconImage {
                            anchors.fill: parent
                            visible: !appIcon.symbolic
                            source: visible ? Quickshell.iconPath(entry.modelData.app.icon, "application-x-executable") : ""
                            layer.enabled: visible
                            layer.effect: MultiEffect { saturation: -1 }
                        }
                        Glyph {
                            anchors.centerIn: parent
                            visible: appIcon.symbolic
                            name: entry.modelData.icon ?? "app"
                            ink: entry.index === list.currentIndex ? Theme.accent : Theme.ink
                        }
                    }
                    LabelText { text: entry.modelData.name; Layout.fillWidth: true; font.pixelSize: 15 }
                    Glyph {
                        visible: entry.index === list.currentIndex
                        name: "enter"
                        ink: Theme.accent
                        size: 17
                        Layout.rightMargin: 14
                    }
                }
            }
        }
    }
    LabelText {
        anchors.bottom: parent.bottom
        height: 54
        width: parent.width
        text: "Ничего не найдено"
        color: Theme.muted
        horizontalAlignment: Text.AlignHCenter
        visible: !list.count
    }
}
