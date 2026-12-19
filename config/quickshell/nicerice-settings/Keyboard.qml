pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

PaneBody {
    id: view
    readonly property var choices: Store.data.catalog ?? []
    readonly property var prefs: Store.drafts.keyboard
    readonly property var languages: prefs.layouts
    readonly property var switches: {
        const popular = ["grp:alt_shift_toggle","grp:ctrl_shift_toggle","grp:win_space_toggle","grp:caps_toggle","grp:ralt_toggle",""]
        function rank(o) { const i = popular.indexOf(o.id); return i === -1 ? 50 : i }
        return [...Store.data.switches].sort((a,b) => rank(a) - rank(b))
    }
    function info(id) { return choices.find(o => o.id === id) }
    function move(i, step) {
        const values = [...languages]
        const item = values.splice(i,1)[0]
        values.splice(i+step,0,item)
        Store.edit("layouts", values)
    }
    function variants(lang,index) {
        return (info(lang.id)?.variants ?? []).filter(v => !languages.some((l,j) =>
            j !== index && l.id === lang.id && l.variant === v.id))
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 9
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Heading { text: "Раскладки"; Layout.topMargin: 0; Layout.bottomMargin: 0 }
            Note { text: "Первая используется при входе." }
        }
        Btn {
            text: view.languages.length < 4 ? "Добавить" : "4 из 4"
            mark: view.languages.length < 4 ? "add" : ""
            available: view.languages.length < 4
            onClicked: catalog.open()
        }
    }
    Repeater {
        model: view.languages
        RowLayout {
            id: row
            required property int index
            required property var modelData
            Layout.fillWidth: true
            Layout.minimumHeight: 60
            spacing: 5
            Rectangle {
                implicitWidth: 42; implicitHeight: 36
                radius: 8
                color: Qt.alpha(Theme.accent,.1)
                Layout.rightMargin: 8
                LabelText {
                    anchors.centerIn: parent
                    text: row.modelData.id.toUpperCase()
                    color: Theme.accent
                    font.weight: Font.DemiBold
                    font.pixelSize: text.length > 3 ? 10 : 13
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                LabelText {
                    Layout.fillWidth: true
                    text: view.info(row.modelData.id)?.name ?? row.modelData.id
                    font.pixelSize: 14
                }
                Choice {
                    visible: view.area < 510 && options.length > 1
                    options: wide.options; selected: wide.selected
                    onPicked: id => wide.picked(id)
                }
            }
            Choice {
                id: wide
                caption: "Вариант раскладки"
                visible: view.area >= 510 && options.length > 1
                Layout.rightMargin: 11
                options: view.variants(row.modelData, row.index)
                selected: row.modelData.variant
                onPicked: variant => Store.edit("layouts", view.languages.map((v,i) =>
                    row.index === i ? {id:v.id,variant} : v))
            }
            Btn { flat: true; mark: "up"; tip: "Выше"; available: row.index > 0; onClicked: view.move(row.index, -1) }
            Btn { flat: true; mark: "down"; tip: "Ниже"; available: row.index < view.languages.length-1; onClicked: view.move(row.index, 1) }
            Btn {
                flat: true; mark: "remove"; tip: "Убрать"
                available: view.languages.length > 1
                onClicked: Store.edit("layouts", view.languages.filter((v,i) => i !== row.index))
            }
        }
    }
    Divider {}
    Setting {
        title: "Смена языка"
        Choice {
            options: view.switches
            selected: view.prefs.switch
            onPicked: v => Store.edit("switch", v)
        }
    }
    Setting {
        title: "Запоминать для каждого окна"
        detail: "При возврате в приложение вернётся его раскладка."
        SwitchButton {
            text: "Раскладка для каждого окна"
            value: view.prefs.track === "window"
            onFlipped: yes => Store.edit("track", yes ? "window" : "global")
        }
    }
    Note {
        visible: view.prefs.switch === "grp:win_space_toggle" && Store.drafts.keys.some(k => k.key === "Mod+Space")
        text: "Win + Пробел уже назначено в разделе «Сочетания». Выбери другую комбинацию для поиска."
        color: Theme.rose
    }
    Lookup {
        id: catalog
        title: "Добавить раскладку"
        hint: "Язык или код"
        items: view.choices.filter(l => view.variants(l, -1).length).map(l =>
            ({id:l.id, name:l.name, detail:l.id.toUpperCase(), tags:l.english})).sort((a,b) => a.name.localeCompare(b.name))
        onChosen: item => {
            const variant = view.variants(item, -1)[0].id
            Store.edit("layouts", [...view.languages, {id:item.id, variant}])
        }
    }
}
