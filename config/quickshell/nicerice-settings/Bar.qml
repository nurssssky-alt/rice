pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

PaneBody {
    id: view
    readonly property var prefs: Store.drafts.bar
    readonly property var titles: ({"umbriel/workspaces":"Рабочие столы","wlr/taskbar":"Приложения",
        mpris:"Музыка",tray:"Трей",network:"Сеть",pulseaudio:"Звук",clock:"Часы"})
    readonly property var places: [{id:"left", name:"Слева"}, {id:"center", name:"По центру"},
        {id:"right", name:"Справа"}, {id:"", name:"Скрыть"}]
    readonly property var formats: [
        {id:"date",pattern:"d MMM   hh:mm"}, {id:"time",pattern:"hh:mm"}, {id:"seconds",pattern:"hh:mm:ss"},
        {id:"day",pattern:"ddd, d MMM   hh:mm"}, {id:"numeric",pattern:"dd.MM   hh:mm"}
    ]
    readonly property var modules: [...prefs.left,...prefs.center,...prefs.right,...Object.keys(titles).filter(k => !locationOf(k))]
    SystemClock { id: clock; precision: SystemClock.Minutes }
    function time(pattern) { return Qt.locale("ru_RU").toString(clock.date, pattern) }
    function locationOf(name) { return places.find(p => p.id && prefs[p.id].includes(name))?.id ?? "" }
    function move(name, where) {
        const updated = Object.assign({}, prefs)
        for (const p of places) if (p.id) updated[p.id] = prefs[p.id].filter(k => k !== name)
        if (where) updated[where].push(name)
        if (!updated.left.length && !updated.center.length && !updated.right.length) {
            Store.error = "Оставь на панели хотя бы один модуль."
            return
        }
        Store.put(updated)
    }
    function reorder(name,side,step) {
        const group = [...prefs[side]]
        const index = group.indexOf(name)
        group.splice(index,1)
        group.splice(index + step,0,name)
        Store.edit(side, group)
    }
    component Parts: Row {
        id: parts
        required property string side
        spacing: 12
        Repeater {
            model: view.prefs[parts.side]
            Row {
                id: part
                required property string modelData
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: part.modelData === "umbriel/workspaces" && view.prefs.workspaces !== "numbers" ? 3 : 0
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        height: 6
                        width: view.prefs.workspaces === "dots" ? 6 : index === 0 ? 23 : 10
                        radius: 3
                        color: index === 0 ? Theme.accent : Qt.alpha(Theme.muted,.5)
                    }
                }
                Glyph {
                    name: ({"wlr/taskbar":"app",mpris:"music",network:"wifi",pulseaudio:"sound",tray:"plane"})[part.modelData] ?? ""
                    visible: !!name; size: 15
                    anchors.verticalCenter: parent.verticalCenter
                }
                LabelText {
                    visible: !!text
                    anchors.verticalCenter: parent.verticalCenter
                    text: part.modelData === "clock" ? view.time(view.formats.find(f => f.id === view.prefs.clock).pattern)
                       : part.modelData === "umbriel/workspaces" && view.prefs.workspaces === "numbers" ? "1   2   3" : ""
                    font.pixelSize: 12
                }
            }
        }
    }
    Backdrop {
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        Rectangle {
            width: parent.width
            height: view.prefs.height
            color: Qt.alpha(Theme.colors.background ?? Theme.surface,.84)
            Parts { side: "left"; anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter } }
            Parts { side: "center"; anchors.centerIn: parent }
            Parts { side: "right"; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
        }
    }
    ScaleRow { title: "Высота панели"; field: "height"; start: 24; end: 48; Layout.topMargin: 10 }
    Setting {
        title: "Рабочие столы"
        Choice {
            selected: view.prefs.workspaces
            options: [{name:"Капсулы",id:"capsules"},{name:"Точки",id:"dots"},{name:"Номера",id:"numbers"}]
            onPicked: id => Store.edit("workspaces", id)
        }
    }
    Setting {
        title: "Дата и время"
        Choice {
            options: view.formats.map(f => ({id:f.id, name:view.time(f.pattern)}))
            selected: view.prefs.clock
            onPicked: id => Store.edit("clock",id)
        }
    }
    Divider {}
    Heading { text: "Модули"; Layout.topMargin: 1; Layout.bottomMargin: 6 }
    Repeater {
        model: view.modules
        RowLayout {
            id: row
            required property string modelData
            readonly property string side: view.locationOf(modelData)
            readonly property var members: view.prefs[side] ?? []
            readonly property int pos: members.indexOf(modelData)
            Layout.fillWidth: true
            Layout.minimumHeight: 42
            spacing: 6
            LabelText { text: view.titles[row.modelData]; Layout.fillWidth: true; font.pixelSize: 14 }
            Choice {
                options: view.places
                selected: row.side
                Layout.preferredWidth: 162
                Layout.maximumWidth: 162
                onPicked: id => view.move(row.modelData, id)
            }
            IconButton {
                text: "Сдвинуть влево"; glyph: "left"; size: 14; available: row.pos > 0
                onClicked: view.reorder(row.modelData, row.side, -1)
            }
            IconButton {
                text: "Сдвинуть вправо"; glyph: "right"; size: 14
                available: row.pos >= 0 && row.pos < row.members.length - 1
                onClicked: view.reorder(row.modelData, row.side, 1)
            }
        }
    }
}
