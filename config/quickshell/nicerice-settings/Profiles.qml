pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore

PaneBody {
    id: view
    property string exporting: ""
    function save() {
        const name = titleField.text.trim()
        if (!name || Store.data.profiles.includes(name)) return
        titleField.clear()
        Store.send({op: "profile-save", name})
    }
    function apply(name) {
        Store.ask("Применить «" + name + "»?", "Изменятся обои, оформление окон, анимации, панель и вид экрана блокировки. Текущие параметры сохранятся в резервной копии.",
            "Применить", () => Store.send({op:"profile-apply", name}))
    }
    function remove(name) {
        Store.ask("Удалить «" + name + "»?", "Оформление рабочего стола останется прежним.",
            "Удалить", () => Store.send({op:"profile-delete", name}))
    }
    Backdrop {
        Layout.fillWidth: true
        Layout.preferredHeight: 140
        shade: .08
        Row {
            anchors.centerIn: parent
            spacing: Math.min(20, Store.drafts.windows.gap)
            SampleWindow { width: 140; height: 85; active: true }
            SampleWindow { width: 100; height: 85 }
        }
    }
    Heading { text: "Сохранить текущее оформление" }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 3
        spacing: 10
        Field {
            id: titleField
            Layout.fillWidth: true
            placeholderText: "Название профиля"
            maximumLength: 64
            onAccepted: view.save()
            readonly property bool duplicate: Store.data.profiles.includes(text.trim())
        }
        Btn {
            text: "Сохранить"
            available: !!titleField.text.trim() && !titleField.duplicate
            onClicked: view.save()
        }
    }
    Note {
        Layout.topMargin: 4
        text: titleField.duplicate ? "Такое имя уже есть. Выбери другое." :
            "В профиле хранятся настройки внешнего вида. Команды, раскладки, мониторы и время автоблокировки остаются на этом устройстве."
        color: titleField.duplicate ? Theme.rose : Theme.muted
    }
    Divider {}
    RowLayout {
        Layout.fillWidth: true
        Heading { text: "Мои профили"; Layout.topMargin: 0; Layout.bottomMargin: 0 }
        Btn { text: "Импорт"; mark: "import"; onClicked: loadDialog.open() }
    }
    Note {
        Layout.topMargin: 14
        visible: !Store.data.profiles.length
        text: "Сохранённые профили появятся здесь."
    }
    Repeater {
        model: Store.data.profiles
        RowLayout {
            id: row
            required property string modelData
            Layout.fillWidth: true
            Layout.minimumHeight: 54
            spacing: 6
            LabelText { text: row.modelData; Layout.fillWidth: true; font.pixelSize: 14 }
            Btn { text: "Применить"; onClicked: view.apply(row.modelData) }
            Btn {
                mark: "export"; tip: "Экспорт"; flat: true
                onClicked: {
                    view.exporting = row.modelData
                    saveDialog.selectedFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/" +
                                               encodeURIComponent(row.modelData) + ".json"
                    saveDialog.open()
                }
            }
            Btn { mark: "trash"; tip: "Удалить"; flat: true; onClicked: view.remove(row.modelData) }
        }
    }
    FileDialog {
        id: loadDialog
        title: "Импорт профиля"
        nameFilters: ["Профили NiceRice (*.json)"]
        onAccepted: Store.send({op:"profile-import", url:selectedFile.toString()})
    }
    FileDialog {
        id: saveDialog
        title: "Экспорт профиля"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["Профили NiceRice (*.json)"]
        onAccepted: Store.send({op:"profile-export", name:view.exporting, url:selectedFile.toString()})
    }
}
